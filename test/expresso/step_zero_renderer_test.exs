defmodule Expresso.StepZeroRendererTest do
  use ExUnit.Case, async: true

  import Expresso.Test.HTML

  alias Expresso.Builder

  # Slide 2 has the steps 0 to 2. Its entries have the indexes 1, 2 and 3.
  @deck Builder.deck(
          [
            Builder.slide("one", heading: "One"),
            Builder.slide("two",
              heading: "Two",
              elements: [
                Builder.list(reveal: true, elements: [Builder.item("A"), Builder.item("B")])
              ]
            ),
            Builder.slide("three", heading: "Three", steps: 2)
          ],
          name: "zero"
        )

  defp document, do: document(@deck)

  defp attrs(selector, name),
    do:
      document()
      |> LazyHTML.query(selector)
      |> Enum.map(&(&1 |> LazyHTML.attribute(name) |> hd()))

  test "each present-view section starts at its first step" do
    assert attrs(".screen > section", "data-step") == ["1", "0", "1"]
    assert attrs(".screen > section", "data-max-step") == ["1", "2", "2"]
  end

  test "the menu has one row for each step, with the index of the entry" do
    assert attrs(".menu-step", "data-index") == ["0", "1", "2", "3", "4", "5"]
    assert attrs(".menu-step", "id") == for(n <- 0..5, do: "menu-step-#{n}")
  end

  test "the menu row of a step 0 shows the number 0" do
    numbers =
      document()
      |> LazyHTML.query(".menu-step")
      |> Enum.map(
        &(&1
          |> LazyHTML.query(".menu-number")
          |> LazyHTML.text()
          |> String.split()
          |> Enum.join(" "))
      )

    assert numbers == ["Step 1", "Step 0", "Step 1", "Step 2", "Step 1", "Step 2"]
  end

  test "the menu thumbnail shows the last step number of the slide" do
    assert attrs(".menu-thumb", "data-step") == ["1", "2", "2"]
  end

  test "only the row of a slide with one entry and no label is single" do
    singles = document() |> LazyHTML.query(".menu-step[data-single]")

    assert singles |> Enum.map(&(&1 |> LazyHTML.attribute("data-index") |> hd())) == ["0"]
  end

  # The speaker view reads the notes and the name of a step from its page, so
  # step 0 has a page too.
  test "each step has a page with the index of its entry" do
    assert attrs(".handout-page", "data-step") == ["1", "0", "1", "2", "1", "2"]
    assert attrs(".handout-page", "data-index") == ["0", "1", "2", "3", "4", "5"]
  end

  test "the label of a page gives its step and the largest step number" do
    labels = attrs(".handout-page", "aria-label")

    assert labels == [
             "Slide 1 of 3: One",
             "Slide 2 of 3, step 0 of 2: Two",
             "Slide 2 of 3, step 1 of 2: Two",
             "Slide 2 of 3, step 2 of 2: Two",
             "Slide 3 of 3, step 1 of 2: Three",
             "Slide 3 of 3, step 2 of 2: Three"
           ]
  end

  # Paper has no step 0: `handout :all` selects the steps from step 1.
  test "the handout option :all leaves out only the page of step 0" do
    deck = Map.update!(@deck, :metadata, &Map.put(&1 || %{}, :handout, :all))

    omitted =
      deck
      |> document()
      |> LazyHTML.query(".handout-page[data-omit]")
      |> Enum.map(&(&1 |> LazyHTML.attribute("data-index") |> hd()))

    assert omitted == ["1"]
  end

  # The key `a` and `--pdf-steps all` show a page with `data-omit`, but not a
  # page with the value "hidden".
  test "the page of step 0 has the value hidden, so the key a does not show it" do
    omitted =
      document()
      |> LazyHTML.query(".handout-page[data-omit]")
      |> Enum.map(&{LazyHTML.attribute(&1, "data-index"), LazyHTML.attribute(&1, "data-omit")})

    assert omitted == [{["1"], ["hidden"]}]
  end
end
