defmodule Expresso.E2E.FootnoteNumberTest do
  use Expresso.E2E, async: true

  alias Expresso.Builder

  # A footnote of one full line at 1280 by 720 pixels.
  @long "The file has seven more lines of setup. They allow one dynamic call, and they leave out six functions for error reports."

  # Three lines of text, so the lines above the last line also need the space.
  @longer Enum.map_join(1..3, " ", fn _line -> @long end)

  # A deck of `count` slides. The last slide has the footnotes.
  defp deck(count, footnotes, opts) do
    slides =
      for number <- 1..count//1 do
        last = if number == count, do: Enum.map(footnotes, &Builder.footnote/1), else: []

        Builder.slide("slide #{number}",
          elements: [Builder.text_box(elements: [Builder.text_area(text: "A claim")]) | last]
        )
      end

    Builder.deck(slides, Keyword.merge([name: "deck", slide_numbers: true], opts))
  end

  # Open the last slide of a deck in the present view. Each document has a name
  # of its own, because the browser does not load the same address again.
  defp last_slide(page, tmp_dir, count, footnotes, opts \\ []) do
    name = "deck-#{System.unique_integer([:positive])}"
    open(page, render(deck(count, footnotes, opts), tmp_dir, name) <> "##{count}")
  end

  # The box of the text of each footnote of the last slide, the box of its
  # number and the box of the last item, in the last element of the selector
  # `root`. The range of the content gives the box of the text, because the box
  # of an item is as wide as the list.
  defp boxes(page, root) do
    js(page, """
    (() => {
      const read = ({ left, right, top, bottom }) => ({ left, right, top, bottom });
      const root = [...document.querySelectorAll("#{root}")].at(-1);
      const number = root.querySelector(".slide-number");
      const texts = [...root.querySelectorAll("li.footnote")].map((item) => {
        const range = document.createRange();
        range.selectNodeContents(item.firstElementChild);
        return read(range.getBoundingClientRect());
      });
      const item = [...root.querySelectorAll("li.footnote")].at(-1);
      return {
        texts,
        item: read(item.getBoundingClientRect()),
        number: number && { text: number.textContent, ...read(number.getBoundingClientRect()) },
        width: root.getBoundingClientRect().width
      };
    })()
    """)
  end

  # The text of each footnote ends to the left of the number.
  defp assert_apart(%{"texts" => texts, "number" => number}) do
    for text <- texts do
      assert text["right"] < number["left"],
             "the footnote ends at #{text["right"]}, and the number starts at #{number["left"]}"
    end
  end

  for {width, height} <- [{1280, 720}, {1920, 1080}] do
    describe "at #{width} by #{height} pixels" do
      setup %{browser: browser} do
        %{page: new_page(browser, viewport: %{width: unquote(width), height: unquote(height)})}
      end

      test "a long footnote ends in front of the slide number", %{page: page, tmp_dir: tmp_dir} do
        last_slide(page, tmp_dir, 2, [@longer, @longer])
        assert %{"number" => %{"text" => "2 / 2"}} = present = boxes(page, ".screen > .slide")
        assert_apart(present)

        page |> press("p")
        assert_apart(boxes(page, ".handout-page"))
      end

      test "a long footnote ends in front of the number of slide 120",
           %{page: page, tmp_dir: tmp_dir} do
        last_slide(page, tmp_dir, 120, [@longer])
        assert %{"number" => %{"text" => "120 / 120"}} = present = boxes(page, ".screen > .slide")
        assert_apart(present)

        page |> press("p")
        assert_apart(boxes(page, ".handout-page"))
      end
    end
  end

  test "a long footnote ends in front of the number on paper and on a page of the export",
       %{page: page, tmp_dir: tmp_dir} do
    last_slide(page, tmp_dir, 120, [@longer])
    emulate(page, "print")
    assert_apart(boxes(page, ".handout-page"))

    js(page, "document.documentElement.dataset.print = 'slides'")
    assert_apart(boxes(page, ".handout-page"))
  end

  test "the space follows the size and the position of the number",
       %{page: page, tmp_dir: tmp_dir} do
    for css <- [
          ":root { --slide-number-size: 1rem; }",
          ":root { --slide-number-right: 3rem; }",
          ":root { --slide-number-right: 0; --slide-number-bottom: 0; }",
          ":root { --slide-number-right: 10%; --slide-number-size: 0.8rem; }",
          ":root { --slide-number-bottom: 0.6rem; }"
        ] do
      last_slide(page, tmp_dir, 12, [@longer], css: css)
      assert_apart(boxes(page, ".screen > .slide"))

      page |> press("p")
      assert_apart(boxes(page, ".handout-page"))
    end
  end

  test "a number that is higher than the footnotes does not make the slide higher",
       %{page: page, tmp_dir: tmp_dir} do
    last_slide(page, tmp_dir, 2, ["A source."], css: ":root { --slide-number-size: 2rem; }")
    assert js(page, "document.documentElement.scrollHeight") == 720
  end

  test "a short footnote keeps its place beside a number",
       %{page: page, tmp_dir: tmp_dir} do
    last_slide(page, tmp_dir, 2, ["A short source.", "A second one."], slide_numbers: false)
    assert %{"number" => nil, "texts" => without} = boxes(page, ".screen > .slide")

    last_slide(page, tmp_dir, 2, ["A short source.", "A second one."])
    assert %{"number" => %{}, "texts" => ^without} = boxes(page, ".screen > .slide")
  end

  test "a slide with no number keeps no space", %{page: page, tmp_dir: tmp_dir} do
    last_slide(page, tmp_dir, 2, [@longer], slide_numbers: false)

    # The list has a space of 1rem, which is 48 pixels, at its right side.
    assert %{"width" => width, "item" => item} = boxes(page, ".screen > .slide")
    assert item["right"] == width - 48

    # Slide 1 of a deck with numbers shows no number.
    last_slide(page, tmp_dir, 1, [@longer])
    assert %{"number" => nil, "item" => ^item} = boxes(page, ".screen > .slide")
  end

  test "the footnotes keep most of their width when a deck moves the number to the left",
       %{page: page, tmp_dir: tmp_dir} do
    css = ":root { --slide-number-right: calc(100vw - 2rem); }"
    last_slide(page, tmp_dir, 2, [@longer], css: css)

    assert %{"width" => width, "number" => number, "item" => item} =
             boxes(page, ".screen > .slide")

    assert number["left"] < width / 2
    assert item["right"] - item["left"] > width * 0.7
  end

  test "a rule of the deck for the list wins", %{page: page, tmp_dir: tmp_dir} do
    last_slide(page, tmp_dir, 2, [@longer], css: ".footnotes { padding-right: 6rem; }")
    assert %{"width" => width, "item" => item} = boxes(page, ".screen > .slide")
    assert item["right"] <= width - 6 * 48
  end

  test "a footnote of a later step keeps its space", %{page: page, tmp_dir: tmp_dir} do
    footnote = Builder.footnote(@longer, at: [from: 2])

    slides = [
      Builder.slide("one"),
      Builder.slide("two", steps: 2, elements: [footnote])
    ]

    deck = Builder.deck(slides, name: "deck", slide_numbers: true)
    open(page, render(deck, tmp_dir) <> "#2")
    first = boxes(page, ".screen > .slide")
    assert_apart(first)

    page |> press("j")
    assert boxes(page, ".screen > .slide") == first
  end
end
