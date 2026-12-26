defmodule Expresso.E2E.CheckNumberTest do
  use Expresso.E2E, async: false

  alias Expresso.Builder

  # The style of the decks. `corner` puts an element into the right corner at the
  # bottom of the window, on top of the slide number.
  @css """
  .corner { position: fixed; right: 0; bottom: 0; }
  .wide { width: 100vw; text-align: left; }
  .fill { inset: 0; }
  .fill > img, .fill > svg { width: 100vw; height: 100vh; }
  .late { visibility: hidden; }
  """

  # The problems of the elements on slide 2 of a deck with slide numbers, at the
  # size of the page. Each document has a name of its own, because the browser
  # does not load the same address again.
  defp problems(page, tmp_dir, elements, opts \\ []) do
    {css, opts} = Keyword.pop(opts, :css, "")
    {slide, opts} = Keyword.pop(opts, :slide, [])

    slides = [
      Builder.slide("one"),
      Builder.slide("two", Keyword.merge([steps: 3, elements: elements], slide))
    ]

    deck =
      Builder.deck(
        slides,
        Keyword.merge([name: "deck", slide_numbers: true, css: @css <> css], opts)
      )

    name = "deck-#{System.unique_integer([:positive])}"

    page
    |> open(render(deck, tmp_dir, name) <> "?check")
    |> wait_for("document.body.dataset.layout !== undefined")
    |> js(~s|[...document.querySelectorAll("#layout-check li a")].map((a) => a.textContent)|)
  end

  defp under(element, step \\ 1),
    do: ["Slide 2, step #{step}: the #{element} goes under the slide number"]

  defp text(text, opts \\ []), do: Builder.text_area([text: text] ++ opts)

  defp rect(opts) do
    Builder.shape(:rect, Keyword.merge([x: "72%", y: "91%", width: "28%", height: "8%"], opts))
  end

  # A diagram with the drawing `marks` in a box of 100 by 100. The class `fill`
  # makes its SVG as large as the window, so the drawing is in the center, and
  # the SVG has empty space at the left side and at the right side.
  defp diagram(marks, opts) do
    svg = ~s(<svg viewBox="0 0 100 100"><title>Flow</title>#{marks}</svg>)
    struct!(Builder.diagram("flow.svg", Keyword.merge([class: "corner fill"], opts)), svg: svg)
  end

  for {width, height} <- [{1920, 1080}, {1280, 720}, {1024, 768}, {390, 844}] do
    test "?check reports a shape with a text under the number at #{width} by #{height} pixels",
         %{browser: browser, tmp_dir: tmp_dir} do
      page = new_page(browser, viewport: %{width: unquote(width), height: unquote(height)})

      assert problems(page, tmp_dir, [rect(text: "Report of 2025")]) ==
               under("shape “Report of 2025”")
    end

    test "?check reports a text under the number, and not a box, at #{width} by #{height} pixels",
         %{browser: browser, tmp_dir: tmp_dir} do
      page = new_page(browser, viewport: %{width: unquote(width), height: unquote(height)})

      assert problems(page, tmp_dir, [text("The source of the data", class: "corner")]) ==
               under("text area “The source of the data”")

      # The box of this text goes under the number, and its text does not.
      assert problems(page, tmp_dir, [text("The source", class: "corner wide")]) == []
    end
  end

  test "?check reports a shape with a fill, an image, a diagram and a line that goes through the number",
       %{page: page, tmp_dir: tmp_dir} do
    # The left edge of each shape goes through the number.
    assert problems(page, tmp_dir, [rect(x: "96%", width: "4%", fill: true)]) == under("shape")

    ellipse =
      Builder.shape(:ellipse, x: "96%", y: "90%", width: "10%", height: "20%", fill: true)

    assert problems(page, tmp_dir, [ellipse]) == under("shape")

    image = Builder.image("test/fixtures/dark.png", alt: "A photo", class: "corner")
    assert problems(page, tmp_dir, [image]) == under("image “A photo”")

    # The number is on the circle at the right side of the drawing.
    marks = ~s(<rect width="40" height="40" fill="red"/><circle cx="80" cy="80" r="20"/>)
    circle = diagram(marks, class: "corner")
    css = ".corner > svg { width: 200px; }"
    assert problems(page, tmp_dir, [circle], css: css) == under("diagram “Flow”")

    line = Builder.shape(:line, from: ["50%", "50%"], to: ["99%", "99%"])
    assert problems(page, tmp_dir, [line]) == under("shape")
  end

  test "?check gives a diagram and a tree their own name, and not the name of a part",
       %{page: page, tmp_dir: tmp_dir} do
    # D2 gives the class `shape` to the group of each box.
    marks = """
    <g class="shape"><rect width="40" height="40" fill="blue"/></g>
    <g class="shape"><rect x="50" y="50" width="50" height="50" fill="red"/></g>
    """

    css = ".corner > svg { width: 200px; }"

    assert problems(page, tmp_dir, [diagram(marks, class: "corner")], css: css) ==
             under("diagram “Flow”")

    # The number is in the center of the window, on the one box of the tree.
    tree = Builder.tree(title: "The team", elements: [Builder.node("Ana")])
    css = ":root { --slide-number-right: 45vw; --slide-number-bottom: 45vh; }"
    assert problems(page, tmp_dir, [tree], css: css) == under("tree “The team”")
  end

  test "?check reports a box of a tree under the number, and not the space between two boxes",
       %{page: page, tmp_dir: tmp_dir} do
    nodes = [
      Builder.node("Ana"),
      Builder.node("Ben", parent: "Ana"),
      Builder.node("Eve", parent: "Ana")
    ]

    tree = Builder.tree(title: "The team", elements: nodes)

    # The center of the number on the center of an element of the tree.
    at = fn left, top ->
      ":root { --slide-number-right: auto; --slide-number-bottom: auto; } " <>
        ".slide-number { left: #{left}px; top: #{top}px; translate: -50% -50%; }"
    end

    open(page, render(Builder.deck([Builder.slide("two", elements: [tree])]), tmp_dir, "places"))

    [[left, top], [right, _]] =
      js(page, """
      [...document.querySelectorAll(".screen .tree-node")].slice(1).map((node) => {
        const box = node.getBoundingClientRect();
        return [box.x + box.width / 2, box.y + box.height * 0.8];
      })
      """)

    assert problems(page, tmp_dir, [tree], css: at.(left, top)) == under("tree “The team”")
    assert problems(page, tmp_dir, [tree], css: at.((left + right) / 2, top)) == []
  end

  test "?check gives a problem one time, at the first step that has it",
       %{page: page, tmp_dir: tmp_dir} do
    assert problems(page, tmp_dir, [rect(text: "Late", at: [from: 2])]) ==
             under("shape “Late”", 2)

    moves = text("A text that moves", on: [Builder.on(3, set: [y: "40vh"])], class: "end")
    css = ".end { position: fixed; right: 0; bottom: 40vh; }"
    assert problems(page, tmp_dir, [moves], css: css) == under("text area “A text that moves”", 3)
  end

  test "?check reports a text under a number that the deck moves",
       %{page: page, tmp_dir: tmp_dir} do
    heading = [slide: [heading: "The heading of the slide"]]
    css = ":root { --slide-number-right: 50vw; --slide-number-bottom: 80vh; }"

    assert problems(page, tmp_dir, [], heading) == []

    assert problems(page, tmp_dir, [], [css: css] ++ heading) ==
             under("heading “The heading of the slide”")
  end

  test "?check reports no problem for an empty part of a shape, an image or a diagram",
       %{page: page, tmp_dir: tmp_dir} do
    # A frame with no text and no fill, and an ellipse with the number outside
    # its curve.
    assert problems(page, tmp_dir, [rect([])]) == []

    ellipse =
      Builder.shape(:ellipse,
        x: "0%",
        y: "0%",
        width: "100%",
        height: "100%",
        fill: true,
        text: "All"
      )

    assert problems(page, tmp_dir, [ellipse]) == []

    # The line goes from corner to corner, and its box holds the number.
    line = Builder.shape(:line, from: ["0%", "99%"], to: ["99%", "0%"])
    assert problems(page, tmp_dir, [line]) == []

    # The picture and the drawing are square, so they do not fill the window.
    image = Builder.image("test/fixtures/dot.png", class: "corner fill")
    assert problems(page, tmp_dir, [image]) == []

    square = ~s(<rect width="100" height="100" fill="red"/>)
    assert problems(page, tmp_dir, [diagram(square, [])]) == []
  end

  test "?check reports no problem for a filled shape with no text that holds the whole number",
       %{page: page, tmp_dir: tmp_dir} do
    bar = rect(x: "0%", y: "90%", width: "100%", height: "10%", fill: true)
    assert problems(page, tmp_dir, [bar]) == []

    ellipse =
      Builder.shape(:ellipse, x: "80%", y: "80%", width: "40%", height: "40%", fill: true)

    assert problems(page, tmp_dir, [ellipse]) == []
  end

  test "?check reports no problem for the background of a slide and of a diagram, and for a footnote",
       %{page: page, tmp_dir: tmp_dir} do
    background = [background: [image: "test/fixtures/dark.png"]]
    assert problems(page, tmp_dir, [text("Text")], slide: background) == []

    # A drawing as wide as the window, with a ground and a small box at the left.
    marks = """
    <rect x="-100" width="300" height="100" fill="white"/>
    <rect x="-60" y="60" width="20" height="20" fill="red"/>
    <rect x="100" y="60" width="60" height="40" fill="transparent"/>
    """

    assert problems(page, tmp_dir, [diagram(marks, [])],
             css: ".fill > svg { overflow: visible; }"
           ) ==
             []

    footnote = Builder.footnote(String.duplicate("A long source of the claim. ", 12))
    assert problems(page, tmp_dir, [footnote]) == []
  end

  test "?check reports no problem for an element that does not show, and for a slide with no number",
       %{page: page, tmp_dir: tmp_dir} do
    assert problems(page, tmp_dir, [rect(text: "Hidden", class: "late")]) == []
    assert problems(page, tmp_dir, [rect(text: "Text")], slide_numbers: false) == []

    hidden = ".slide-number { visibility: hidden; }"
    assert problems(page, tmp_dir, [rect(text: "Text")], css: hidden) == []
  end

  # A line of text directly over the number: the boxes of the two lines
  # overlap, and the letters do not.
  test "?check reports no problem for a text near the number", %{page: page, tmp_dir: tmp_dir} do
    near = text("The source of the data", class: "near")

    css = fn bottom ->
      ".near { position: fixed; right: 0; bottom: #{bottom}; line-height: 1; }"
    end

    assert problems(page, tmp_dir, [near], css: css.("0.6rem")) == []
    assert problems(page, tmp_dir, [near], css: css.("0.2rem")) != []
  end
end
