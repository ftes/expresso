defmodule Expresso.E2E.BackgroundTest do
  use Expresso.E2E, async: false

  # Slide 1 has an image with a dim layer and notes. Slide 2 has an image that
  # the slide contains, at the right and the bottom. Slide 3 takes the color
  # of the deck. Slide 4 has a gradient, and slide 5 has no background.
  defmodule Deck do
    use Expresso

    name "background deck"
    background color: :code_background

    slide "photo" do
      background image: "test/fixtures/dark.png", dim: 0.4
      heading "A photo"
      notes "The notes of the photo."

      text_box do
        text_area(text: "The text")
      end
    end

    slide "contain" do
      background image: "test/fixtures/halves.png", fit: :contain, position: "right bottom"
      heading "Contain"
    end

    slide "deck" do
      heading "The color of the deck"
    end

    slide "gradient" do
      background gradient: [:accent, :background], angle: 135
      heading "A gradient"
    end

    slide "none" do
      background :none
      heading "No background"
    end
  end

  setup %{page: page, tmp_dir: tmp_dir} do
    %{page: open(page, render(Deck, tmp_dir))}
  end

  # The box of an element, as a list of four whole numbers.
  defp box(page, selector) do
    js(page, """
    (() => {
      const box = document.querySelector(#{JSON.encode!(selector)}).getBoundingClientRect();
      return [box.left, box.top, box.width, box.height].map(Math.round);
    })()
    """)
  end

  defp style(page, selector, property) do
    js(
      page,
      "getComputedStyle(document.querySelector(#{JSON.encode!(selector)}))[#{JSON.encode!(property)}]"
    )
  end

  test "the image covers the slide, behind its content", %{page: page} do
    assert box(page, "#slide-1 > .slide-background") == box(page, "#slide-1")
    assert box(page, "#slide-1 .slide-background-image") == [0, 0, 1280, 720]

    # The slide is a stacking context, and the background is under its content.
    assert style(page, "#slide-1", "isolation") == "isolate"
    assert style(page, "#slide-1 > .slide-background", "zIndex") == "-1"
    assert style(page, "#slide-1 .slide-background-image", "objectFit") == "cover"

    # The text is the top element at its place, so a click goes to the slide.
    assert js(page, """
           (() => {
             const text = document.querySelector("#slide-1 .text-area");
             const box = text.getBoundingClientRect();
             const top = document.elementFromPoint(box.x + box.width / 2, box.y + box.height / 2);
             return text.contains(top);
           })()
           """)
  end

  test "the dim layer has the background color of the theme and the opacity of the option", %{
    page: page
  } do
    theme =
      js(page, "getComputedStyle(document.documentElement).getPropertyValue('--background')")

    assert style(page, "#slide-1 .slide-background-dim", "opacity") == "0.4"

    assert page |> style("#slide-1 .slide-background-dim", "backgroundColor") |> rgb() ==
             js(page, """
             (() => {
               const probe = document.createElement("div");
               probe.style.color = #{JSON.encode!(theme)};
               document.body.append(probe);
               const color = getComputedStyle(probe).color;
               probe.remove();
               return color;
             })()
             """)
             |> rgb()
  end

  test "an image with the fit contain keeps its place", %{page: page} do
    page |> press("j")

    assert style(page, "#slide-2 .slide-background-image", "objectFit") == "contain"
    assert style(page, "#slide-2 .slide-background-image", "objectPosition") == "100% 100%"
  end

  test "the color of the deck, a gradient, and a slide with no background", %{page: page} do
    code =
      js(page, "getComputedStyle(document.documentElement).getPropertyValue('--code-background')")

    page |> keys(["j", "j"])
    assert position(page) == "3.1"

    assert page |> style("#slide-3 .slide-background-fill", "backgroundColor") |> rgb() ==
             js(page, """
             (() => {
               const probe = document.createElement("div");
               probe.style.color = #{JSON.encode!(code)};
               document.body.append(probe);
               const color = getComputedStyle(probe).color;
               probe.remove();
               return color;
             })()
             """)
             |> rgb()

    assert style(page, "#slide-4 .slide-background-fill", "backgroundImage") =~
             ~r/^linear-gradient\(135deg, /

    assert js(page, "document.querySelector('#slide-5 .slide-background')") == :null
  end

  test "the handout view shows the background, and the notes have a color of their own", %{
    page: page
  } do
    page |> press("p")

    assert js(page, """
           getComputedStyle(document.querySelector(
             '.handout-page[data-slide="1"] .slide-background-image')).display
           """) == "block"

    transparent = ["rgba(0, 0, 0, 0)", "transparent"]

    refute js(page, """
           getComputedStyle(document.querySelector('.handout-page[data-slide="1"] .notes'))
             .backgroundColor
           """) in transparent
  end

  test "paper gets one page for each slide, with the background", %{page: page} do
    assert pdf_pages(page) == 5
  end
end

defmodule Expresso.E2E.BackgroundCheckTest do
  # The check starts its own headless browser, as in `Expresso.E2E.CheckTest`.
  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias Expresso.Builder

  @moduletag :e2e
  @moduletag :tmp_dir
  @moduletag timeout: 300_000

  setup_all do
    shell = Expresso.Check.Browser.playwright()

    if System.get_env("EXPRESSO_CHROMIUM") == nil and shell != nil do
      System.put_env("EXPRESSO_CHROMIUM", shell)
      on_exit(fn -> System.delete_env("EXPRESSO_CHROMIUM") end)
    end

    :ok
  end

  @fixtures Path.expand("../fixtures", __DIR__)

  # The default theme gives dark text. Slide 1 puts it on a dark image, and
  # slide 2 puts it on the same image with a strong dim layer. Slide 3 has a
  # light image. Slide 4 has an image with a dark half at the left, and its
  # heading is on the two halves. Slide 5 has a dark color with a strong dim
  # layer. Slide 6 shows a text on a dark gradient at step 2 only. Slide 7
  # has a text with a background of its own on the dark image. Slide 8 has a
  # translucent text on the light image, and slide 9 has a transparent text
  # on the dark image. Slide 10 has a pale text in `oklch()` on the light
  # image, which the computed style keeps. Slide 11 has a chart on the dark
  # image, with white `color` and dark `fill` for its text. Slide 12 has a
  # chart on the same image, with black `color` and white `fill`. SVG text
  # paints with `fill`, so slide 11 fails and slide 12 passes.
  @deck """
  defmodule BackgroundCheckDeck do
    use Expresso

    name "background check deck"
    root #{inspect(@fixtures)}
    css ".own { background: #ffffff; } .faint { color: rgba(0, 0, 0, 0.12); } " <>
          ".clear { color: transparent; } .pale { color: oklch(0.97 0 0); } " <>
          ".ink { color: #ffffff; } .ink text { fill: #222222; } " <>
          ".glow { color: #000000; } .glow text { fill: #ffffff; }"

    slide "dark" do
      background "dark.png"
      heading "On a dark photo"
    end

    slide "dimmed" do
      background image: "dark.png", dim: 0.85
      heading "With a dim layer"
    end

    slide "light" do
      background "light.png"
      heading "On a light photo"
    end

    slide "halves" do
      background "halves.png"
      heading "On the two halves of a photo"
    end

    slide "later" do
      background color: "#101828", dim: 0.9

      text_box do
        text_area(text: "First")
      end
    end

    slide "steps" do
      background gradient: ["#101828", "#202838"], angle: 90
      steps 2

      text_box do
        at 2
        text_area(text: "At step 2")
      end
    end

    slide "own" do
      background "dark.png"
      sr_heading false

      text_box do
        text_area(text: "On white", class: "own")
      end
    end

    slide "faint" do
      background "light.png"
      sr_heading false

      text_box do
        text_area(text: "Faint", class: "faint")
      end
    end

    slide "clear" do
      background "dark.png"
      sr_heading false

      text_box do
        text_area(text: "Clear", class: "clear")
      end
    end

    slide "pale" do
      background "light.png"
      sr_heading false

      text_box do
        text_area(text: "Pale", class: "pale")
      end
    end

    slide "ink" do
      background "dark.png"
      sr_heading false

      chart :bar do
        title "Orders"
        class "ink"
        categories ["2024", "2025"]
        series "Orders", [120, 180]
      end
    end

    slide "glow" do
      background "dark.png"
      sr_heading false

      chart :bar do
        title "Orders"
        class "glow"
        categories ["2024", "2025"]
        series "Orders", [120, 180]
      end
    end
  end
  """

  defp check(dir, source, level) do
    input = Path.join(dir, "deck.exs")
    name = "Deck#{System.unique_integer([:positive])}"
    File.write!(input, String.replace(source, ~r/defmodule \w+/, "defmodule #{name}"))

    output =
      capture_io(fn ->
        send(self(), {:status, Expresso.Check.run(input, nil, level, [])})
      end)

    assert_received {:status, status}
    {status, output}
  end

  # The place and the elements of each problem with the rule
  # `background-contrast`.
  defp background_problems(output) do
    for line <- String.split(output, "\n"), line =~ "background-contrast" do
      [where, rest] = String.split(line, ": background-contrast, ", parts: 2)
      [_help, elements] = String.split(rest, "a higher dim: ", parts: 2)
      {String.replace_prefix(where, "  - ", ""), elements}
    end
  end

  test "--check=a11y names each text with a low contrast on the background of its slide", %{
    tmp_dir: dir
  } do
    {status, output} = check(dir, @deck, :a11y)

    assert status == 1

    assert background_problems(output) == [
             {"Slide 1 “dark”, step 1",
              "the text “background check deck”, the heading “On a dark photo”"},
             {"Slide 4 “halves”, step 1", "the heading “On the two halves of a photo”"},
             {"Slide 6 “steps”, step 2", "the text area “At step 2”"},
             {"Slide 8 “faint”, step 1", "the text area “Faint”"},
             {"Slide 10 “pale”, step 1", "the text area “Pale”"},
             {"Slide 11 “ink”, step 1", "the chart “Orders”"}
           ]

    assert output =~
             "background-contrast, Text must have a contrast of 4.5:1 on the background of " <>
               "its slide, or 3:1 for large text. Give the background option a higher dim: "
  end

  # The css option gives `--accent` in `oklch()`, which the computed style
  # keeps. The slide is dark, and its dark text is on a light color layer, so
  # the text passes. The canvas must draw the color layer. Without it, the
  # canvas shows the dark slide only, and the text fails.
  @modern """
  defmodule BackgroundModernDeck do
    use Expresso

    name "background modern deck"
    css ":root { --background: #111111; --accent: oklch(0.98 0 0); } .dark { color: #222222; }"

    slide "layer" do
      background color: :accent
      sr_heading false

      text_box do
        text_area(text: "Dark", class: "dark")
      end
    end
  end
  """

  test "--check=a11y draws a color layer that is in a modern color space", %{tmp_dir: dir} do
    {_status, output} = check(dir, @modern, :a11y)

    refute output =~ "background-contrast"
  end

  # The gradient has one stop in `oklch()` and one in `rgb()`. Both stops are
  # light, and the text is dark, so the text passes. The canvas must draw the
  # gradient. Without it, the canvas shows the dark slide only, and the text
  # fails.
  @modern_gradient """
  defmodule BackgroundModernGradientDeck do
    use Expresso

    name "background modern gradient deck"
    css ":root { --background: #111111; --accent: oklch(0.98 0 0); } .dark { color: #222222; }"

    slide "gradient" do
      background gradient: [:accent, "#ffffff"], angle: 135
      sr_heading false

      text_box do
        text_area(text: "Dark", class: "dark")
      end
    end
  end
  """

  test "--check=a11y draws a gradient with a stop in a modern color space", %{tmp_dir: dir} do
    {_status, output} = check(dir, @modern_gradient, :a11y)

    refute output =~ "background-contrast"
  end

  # A `rect` in the SVG of a tree draws the background of a box, and axe-core
  # and the check of the background read the background color of HTML elements.
  # The slide is light. The text of the first tree is white on black boxes. The
  # text of the second tree is grey on white boxes, and its boxes also have the
  # bar of a value and the bar of the state `highlight`.
  @tree """
  defmodule BackgroundTreeDeck do
    use Expresso

    name "background tree deck"

    css ".good { --tree-box: #111111; --tree-text: #ffffff; } " <>
          ".low { --tree-box: #ffffff; --tree-text: #aaaaaa; }"

    slide "good" do
      background color: "#eeeeee"
      sr_heading false

      tree do
        title "Good"

        node "White on black" do
          class "good"
        end
      end
    end

    slide "low" do
      background color: "#eeeeee"
      sr_heading false

      tree do
        title "Low"
        bar true

        node "Files" do
          class "low"

          node "Grey on white" do
            class "low"
            value 5
            on 1, state: :highlight
          end
        end
      end
    end
  end
  """

  test "--check=a11y measures the text of a tree on the background of its box", %{tmp_dir: dir} do
    {_status, output} = check(dir, @tree, :a11y)

    refute output =~ "background-contrast"
    refute output =~ "Slide 1 “good”, step 1: color-contrast"
    assert output =~ ~r/Slide 2 “low”, step 1: color-contrast, .*: the tree “/
  end

  # The text is black on a white slide. `set: [opacity: x]` writes `--opacity`,
  # and the style sheet applies it in `filter: opacity()`. The computed
  # `opacity` stays 1. At 0.3, the text paints as grey with a contrast under
  # 4.5:1. A text with a filter opacity of 0 does not show, so it has no finding. An ancestor with
  # a partial `opacity` has the same effect as the filter.
  @faded """
  defmodule BackgroundFadedDeck do
    use Expresso

    name "background faded deck"
    css ":root { --background: #ffffff; } .black { color: #000000; } .ghost { opacity: 0.3; } .gone { color: #ffffff; filter: opacity(0); }"

    slide "filter" do
      background color: :background
      sr_heading false
      steps 2

      text_box do
        class "black"
        on 2, set: [opacity: 0.3]
        text_area(text: "Filter")
      end
    end

    slide "gone" do
      background color: :background
      sr_heading false

      text_box do
        class "gone"
        text_area(text: "Gone")
      end
    end

    slide "ancestor" do
      background color: :background
      sr_heading false

      text_box do
        class "black ghost"
        text_area(text: "Ancestor")
      end
    end
  end
  """

  test "--check=a11y measures the text with the filter opacity and the opacity of an ancestor", %{
    tmp_dir: dir
  } do
    {_status, output} = check(dir, @faded, :a11y)

    assert [{"Slide 1 “filter”, step 2", _}, {"Slide 3 “ancestor”, step 1", _}] =
             background_problems(output)
  end

  # The color of each slide is dark, and so is the background. The texts that
  # the eye sees have a light color or a light box, except in the slides "low",
  # "beside" and "frames". The list of a tree, the text of a stat, a hidden
  # caption, and a text with a class of the deck are for a screen reader only,
  # and they keep the dark color. The class `reader` cuts its box with
  # `overflow`, and not with a `clip-path`. The tree with frames also holds a
  # small copy of each frame for paper.
  @hidden """
  defmodule BackgroundHiddenDeck do
    use Expresso

    name ""
    css ".box { --tree-text: #111111; --tree-box: #ffffff; } " <>
          ".dark { --tree-text: #222222; --tree-box: transparent; } " <>
          ".light .stat-value { color: #111111; } " <>
          ".light :is(.stat-number, .stat-label, th, td), .lit { color: #ffffff; } " <>
          ".reader { position: absolute; width: 1px; height: 1px; overflow: hidden; }"

    slide "tree" do
      background color: "#111111"
      sr_heading false

      tree do
        title "Tree"
        node "Black on white", class: "box"
      end
    end

    slide "low" do
      background color: "#111111"
      sr_heading false

      tree do
        title "Tree"
        node "Black on black", class: "dark"
      end
    end

    slide "stat" do
      background color: "#111111"
      sr_heading false

      stat 42 do
        label "cups"
        class "light"
        count true
      end
    end

    slide "caption" do
      background color: "#111111"
      sr_heading false

      table do
        caption "Keys"
        caption_hidden true
        class "light"
        header true
        row ["Key", "Action"]
        row ["j", "Next step"]
      end
    end

    slide "class" do
      background color: "#111111"
      sr_heading false

      text_box do
        text_area(text: "For a reader", class: "reader")
        text_area(text: "For the eye", class: "lit")
      end
    end

    slide "beside" do
      background color: "#111111"
      sr_heading false

      text_box do
        text_area(text: "For a reader", class: "reader")
        text_area(text: "Dark")
      end
    end

    slide "frames" do
      background color: "#111111"
      sr_heading false

      tree do
        title "Team"
        class "dark"

        frame "Before" do
          node "Ana"
        end

        frame "After" do
          node "Ben"
        end
      end
    end
  end
  """

  test "--check=a11y does not measure a text that only a screen reader reads", %{tmp_dir: dir} do
    {_status, output} = check(dir, @hidden, :a11y)

    assert background_problems(output) == [
             {"Slide 2 “low”, step 1", "the tree “Black on black”"},
             {"Slide 6 “beside”, step 1", "the text area “Dark”"},
             {"Slide 7 “frames”, step 1", "the tree “Ana Ben Before After”"}
           ]
  end

  # An SVG as Graphviz gives it, so the test needs no tool. The names of its
  # nodes give the list for a screen reader, in the dark color of the slide.
  defp graph(name, fill) do
    svg = """
    <svg viewBox="0 0 200 100"><g id="#{name}" data-graph-kind="node">
    <text x="20" y="50" font-size="40" style="fill: #{fill}">#{name}</text></g></svg>
    """

    diagram = struct!(Builder.diagram("graph.dot"), svg: svg, names: [name])

    Builder.slide(name,
      background: [color: "#111111"],
      sr_heading: false,
      elements: [diagram]
    )
  end

  test "--check=a11y measures the text of a graph, and not its list for a screen reader", %{
    tmp_dir: dir
  } do
    deck = Builder.deck([graph("light", "#ffffff"), graph("dark", "#222222")], name: "")

    assert {:ok, %{text: output}} =
             Expresso.Check.check_deck(deck, Path.join(dir, "deck.html"), :a11y)

    assert background_problems(output) == [{"Slide 2 “dark”, step 1", "the diagram “dark”"}]
  end

  test "--check=layout does not measure the background", %{tmp_dir: dir} do
    {status, output} = check(dir, @deck, :layout)

    assert {status, output} == {0, output}
    refute output =~ "background-contrast"
    refute output =~ "no alt text"
  end
end
