defmodule Expresso.Overlay.ExpandTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Expresso.Element.{Item, On, Pause, TextArea, TextBox}
  alias Expresso.Overlay
  alias Expresso.Test.Overlay, as: Gen
  alias Expresso.Overlay.Expand
  alias Expresso.Slide

  defp spec(term) do
    {:ok, spec} = Overlay.new(term)
    spec
  end

  defp expand(elements, fields \\ []) do
    {:ok, slide} = Expand.slide(struct!(Slide, [elements: elements] ++ fields))
    slide
  end

  describe "the counter" do
    test "starts at 1, and each :next of one specification takes its value" do
      [box] = expand([%TextBox{at: spec([:next, from: :next])}]).elements

      assert box.at == spec([1, from: 1])
      assert box.steps == [1]
    end

    test "increments after a specification with :next" do
      [first, second] = expand([%TextBox{at: spec(:next)}, %TextBox{at: spec(:next)}]).elements

      assert first.steps == [1]
      assert second.steps == [2]
    end

    test "does not increment after a specification without :next" do
      [_, second] = expand([%TextBox{at: spec(4)}, %TextBox{at: spec(:next)}]).elements

      assert second.steps == [1]
    end

    test "increments at a pause" do
      [box] = expand([%Pause{}, %Pause{}, %TextBox{at: spec(:next)}]).elements

      assert box.steps == [3]
    end

    test "reads the at option, then each on entity, then each child" do
      box = %TextBox{
        at: spec(from: :next),
        on: [%On{at: spec(:next)}, %On{at: spec(:next)}],
        elements: [%TextArea{at: spec(:next)}]
      }

      [box] = expand([box]).elements

      assert box.steps == [1, 2, 3, 4]
      assert Enum.map(box.on, & &1.steps) == [[2], [3]]
      assert [%TextArea{steps: [4]}] = box.elements
    end

    test "leaves a pause inside an element in place" do
      [box] = expand([%TextBox{elements: [%Pause{}, %TextArea{at: spec(:next)}]}]).elements

      assert [%Pause{}, %TextArea{steps: [1]}] = box.elements
    end
  end

  describe "the maximum step number" do
    test "is the largest step number of the specifications" do
      slide = expand([%TextBox{at: spec(2), on: [%On{at: spec(6)}]}])

      assert slide.metadata.max_step == 6
    end

    test "is 1 for a slide without a specification" do
      assert expand([%TextBox{}]).metadata.max_step == 1
      assert expand([]).metadata.max_step == 1
    end

    test "comes from a :next as well" do
      assert expand([%Pause{}, %TextBox{at: spec(:next)}]).metadata.max_step == 2
    end

    test "is the steps option of the slide when the slide declares it" do
      slide = expand([%TextBox{at: spec(2)}], steps: 4)

      assert slide.metadata.max_step == 4
    end

    test "goes into the metadata of the slide, and keeps the other keys" do
      slide = expand([], metadata: %{heading: "x"})

      assert slide.metadata == %{heading: "x", max_step: 1}
    end

    test "ends an open specification" do
      [box] = expand([%TextBox{at: spec(from: 2)}], steps: 4).elements

      assert box.steps == [2, 3, 4]
    end
  end

  describe "the labels of the steps" do
    test "a pause names the step that it starts, after each :next before it" do
      slide =
        expand([
          %TextBox{at: spec(:next)},
          %Pause{label: "The answer"},
          %TextBox{at: spec(:next)},
          %Pause{},
          %TextBox{at: spec(:next)}
        ])

      assert slide.metadata.labels == %{3 => "The answer"}
      assert slide.metadata.max_step == 5
    end

    test "the labels option names each step from step 1, and nil gives a step no name" do
      slide = expand([%TextBox{at: spec(1..3)}], labels: ["Question", nil, "Answer"])

      assert slide.metadata.labels == %{1 => "Question", 3 => "Answer"}
    end

    test "the two forms can name different steps of one slide" do
      slide = expand([%Pause{label: "Two"}, %TextBox{at: spec(:next)}], labels: ["One"])

      assert slide.metadata.labels == %{1 => "One", 2 => "Two"}
    end

    test "a slide with no label has no labels in its metadata" do
      refute Map.has_key?(expand([%Pause{}, %TextBox{at: spec(:next)}]).metadata, :labels)
    end

    test "a label of a step that the slide does not have is an error" do
      assert {:error, "step 3 has a label, and the slide has 2 steps"} =
               Expand.slide(%Slide{elements: [%TextBox{at: spec(2)}], labels: [nil, nil, "x"]})

      assert {:error, "step 2 has a label, and the slide has 1 steps"} =
               Expand.slide(%Slide{elements: [%Pause{label: "x"}], steps: 1})
    end

    test "a step with two labels is an error" do
      assert {:error, "step 2 has two labels" <> _rest} =
               Expand.slide(%Slide{
                 elements: [%Pause{label: "a"}, %TextBox{at: spec(:next)}],
                 labels: [nil, "b"]
               })
    end
  end

  describe "the auto_reveal option" do
    defp auto(elements), do: expand(elements, auto_reveal: true)

    test "gives an implicit specification to each element of the slide" do
      slide = auto([%TextBox{}, %TextBox{}, %TextBox{}])

      assert Enum.map(slide.elements, & &1.steps) == [[1, 2, 3], [2, 3], [3]]
      assert slide.metadata.max_step == 3
    end

    test "changes no nested element" do
      [box] = auto([%TextBox{elements: [%TextArea{}, %TextArea{}]}]).elements

      assert box.steps == [1]
      assert Enum.map(box.elements, & &1.steps) == [nil, nil]
    end

    test "keeps the specification of an element that has one" do
      slide = auto([%TextBox{at: spec(3)}, %TextBox{}])

      assert Enum.map(slide.elements, & &1.steps) == [[3], [1, 2, 3]]
    end

    test "reads the at option before the on entity of the same element" do
      [box] = auto([%TextBox{on: [%On{at: spec(:next)}]}]).elements

      assert box.steps == [1, 2]
      assert Enum.map(box.on, & &1.steps) == [[2]]
    end

    test "gives a pause one step, and the pause reveals no element" do
      slide = auto([%TextBox{}, %Pause{}, %TextBox{}])

      assert Enum.map(slide.elements, & &1.steps) == [[1, 2, 3], [3]]
      assert slide.metadata.max_step == 3
    end

    test "does nothing when the option is false or nil" do
      assert [%TextBox{steps: nil}] = expand([%TextBox{}], auto_reveal: false).elements
      assert [%TextBox{steps: nil}] = expand([%TextBox{}]).elements
    end

    test "gives no step to a spacer or a footnote" do
      elements = [
        %TextBox{},
        %Expresso.Element.Spacer{},
        %Expresso.Element.Footnote{},
        %TextBox{}
      ]

      slide = auto(elements)

      assert Enum.map(slide.elements, & &1.steps) == [[1, 2], nil, nil, [2]]
      assert slide.metadata.max_step == 2
    end

    test "leaves a pause of the slide in the counter only" do
      slide = auto([%Pause{}, %TextBox{}])

      assert Enum.map(slide.elements, & &1.steps) == [[2]]
    end
  end

  describe "step 0" do
    alias Expresso.Builder

    defp plain_items(count),
      do: for(n <- 1..count//1, do: %Item{text: "i#{n}"})

    defp revealed(count, fields \\ []),
      do: struct!(Expresso.Element.List, [reveal: true, elements: plain_items(count)] ++ fields)

    defp steps_of(elements), do: Enum.map(elements, & &1.steps)
    defp first_step(slide), do: Map.get(slide.metadata, :first_step)

    test "a list with reveal opens at step 0" do
      slide = expand([revealed(3)])
      [list] = slide.elements

      assert first_step(slide) == 0
      assert slide.metadata.max_step == 3
      assert steps_of(list.elements) == [[1, 2, 3], [2, 3], [3]]
      assert Enum.all?(list.elements, &(&1.at.implicit == false))
    end

    test "a table keeps its header at step 0" do
      rows = for n <- 1..3, do: %Item{text: "r#{n}"}
      table = struct!(Expresso.Element.Table, reveal: true, header: true, elements: rows)
      slide = expand([table])
      [table] = slide.elements

      assert first_step(slide) == 0
      assert slide.metadata.max_step == 2
      assert steps_of(table.elements) == [nil, [1, 2], [2]]
    end

    test "a code element with reveal opens at step 0" do
      slide = expand([Builder.code(text: "a\nb\n", reveal: [1, 2])])
      [code] = slide.elements

      assert first_step(slide) == 0
      assert slide.metadata.max_step == 2
      assert steps_of(code.elements) == [[1, 2], [2]]
    end

    test "a pause before the first child gives no step 0" do
      slide = expand([%Pause{}, revealed(2)])
      [list] = slide.elements

      assert first_step(slide) == nil
      assert slide.metadata.max_step == 3
      assert steps_of(list.elements) == [[2, 3], [3]]
    end

    test "rule 4: a list under auto_reveal shows with its first item" do
      slide = expand([%TextBox{}, revealed(2)], auto_reveal: true)
      [box, list] = slide.elements

      assert first_step(slide) == 0
      assert slide.metadata.max_step == 3
      assert box.steps == [1, 2, 3]
      assert list.steps == [2, 3]
      assert steps_of(list.elements) == [[2, 3], [3]]
    end

    test "with reveal_with_slide each step is the step of the old code" do
      slide = expand([%TextBox{}, revealed(2)], auto_reveal: true, reveal_with_slide: true)
      [box, list] = slide.elements

      assert first_step(slide) == nil
      assert slide.metadata.max_step == 4
      assert box.steps == [1, 2, 3, 4]
      assert list.steps == [2, 3, 4]
      assert steps_of(list.elements) == [[3, 4], [4]]
      assert Enum.all?(slide.elements, &(&1.at.implicit == false))
    end

    test "a list without an item takes its own step under auto_reveal" do
      slide = expand([%TextBox{}, revealed(0), %TextBox{}], auto_reveal: true)

      assert first_step(slide) == 0
      assert slide.metadata.max_step == 3
      assert steps_of(slide.elements) == [[1, 2, 3], [2, 3], [3]]
    end

    test "an absolute first item leaves step 1 to the second item" do
      list = revealed(0, elements: [%Item{text: "a", at: spec(2)}, %Item{text: "b"}])
      slide = expand([list])
      [list] = slide.elements

      assert first_step(slide) == 0
      assert slide.metadata.max_step == 2
      assert steps_of(list.elements) == [[2], [1, 2]]
    end

    test "an at option of the author gives no step 0" do
      slide = expand([%TextBox{at: spec(:next)}])

      assert first_step(slide) == nil
      assert slide.metadata.max_step == 1
      assert steps_of(slide.elements) == [[1]]
    end

    test "a list with at from: 3 gives no step 0" do
      slide = expand([revealed(2, at: spec(from: 3))])
      [list] = slide.elements

      assert first_step(slide) == nil
      assert slide.metadata.max_step == 4
      assert steps_of(list.elements) == [[3, 4], [4]]
    end

    test "a list with at from: 1 opens at step 0" do
      slide = expand([revealed(2, at: spec(from: 1))])
      [list] = slide.elements

      assert first_step(slide) == 0
      assert slide.metadata.max_step == 2
      assert steps_of(list.elements) == [[1, 2], [2]]
    end

    defp tree(fields) do
      node = fn name, elements ->
        struct!(Expresso.Element.Node, name: name, elements: elements)
      end

      root = node.("R", [node.("A", []), node.("B", [])])
      struct!(Expresso.Element.Hierarchy, [elements: [root]] ++ fields)
    end

    defp node_steps(slide),
      do: slide.elements |> hd() |> Map.fetch!(:elements) |> hd() |> then(&[&1.steps])

    test "a tree with reveal opens at step 0, and whole_first moves the first group" do
      slide = expand([tree(reveal: :levels)])
      assert first_step(slide) == 0
      assert node_steps(slide) == [[1, 2]]

      slide = expand([tree(reveal: :levels, whole_first: true)])
      assert first_step(slide) == nil
      assert node_steps(slide) == [[2, 3]]
    end

    test "a chart with frames and no reveal gives no step 0" do
      frame = fn label -> Builder.frame(label, elements: [Builder.series("S", [1, 2])]) end

      chart =
        Builder.chart(:bar,
          title: "T",
          categories: ["a", "b"],
          timeline: [frame.("1"), frame.("2"), frame.("3")]
        )

      slide = expand([chart])

      assert first_step(slide) == nil
      assert slide.metadata.max_step == 3
    end

    test "the option of a slide, of the deck, and a slide value false" do
      list = [revealed(2)]

      assert first_step(expand(list)) == 0
      assert first_step(deck_expand(list, [reveal_with_slide: true], [])) == nil
      assert first_step(deck_expand(list, [], reveal_with_slide: true)) == nil

      assert first_step(deck_expand(list, [reveal_with_slide: true], reveal_with_slide: false)) ==
               nil

      assert first_step(deck_expand(list, [reveal_with_slide: false], reveal_with_slide: true)) ==
               0
    end

    defp deck_expand(elements, slide_fields, deck_opts) do
      {:ok, slide} = Expand.slide(struct!(Slide, [elements: elements] ++ slide_fields), deck_opts)
      slide
    end
  end

  describe "the reveal option" do
    defp list(fields), do: struct!(Expresso.Element.List, [reveal: true] ++ fields)
    defp item, do: %Expresso.Element.Item{}

    test "gives an implicit specification to each child without an at option" do
      [list] = expand([list(elements: [item(), item(), %{item() | at: spec(1)}])]).elements

      assert Enum.map(list.elements, & &1.steps) == [[1, 2], [2], [1]]
      assert list.steps == nil
    end

    test "reads the counter of the slide after the at option and the on entities" do
      list = list(at: spec(from: :next), on: [%On{at: spec(:next)}], elements: [item(), item()])
      [list, box] = expand([list, %TextBox{at: spec(:next)}]).elements

      assert list.steps == [1, 2, 3, 4, 5]
      assert Enum.map(list.on, & &1.steps) == [[2]]
      assert Enum.map(list.elements, & &1.steps) == [[3, 4, 5], [4, 5]]
      assert box.steps == [5]
    end

    test "starts a local counter at the first step of an absolute at option" do
      list = list(at: spec([3, from: 5]), elements: [item(), item(), item()])
      [list, box] = expand([list, %TextBox{at: spec(:next)}]).elements

      assert Enum.map(list.elements, & &1.steps) == [[3, 4, 5], [4, 5], [5]]
      assert box.steps == [1]
      assert list.steps == [3, 5]
    end

    test "starts the local counter for the descendants of an element without reveal" do
      box = %TextBox{at: spec(from: 3), elements: [list(elements: [item(), item()])]}
      [box, next] = expand([box, %TextBox{at: spec(:next)}]).elements
      [list] = box.elements

      assert box.steps == [3, 4]
      assert list.steps == nil
      assert Enum.map(list.elements, & &1.steps) == [[3, 4], [4]]
      assert next.steps == [1]
    end

    test "keeps the first child without a specification with the header option" do
      rows = [%Expresso.Element.Row{}, %Expresso.Element.Row{}, %Expresso.Element.Row{}]
      table = struct!(Expresso.Element.Table, reveal: true, header: true, elements: rows)
      [table] = expand([table]).elements

      assert Enum.map(table.elements, & &1.steps) == [nil, [1, 2], [2]]
    end

    test "does nothing without the option" do
      [list] = expand([list(reveal: false, elements: [item(), item()])]).elements

      assert Enum.map(list.elements, & &1.steps) == [nil, nil]
    end
  end

  describe "the dim option" do
    defp dim_list(elements),
      do: struct!(Expresso.Element.List, reveal: true, dim: true, elements: elements)

    defp dims(element),
      do: Enum.map(element.elements, &for(%On{state: :dim} = on <- &1.on, do: on.steps))

    test "adds the state after the on entities of the child" do
      child = %{item() | on: [%On{at: spec(1), set: [x: "1px"]}]}
      [list] = expand([dim_list([child, item()])]).elements

      assert [%On{set: [x: "1px"], steps: [1]}, %On{state: :dim, steps: [2]}] =
               hd(list.elements).on
    end

    test "does not dim or count a child without steps" do
      rows = [%Expresso.Element.Row{}, %Expresso.Element.Row{}, %Expresso.Element.Row{}]

      table =
        struct!(Expresso.Element.Table, reveal: true, header: true, dim: true, elements: rows)

      [table] = expand([table]).elements

      assert dims(table) == [[], [[2]], []]
    end

    test "dims each group of lines of a code element" do
      code = Expresso.Builder.code(text: "a\nb\nc\n", reveal: [1, 2..3], dim: true)
      [code] = expand([code]).elements

      assert dims(code) == [[[2]], []]
    end
  end

  describe "the result" do
    test "removes each pause at the level of the slide" do
      slide = expand([%Pause{}, %TextBox{}, %Pause{}])

      assert [%TextBox{}] = slide.elements
    end

    test "keeps nil for an element without an at option" do
      [box] = expand([%TextBox{elements: [%TextArea{}]}]).elements

      assert %TextBox{steps: nil, elements: [%TextArea{steps: nil}]} = box
    end

    test "accepts nil elements" do
      assert {:ok, %Slide{elements: []}} = Expand.slide(%Slide{})
    end

    test "is an error for a step above the steps option" do
      slide = %Slide{name: "s", steps: 2, elements: [%TextBox{at: spec(3)}]}

      assert Expand.slide(slide) == {:error, "the step 3 is more than the maximum step 2"}
    end

    test "is an error for an on entity above the steps option" do
      slide = %Slide{steps: 2, elements: [%TextBox{on: [%On{at: spec(1..3)}]}]}

      assert {:error, "the step 3 is more than the maximum step 2"} = Expand.slide(slide)
    end
  end

  describe "the properties of the expansion" do
    defp maybe_spec, do: one_of([constant(nil), map(Gen.spec(), &spec/1)])

    defp open_spec do
      one_of([constant(nil), map(Gen.step(), &spec(from: &1)), constant(spec(from: :next))])
    end

    defp area, do: map(maybe_spec(), &%TextArea{at: &1})

    defp box do
      map({maybe_spec(), list_of(area(), max_length: 3)}, fn {at, areas} ->
        %TextBox{at: at, elements: areas}
      end)
    end

    defp items(at), do: list_of(map(at, &%Item{at: &1}), max_length: 4)

    defp revealed_list(at \\ maybe_spec(), item_at \\ constant(nil)) do
      map({at, items(item_at), boolean(), boolean()}, fn {at, items, reveal, dim} ->
        struct!(Expresso.Element.List, at: at, reveal: reveal, dim: dim, elements: items)
      end)
    end

    defp element, do: one_of([area(), box(), revealed_list(), constant(%Pause{})])

    defp slide_elements, do: list_of(element(), max_length: 6)

    defp flatten(elements) do
      Enum.flat_map(elements, fn
        %Pause{} -> []
        element -> [element | flatten(Map.get(element, :elements) || [])]
      end)
    end

    defp all_steps(elements) do
      Enum.flat_map(flatten(elements), fn element ->
        [element.steps | Enum.map(element.on || [], & &1.steps)]
      end)
      |> Enum.reject(&is_nil/1)
    end

    defp first([first | _steps]), do: first
    defp first(_steps), do: nil

    property "each step is in 1..max, and the maximum is the largest step" do
      check all elements <- slide_elements(), auto_reveal <- boolean() do
        slide = expand(elements, auto_reveal: auto_reveal)
        steps = all_steps(slide.elements)
        max = slide.metadata.max_step

        assert Enum.all?(steps, &(&1 == Enum.sort(Enum.uniq(&1))))
        assert Enum.all?(List.flatten(steps), &(&1 in 1..max))
        assert max == Enum.max(List.flatten(steps), fn -> 1 end)
        refute Enum.any?(slide.elements, &match?(%Pause{}, &1))
      end
    end

    property "auto_reveal shows each element of the slide from a later step" do
      check all elements <-
                  list_of(one_of([map(constant(nil), &%TextArea{at: &1}), constant(%Pause{})]),
                    max_length: 8
                  ) do
        slide = expand(elements, auto_reveal: true)
        firsts = Enum.map(slide.elements, &first(&1.steps))

        assert firsts == Enum.sort(Enum.uniq(firsts))
        assert Enum.all?(slide.elements, &(List.last(&1.steps) == slide.metadata.max_step))
      end
    end

    property "reveal shows each child from a later step, and only at the steps of the element" do
      check all list <- revealed_list(open_spec()) do
        [list] = expand([%{list | reveal: true}]).elements
        firsts = Enum.map(list.elements, &first(&1.steps))

        assert firsts == Enum.sort(Enum.uniq(firsts))

        for item <- list.elements, list.steps != nil do
          assert item.steps -- list.steps == []
        end
      end
    end

    property "dim dims a child from the first step of a later child, at its own steps" do
      check all list <- revealed_list(constant(nil), maybe_spec()) do
        [list] = expand([%{list | dim: true}]).elements
        firsts = for item <- list.elements, item.steps not in [nil, []], do: first(item.steps)

        for item <- list.elements do
          own = first(item.steps)
          later = Enum.filter(firsts, &(own != nil and &1 > own))

          expected =
            if later == [], do: [], else: Enum.filter(item.steps, &(&1 >= Enum.min(later)))

          dims = for %On{state: :dim, steps: steps} <- item.on, do: steps

          assert dims == if(expected == [], do: [], else: [expected])
        end
      end
    end
  end
end
