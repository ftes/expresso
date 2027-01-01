defmodule Expresso.Overlay.LeadStepTest do
  use ExUnit.Case, async: true

  alias Expresso.Builder
  alias Expresso.Element.Hierarchy

  # A relative `at` option on an element with a lead step must not add the lead
  # step a second time. The element shows at its lead step, and no step of the
  # slide is empty.

  @categories ["Start", "Sales", "Services", "End"]
  @values [50, 40, 30, :total]

  defp waterfall(opts) do
    Builder.chart(
      :waterfall,
      [
        title: "Cash",
        categories: @categories,
        reveal: true,
        elements: [Builder.series("Cash", @values)]
      ] ++ opts
    )
  end

  defp bars(opts) do
    Builder.chart(
      :bar,
      [
        title: "Orders",
        categories: ["2023", "2024"],
        highlight: ["Orders", "Returns"],
        whole_first: true,
        elements: [Builder.series("Orders", [120, 180]), Builder.series("Returns", [14, 22])]
      ] ++ opts
    )
  end

  defp code(opts),
    do: Builder.code([text: "a\nb\nc", highlight: [1, 2], whole_first: true] ++ opts)

  defp tree(opts) do
    opts =
      Enum.map(opts, fn
        {:at, at} -> {:at, spec(at)}
        other -> other
      end)

    root =
      struct!(Expresso.Element.Node,
        name: "R",
        elements: [
          struct!(Expresso.Element.Node, name: "A", elements: []),
          struct!(Expresso.Element.Node, name: "B", elements: [])
        ]
      )

    struct!(Hierarchy, [elements: [root], reveal: :levels, whole_first: true] ++ opts)
  end

  defp spec(term) do
    {:ok, spec} = Expresso.Overlay.new(term)
    spec
  end

  defp slide(elements, opts \\ []) do
    [slide] =
      Builder.deck([
        Builder.slide("one", [elements: [Builder.text_area(text: "T", at: 1) | elements]] ++ opts)
      ]).slides

    slide
  end

  # The steps at which an element, an on entity, a group or a child starts.
  defp starts(%{} = node) do
    own = for steps <- [Map.get(node, :steps)], is_list(steps), steps != [], do: hd(steps)
    on = Enum.flat_map(Map.get(node, :on) || [], &starts/1)
    focus = Enum.flat_map(Map.get(node, :focus) || [], &starts/1)
    timeline = Enum.flat_map(Map.get(node, :timeline) || [], &starts/1)
    kids = Enum.flat_map(Map.get(node, :elements) || [], &starts/1)
    own ++ on ++ focus ++ timeline ++ kids
  end

  defp starts(_other), do: []

  defp empty_steps(slide) do
    shown = slide.elements |> Enum.flat_map(&starts/1) |> MapSet.new()
    Enum.reject(1..slide.metadata.max_step, &MapSet.member?(shown, &1))
  end

  defp assert_no_empty_step(elements, opts \\ []) do
    slide = slide(elements, opts)
    assert empty_steps(slide) == []
    slide
  end

  describe "a waterfall chart with reveal" do
    test "at from: :next shows the chart at its lead step" do
      slide = assert_no_empty_step([waterfall(at: [from: :next])])
      [_heading, chart] = slide.elements

      assert chart.steps == [1, 2, 3]
      assert slide.metadata.max_step == 3
    end

    test "auto_reveal true gives the same steps" do
      slide = assert_no_empty_step([waterfall([])], auto_reveal: true)

      assert slide.metadata.max_step == 3
    end

    test "at from: 1 keeps its steps" do
      slide = assert_no_empty_step([waterfall(at: [from: 1])])

      assert slide.metadata.max_step == 3
    end
  end

  describe "a chart with highlight and whole_first" do
    test "at from: :next shows the whole chart at its lead step" do
      slide = assert_no_empty_step([bars(at: [from: :next])])

      assert slide.metadata.max_step == 3
    end

    test "auto_reveal true gives the same steps" do
      slide = assert_no_empty_step([bars([])], auto_reveal: true)

      assert slide.metadata.max_step == 3
    end
  end

  describe "a code element with highlight and whole_first" do
    test "at from: :next shows the whole code at its lead step" do
      slide = assert_no_empty_step([code(at: [from: :next])])

      assert slide.metadata.max_step == 3
    end

    test "auto_reveal true gives the same steps" do
      slide = assert_no_empty_step([code([])], auto_reveal: true)

      assert slide.metadata.max_step == 3
    end

    test "an element after it starts at the next step" do
      slide =
        slide([code(at: [from: :next]), Builder.text_area(text: "after", at: [from: :next])])

      [_heading, _code, text] = slide.elements

      assert text.steps == [4]
    end
  end

  describe "a tree with whole_first" do
    test "at from: :next shows the whole tree at its lead step" do
      slide = assert_no_empty_step([tree(at: [from: :next])])

      assert slide.metadata.max_step == 3
    end

    test "auto_reveal true gives the same steps" do
      slide = assert_no_empty_step([tree([])], auto_reveal: true)

      assert slide.metadata.max_step == 3
    end
  end
end
