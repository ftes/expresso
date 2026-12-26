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
    {slide, opts} = Keyword.pop(opts, :slide, [])
    slide = Builder.slide("two", Keyword.merge([steps: 3, elements: elements], slide))
    check(page, tmp_dir, [Builder.slide("one"), slide], opts)
  end

  # The names of the cases that the check reports. Each case has a name and one
  # element, and the element is on a slide of its own. Thus one page checks each
  # case. Slide 1 shows no number, so the cases start at slide 2.
  defp reported(page, tmp_dir, cases, opts \\ []) do
    slides =
      for {name, element} <- cases, do: Builder.slide(Atom.to_string(name), elements: [element])

    for problem <- check(page, tmp_dir, [Builder.slide("one") | slides], opts) do
      assert [_text, number] =
               Regex.run(~r/^Slide (\d+), step 1: .* goes under the slide number$/, problem)

      cases |> Enum.at(String.to_integer(number) - 2) |> elem(0)
    end
  end

  defp check(page, tmp_dir, slides, opts) do
    {css, opts} = Keyword.pop(opts, :css, "")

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

  # The cases of `reported/4` for drawings of 200 by 200 pixels in the right
  # corner at the bottom. The letters of the number are between 55 and 89 units
  # from the left side, and between 84 and 92 units from the top. The blue square
  # makes the drawing larger than each other mark, so no mark is its ground.
  defp drawings(cases) do
    for {name, marks} <- cases do
      {name, diagram(~s(<rect width="20" height="20" fill="blue"/>) <> marks, class: "corner")}
    end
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

  test "?check reports the border of a shape that goes through the number, with a fill or without",
       %{page: page, tmp_dir: tmp_dir} do
    # The right side of the rectangle and the curve of the ellipse go through the
    # number.
    rect = [x: "70%", y: "85%", width: "27%", height: "14%"]
    ellipse = [x: "70%", y: "85%", width: "28%", height: "14%"]

    cases = [
      rect: Builder.shape(:rect, rect),
      filled_rect: Builder.shape(:rect, [fill: true] ++ rect),
      ellipse: Builder.shape(:ellipse, ellipse),
      filled_ellipse: Builder.shape(:ellipse, [fill: true] ++ ellipse),
      # The outer edge is around the number, and the inner edge goes through it.
      low_bar: rect(x: "0%", y: "95%", width: "100%", height: "5%", fill: true),
      # The number is fully on the side at the bottom, which is 96 pixels high.
      thick: rect(x: "50%", y: "50%", width: "50%", height: "50%", class: "thick")
    ]

    css = ".thick { --shape-width: 96px; }"
    assert reported(page, tmp_dir, cases, css: css) == Keyword.keys(cases)
  end

  test "?check reports a mark of a diagram only for a fill or a stroke that shows at the number",
       %{page: page, tmp_dir: tmp_dir} do
    # The edge at the bottom of the mark goes through the number.
    through = fn style -> ~s(<rect x="50" y="50" width="45" height="38" style="#{style}"/>) end
    # The number is fully inside the mark, and its stroke is around the number.
    around = fn style -> ~s(<rect x="50" y="50" width="45" height="48" style="#{style}"/>) end
    red = "stroke: red; stroke-width: 3"

    shown = [
      no_fill: through.("fill: none; #{red}"),
      transparent: through.("fill: transparent; #{red}"),
      fill_opacity: through.("fill: red; fill-opacity: 0; #{red}"),
      turned: ~s[<g transform="rotate(90 72 65)">#{through.("fill: transparent; #{red}")}</g>],
      gradient: """
      <linearGradient id="fade"><stop stop-color="red"/></linearGradient>
      #{around.("fill: url(#fade)")}
      """,
      half_fill: around.("fill: rgb(255 0 0 / 0.5)"),
      gradient_stroke: """
      <linearGradient id="line" gradientUnits="userSpaceOnUse"><stop stop-color="red"/></linearGradient>
      #{through.("fill: none; stroke: url(#line); stroke-width: 3")}
      """,
      fill_and_stroke: around.("fill: white; #{red}"),
      # The fill of the tag inside the `use` shows, and the `use` has no fill.
      use: """
      <defs><rect id="red" x="50" y="50" width="45" height="48" fill="red"/></defs>
      <use href="#red" fill="none"/>
      """
    ]

    hidden = [
      frame: around.("fill: transparent; #{red}"),
      frame_opacity: around.("fill: red; fill-opacity: 0; #{red}"),
      zero_opacity: around.("fill: red; fill-opacity: 0"),
      zero_percent: around.("fill: red; fill-opacity: 0%"),
      srgb: around.("fill: color(srgb 1 0 0 / 0)"),
      hex: around.("fill: #f000"),
      oklch: around.("fill: oklch(0.6 0.2 30 / 0)"),
      mix: around.("fill: color-mix(in srgb, red 0%, transparent)"),
      stroke_none: through.("fill: transparent; stroke: none; stroke-width: 3"),
      stroke_width: through.("fill: transparent; stroke: red; stroke-width: 0"),
      stroke_opacity: through.("fill: none; #{red}; stroke-opacity: 0"),
      stroke_color: through.("fill: none; stroke: rgb(255 0 0 / 0); stroke-width: 3"),
      # The number is on the stroke, which does not show, and not on the fill.
      stroke_outside: """
      <rect x="50" y="50" width="45" height="20"
            style="fill: red; stroke: transparent; stroke-width: 60"/>
      """,
      clear_use: """
      <defs><rect id="clear" x="50" y="50" width="45" height="48"/></defs>
      <use href="#clear" fill="transparent"/>
      """,
      opacity: around.("fill: red; opacity: 0"),
      parent: ~s(<g opacity="0">#{around.("fill: red")}</g>)
    ]

    css = ".corner > svg { width: 200px; height: 200px; }"
    cases = drawings(shown ++ hidden)
    assert reported(page, tmp_dir, cases, css: css) == Keyword.keys(shown)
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

  test "?check reports no problem for a shape with no text that holds the whole number",
       %{page: page, tmp_dir: tmp_dir} do
    ellipse = [x: "80%", y: "80%", width: "40%", height: "40%"]

    cases = [
      bar: rect(x: "0%", y: "90%", width: "100%", height: "10%", fill: true),
      filled_ellipse: Builder.shape(:ellipse, [fill: true] ++ ellipse),
      frame: rect(x: "90%", y: "90%", width: "9.5%", height: "9%"),
      ellipse: Builder.shape(:ellipse, ellipse)
    ]

    assert reported(page, tmp_dir, cases) == []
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
