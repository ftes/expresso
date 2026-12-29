defmodule Expresso.E2E.LayoutCheckTest do
  use Expresso.E2E, async: false

  alias PlaywrightEx.{Browser, BrowserContext}

  # Slide 2 holds a formula that is wider than the window. A row of MathML
  # does not break, and the text of `mtext` does. Slide 3 holds a line of code
  # that is too long for its box, and the line shows at step 2.
  defmodule ProblemDeck do
    use Expresso

    name "problem deck"

    slide "good" do
      heading "A good slide"
      text_area(text: "This slide has no problem.")
    end

    slide "wide" do
      math "<math><mrow>#{String.duplicate("<mi>x</mi><mo>+</mo>", 80)}<mn>1</mn></mrow></math>"
    end

    slide "long" do
      code "js" do
        reveal [1, 2]
        text "const a = 1;\nconst b = [#{Enum.join(1..120, ", ")}];\n"
      end
    end
  end

  defmodule GoodDeck do
    use Expresso

    slide "one" do
      heading "One"
      text_area(text: "A short text")
    end

    slide "two" do
      code "elixir" do
        reveal [1, 2]
        text "a = 1\nb = 2\n"
      end
    end
  end

  defp report(page) do
    page
    |> wait_for("document.body.dataset.layout !== undefined")
    |> js("""
    ({
      layout: document.body.dataset.layout,
      heading: document.querySelector("#layout-check p").textContent,
      problems: Array.from(document.querySelectorAll("#layout-check li a"))
        .map((a) => [a.getAttribute("href"), a.textContent])
    })
    """)
  end

  test "?check reports an element past an edge and a line of code that breaks", %{
    page: page,
    tmp_dir: tmp_dir
  } do
    result = page |> open(render(ProblemDeck, tmp_dir) <> "?check") |> report()

    assert result["layout"] == "problems"
    assert result["heading"] == "Layout check at 1280 × 720: 2 problems"

    assert [["#2.1", wide], ["#3.2", long]] = result["problems"]

    assert wide =~
             ~r/^Slide 2, step 1: the math “x\+x\+.*” goes \d+ px past the (left|right) edge$/

    assert long =~ ~r/^Slide 3, step 2: \d+ lines? breaks? in the code “const a = 1;/
  end

  # Slide 1 has no formula, so no layout needs the math font at the load. The
  # check loads each face first, and it measures the formula with its font.
  test "?check measures a formula with the math font", %{page: page, tmp_dir: tmp_dir} do
    page = open(page, render(ProblemDeck, tmp_dir) <> "?check")
    [["#2.1", wide], _long] = report(page)["problems"]
    [_text, reported, edge] = Regex.run(~r/goes (\d+) px past the (\w+) edge$/, wide)

    js(page, ~s|location.hash = "#2.1"|)
    wait_for_position(page, "2.1")

    wait_for(page, """
    document.fonts.status === "loaded" && [...document.fonts].some((face) =>
      face.family.replaceAll('"', "") === "Latin Modern Math" && face.status === "loaded")
    """)

    # The check measures the box of each text of the formula.
    measured =
      js(page, """
      (() => {
        const range = document.createRange();
        const boxes = [...document.querySelectorAll("#slide-2 .math :is(mi, mo, mn)")]
          .map((node) => { range.selectNodeContents(node); return range.getBoundingClientRect(); });
        return #{JSON.encode!(edge)} === "left"
          ? -Math.min(...boxes.map((box) => box.left))
          : Math.max(...boxes.map((box) => box.right)) - window.innerWidth;
      })()
      """)

    assert_in_delta String.to_integer(reported), measured, 1
  end

  test "?check shows the current step again, and a link of the report goes to its step", %{
    page: page,
    tmp_dir: tmp_dir
  } do
    page = open(page, render(ProblemDeck, tmp_dir) <> "?check#1.1")
    report(page)

    assert position(page) == "1.1"
    assert js(page, ~s|document.getElementById("slide-1").style.display|) == "flex"

    js(page, ~s|document.querySelector("#layout-check li a").click()|)
    wait_for(page, ~s|location.hash === "#2.1"|)
    assert js(page, ~s|document.getElementById("slide-2").style.display|) == "flex"

    js(page, ~s|document.querySelector("#layout-check button").click()|)
    assert js(page, ~s|document.getElementById("layout-check")|) == nil
  end

  # The long line of `ProblemDeck`, with `wrap`: the line breaks on purpose.
  defmodule WrapDeck do
    use Expresso

    slide "long" do
      code "js" do
        wrap true
        line_numbers true
        text "const a = 1;\n  const b = [#{Enum.join(1..120, ", ")}];\n"
      end
    end
  end

  # A stat that the style sheet of the deck moves past the right edge.
  defmodule StatDeck do
    use Expresso

    css ".far { translate: 80vw 0; }"

    slide "stat" do
      stat 42 do
        label "cups"
        class "far"
      end
    end
  end

  test "?check reports a stat past an edge", %{page: page, tmp_dir: tmp_dir} do
    result = page |> open(render(StatDeck, tmp_dir) <> "?check") |> report()

    assert [["#1.1", stat]] = result["problems"]
    assert stat =~ ~r/^Slide 1, step 1: the stat “.*cups” goes \d+ px past the right edge$/
  end

  # A stat that counts at step 2 of slide 2. Its end value is wider than the
  # window, and the check must measure that text, not the text "0" of the load.
  defmodule CountDeck do
    use Expresso

    slide "one" do
      heading "One"
    end

    slide "count" do
      heading "Count"

      stat 1_000_000_000_000_000 do
        at from: 2
        count true
      end
    end
  end

  test "?check measures the end value of a stat that counts", %{page: page, tmp_dir: tmp_dir} do
    page = open(page, render(CountDeck, tmp_dir) <> "?check#2.1")
    result = report(page)

    assert [["#2.2", stat]] = result["problems"]

    assert stat =~
             ~r/^Slide 2, step 2: the stat “1,000,000,000,000,000.*” goes \d+ px past the (left|right) edge$/

    # The check shows step 2.1 again, at which the stat does not show, and the
    # number counts back to its start value.
    wait_for(page, ~s|document.querySelector("#slide-2 .stat-count").textContent === "0"|)
  end

  test "?check skips the list of a graph for a screen reader", %{page: page, tmp_dir: tmp_dir} do
    # A node with a long name and no text: its item in the list is wider than
    # the slide, and the SVG itself is small. The SVG is as a tool would give
    # it, so the test needs no tool.
    name = String.duplicate("a node with a long name ", 12)

    svg = """
    <svg viewBox="0 0 100 50"><g id="#{name}" data-graph-kind="node">
    <rect x="10" y="10" width="20" height="20"></rect></g></svg>
    """

    diagram = struct!(Expresso.Builder.diagram("graph.d2", width: "40%"), svg: svg, names: [name])

    deck =
      Expresso.Builder.deck([Expresso.Builder.slide("graph", elements: [diagram])], name: "graph")

    page = open(page, render(deck, tmp_dir) <> "?check")

    assert report(page)["problems"] == []

    list = ~s|document.querySelector("#slide-1 .graph-list").getBoundingClientRect()|
    assert js(page, "#{list}.width") <= 1
  end

  # A tree with a long label in its box at the right. The box cuts the label
  # with an ellipsis, and the full text of the label goes past the right edge.
  defmodule TreeDeck do
    use Expresso

    slide "tree" do
      tree do
        title "Groups"

        node "CEO" do
          node "Sales"
          node "Finance"
          node "Legal"
          node "Platform Engineering and Developer Productivity Group of the Company"
        end
      end
    end
  end

  test "?check measures the part of a label that its box cuts with an ellipsis", %{
    page: page,
    tmp_dir: tmp_dir
  } do
    page = open(page, render(TreeDeck, tmp_dir) <> "?check")

    assert report(page)["problems"] == []

    label = ~s|Array.from(document.querySelectorAll("#slide-1 .tree-label")).at(-1)|

    text =
      ~s|(() => { const range = document.createRange(); range.selectNodeContents(#{label}); return range.getBoundingClientRect(); })()|

    assert js(page, "#{label}.getBoundingClientRect().right") <= js(page, "innerWidth")
    assert js(page, "#{text}.right") > js(page, "innerWidth")
  end

  # A tree of 20 boxes under a heading of two lines. Its SVG scales to the
  # width of the slide, and the HTML text of its boxes scales with it (issue
  # #657).
  defmodule SmallTreeDeck do
    use Expresso

    slide "team" do
      heading "The team of the plant, with each person who works on a line of the plant"

      tree do
        title "The team"

        node "Ana" do
          for n <- 1..20, do: node("Person #{n}", detail: "Line #{n}")
        end
      end
    end
  end

  test "?check reports a tree with text that is too small to read", %{
    page: page,
    tmp_dir: tmp_dir
  } do
    result = page |> open(render(SmallTreeDeck, tmp_dir) <> "?check") |> report()

    assert [["#1.1", small]] = result["problems"]

    assert small =~
             ~r/^Slide 1, step 1: the text in the tree “The team” is \d+(\.\d)? px, less than 1\/60 of the window height \(12 px\)$/
  end

  test "?check measures the HTML text in a foreignObject of a diagram", %{
    page: page,
    tmp_dir: tmp_dir
  } do
    # A formula as HTML in a `foreignObject`, such as Pele gives for a label
    # with math. The SVG is wide, so its text becomes small.
    svg = """
    <svg viewBox="0 0 4000 200"><title>Formula</title>
    <foreignObject class="pele-math" x="0" y="0" width="4000" height="200">
    <div xmlns="http://www.w3.org/1999/xhtml" style="font-size: 40px">x + y</div>
    </foreignObject></svg>
    """

    diagram = struct!(Expresso.Builder.diagram("graph.d2"), svg: svg)

    deck =
      Expresso.Builder.deck([Expresso.Builder.slide("formula", elements: [diagram])],
        name: "formula"
      )

    result = page |> open(render(deck, tmp_dir) <> "?check") |> report()

    assert [["#1.1", small]] = result["problems"]

    assert small =~
             ~r/^Slide 1, step 1: the text in the diagram “Formula” is \d+(\.\d)? px, less than 1\/60 of the window height \(12 px\)$/
  end

  # The name that the check gives to a diagram with each of these SVGs. Each
  # diagram is on a slide of its own, and its width makes it go past the right
  # edge.
  defp diagram_names(page, tmp_dir, svgs) do
    slides =
      for {name, svg, names} <- svgs do
        diagram = struct!(Expresso.Builder.diagram("graph.d2", class: "big"), svg: svg)
        Expresso.Builder.slide(name, elements: [%{diagram | names: names}])
      end

    css = ".big, .big > svg { width: 3000px !important; max-width: none !important; }"
    deck = Expresso.Builder.deck(slides, name: "names", css: css)
    result = page |> open(render(deck, tmp_dir) <> "?check") |> report()

    for [_link, text] <- result["problems"] do
      [_text, name] =
        Regex.run(~r/^Slide \d+, step 1: the (.*) goes \d+ px past the right edge$/, text)

      name
    end
  end

  test "?check names a diagram with the text that a person sees", %{page: page, tmp_dir: tmp_dir} do
    {d2, names} =
      "test/fixtures/d2/flow.svg" |> File.read!() |> Expresso.Element.Diagram.D2.name()

    {graphviz, nodes} =
      "test/fixtures/graphviz/flow.svg"
      |> File.read!()
      |> Expresso.Element.Diagram.Graphviz.name()

    # A label of two lines, a text with a small digit in it, and three texts
    # that no person sees: a description, metadata and the title of a part.
    lines = """
    <svg viewBox="0 0 100 50"><desc>A drawing</desc><metadata>image/svg+xml</metadata>
    <g><title>node1</title><text><tspan x="1" y="9">Web</tspan><tspan x="1" y="19">server</tspan></text></g>
    <text y="40">H<tspan font-size="6">2</tspan>O</text></svg>
    """

    titled = ~s|<svg viewBox="0 0 100 50"><title>The flow</title><text y="9">Web</text></svg>|

    # No text shows, so the name comes from the list for a screen reader.
    paths = """
    <svg viewBox="0 0 100 50"><style>.a { fill: red; }</style>
    <g id="alpha" data-graph-kind="node"><title>node1</title><path d="M0 0H9V9Z"/></g></svg>
    """

    assert diagram_names(page, tmp_dir, [
             {"d2", d2, names},
             {"graphviz", graphviz, nodes},
             {"lines", lines, []},
             {"titled", titled, []},
             {"paths", paths, ["alpha"]}
           ]) == [
             "diagram “App db cache web api replica”",
             "diagram “App web api db replica”",
             "diagram “Web server H2O”",
             "diagram “The flow”",
             "diagram “alpha”"
           ]
  end

  # A diagram from D2 holds its drawing in an `svg` inside the root `svg`. The
  # width option applies to the root only, so the inner `svg` keeps the
  # coordinates of the root.
  defmodule NestedDeck do
    use Expresso

    slide "nested" do
      diagram "test/fixtures/nested.svg" do
        width "80%"
        part "box", at: [from: 2]
      end
    end
  end

  test "?check reports no problem for a diagram with an svg inside its root svg", %{
    page: page,
    tmp_dir: tmp_dir
  } do
    page = open(page, render(NestedDeck, tmp_dir) <> "?check")

    assert report(page)["problems"] == []

    box = &~s|document.querySelector("#slide-1 .diagram #{&1}").getBoundingClientRect()|
    assert js(page, "#{box.("svg.inner")}.left") >= js(page, "#{box.("> svg")}.left") - 1
    assert js(page, "#{box.("svg.inner")}.right") <= js(page, "#{box.("> svg")}.right") + 1
  end

  # A table with a caption, and a table with a long caption that only a screen
  # reader reads. The check measures a table by its box, and a text box by
  # each text in it, so the second table is in a text box.
  defmodule CaptionDeck do
    use Expresso

    slide "captions" do
      table do
        caption "Orders each year"
        header true
        row ["Drink", "Orders"]
        row ["Coffee", "120"]
      end

      text_box do
        table do
          caption "The orders of each drink in each month of the year, in cups"
          caption_hidden true
          row ["Tea", "40"]
        end
      end
    end
  end

  test "?check skips a hidden caption, and a caption shows above its table", %{
    page: page,
    tmp_dir: tmp_dir
  } do
    page = open(page, render(CaptionDeck, tmp_dir) <> "?check")

    assert report(page)["problems"] == []

    hidden = ~s|document.querySelector("#slide-1 .table-caption-hidden").getBoundingClientRect()|
    assert js(page, "#{hidden}.width") <= 1
    assert js(page, "#{hidden}.height") <= 1

    shown = ~s|document.querySelector("#slide-1 .table-caption").getBoundingClientRect()|
    head = ~s|document.querySelector("#slide-1 thead").getBoundingClientRect()|
    assert js(page, "#{shown}.height") > 1
    assert js(page, "#{shown}.bottom") <= js(page, "#{head}.top")
  end

  test "?check reports no problem for a code with wrap, and a broken line is indented", %{
    page: page,
    tmp_dir: tmp_dir
  } do
    page = open(page, render(WrapDeck, tmp_dir) <> "?check")
    result = report(page)

    assert result["problems"] == []

    # The second line breaks into rows. The rows after the first start further
    # in: the line has a padding, and the first row moves back by as much.
    line = ~s|document.querySelectorAll("#slide-1 .code .line")[1]|
    height = js(page, "#{line}.offsetHeight")

    row =
      js(
        page,
        ~s|parseFloat(getComputedStyle(document.querySelector("#slide-1 pre")).lineHeight)|
      )

    padding = js(page, "parseFloat(getComputedStyle(#{line}).paddingInlineStart)")
    indent = js(page, "parseFloat(getComputedStyle(#{line}).textIndent)")

    assert height > 2 * row
    assert padding > 0
    assert_in_delta indent, -padding, 0.5
  end

  test "?check reports no problem for a deck that fits", %{page: page, tmp_dir: tmp_dir} do
    result = page |> open(render(GoodDeck, tmp_dir) <> "?check") |> report()

    assert result["layout"] == "ok"
    assert result["heading"] == "Layout check at 1280 × 720: no problems"
    assert result["problems"] == []
  end

  test "a deck without ?check gets no report", %{page: page, tmp_dir: tmp_dir} do
    page = open(page, render(ProblemDeck, tmp_dir))

    assert js(page, ~s|document.getElementById("layout-check")|) == nil
    assert js(page, "document.body.dataset.layout") == nil
  end

  test "the talk about Line 4 fits a window of 1920 × 1080", %{
    browser: browser,
    tmp_dir: tmp_dir
  } do
    {:ok, context} =
      Browser.new_context(browser.guid,
        timeout: 10_000,
        viewport: %{width: 1920, height: 1080},
        reduced_motion: "reduce"
      )

    on_exit(fn -> BrowserContext.close(context.guid, timeout: 10_000) end)
    {:ok, page} = BrowserContext.new_page(context.guid, timeout: 10_000)

    {value, _bindings} = Code.eval_file("examples/line4/line4.exs")
    result = page |> open(render(value, tmp_dir) <> "?check") |> report()

    assert result["problems"] == []
    assert result["layout"] == "ok"
  end

  # The example of "Read a report" in docs/how-to/check-the-layout.md has two
  # problems on purpose, and the guide shows its report.
  @broken "examples/animations/layout_check.exs"

  # The size of the GIFs of the guides, of the presenter pages and of the themes.
  test "each example deck fits a window of 1280 × 720", %{browser: browser, tmp_dir: tmp_dir} do
    {:ok, context} =
      Browser.new_context(browser.guid,
        timeout: 10_000,
        viewport: %{width: 1280, height: 720},
        reduced_motion: "reduce"
      )

    on_exit(fn -> BrowserContext.close(context.guid, timeout: 10_000) end)
    {:ok, page} = BrowserContext.new_page(context.guid, timeout: 10_000)

    decks = Mix.Tasks.Expresso.Gifs.examples() |> Enum.map(& &1.deck) |> Enum.uniq()

    problems =
      for deck <- decks,
          {value, _bindings} = Code.eval_file(deck),
          problem <-
            page |> open(render(value, tmp_dir) <> "?check") |> report() |> Map.fetch!("problems"),
          do: {deck, problem}

    {broken, problems} = Enum.split_with(problems, &(elem(&1, 0) == @broken))

    assert problems == []

    assert Enum.map(broken, fn {_deck, [position, _text]} -> position end) == ["#1.1", "#2.2"]
  end
end
