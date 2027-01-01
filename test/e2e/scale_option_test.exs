defmodule Expresso.E2E.ScaleOptionTest do
  use Expresso.E2E, async: true

  # With `scale :fit`, the text of a slide has no limit of 48 pixels, so a
  # slide looks the same in each window with the same proportion.
  # `docs/small-windows.md` gives the design.
  defmodule Deck do
    use Expresso

    name "fit deck"
    scale :fit
    slide_numbers true

    slide "words" do
      heading "Orders each year in each region"

      text_box do
        text_area(
          text:
            "Each text of this slide is long, so the browser breaks it into lines. " <>
              "The words of a line do not depend on the size of the window."
        )
      end

      list do
        item "The first point is a long point that needs more than one line of the slide"
        item "The second point"
      end
    end

    slide "parts" do
      heading "Parts"

      table do
        header true
        row ["Element", "Content"]
        row ["list", "items, with nested lists"]
      end

      text_box do
        on 2, state: :alert, set: [x: "-200px"]
        text_area(text: "It moves by 200 pixels.")
      end

      image "test/fixtures/light.png" do
        alt "A light image"
        width "300px"
      end
    end

    slide "a chart" do
      heading "A chart"

      chart :line do
        title "Orders"
        categories ["2022", "2023", "2024"]

        series "North", [10, 20, 30] do
          on 2, state: :alert, set: [x: "40px"]
        end
      end
    end

    slide "code" do
      heading "Code"

      code "elixir" do
        window :macos
        text "Enum.map(orders, & &1.price)"
      end

      footnote "A test."
    end
  end

  defmodule LimitDeck do
    use Expresso

    slide "one" do
      heading "One"
    end
  end

  defmodule HiddenDeck do
    use Expresso

    scale :fit

    slide "one" do
      heading "One"
    end

    slide "two" do
      hidden true
      heading "Two"
    end
  end

  # The line that each word of the slide is on, and the box of each element as
  # parts of the box of the slide. A word is on a new line when its box is
  # lower than the box of the word before it. A slide of the present view, a
  # page of the speaker view and a page of paper have the same elements. The
  # table of a chart is for a screen reader and does not show, so the function
  # does not read it.
  @layout """
  ((selector) => {
    const root = document.querySelector(selector);
    const box = root.getBoundingClientRect();
    const elements = [...root.querySelectorAll("*")].filter((element) =>
      element.matches("h1, p, li, td, th, img, tr, table, svg, pre, .text-box, .window, .slide-number") &&
      !element.matches(".chart :not(svg)"));
    const lines = [];
    const walker = document.createTreeWalker(root, NodeFilter.SHOW_TEXT);
    while (walker.nextNode()) {
      const node = walker.currentNode;
      if (node.parentElement.closest("svg, .notes, .chart") || node.data.trim() === "") continue;
      let line = [];
      let bottom = null;
      for (const match of node.data.matchAll(/\\S+/g)) {
        const range = document.createRange();
        range.setStart(node, match.index);
        range.setEnd(node, match.index + match[0].length);
        const rect = range.getBoundingClientRect();
        if (bottom !== null && rect.top > bottom) {
          lines.push(line.join(" "));
          line = [];
        }
        bottom = rect.top + rect.height / 2;
        line.push(match[0]);
      }
      lines.push(line.join(" "));
    }
    return {
      lines,
      boxes: elements.map((element) => {
        const rect = element.getBoundingClientRect();
        return [
          (rect.left - box.left) / box.width,
          (rect.top - box.top) / box.height,
          (rect.right - box.left) / box.width,
          (rect.bottom - box.top) / box.height
        ];
      })
    };
  })
  """

  defp layout(page, selector), do: js(page, "#{@layout}(#{JSON.encode!(selector)})")

  # Compare two layouts. The browser gives each line of a text a height of
  # whole pixels, so a place can be different by a few pixels. The default
  # limit is 3.6 pixels of a slide with a height of 720 pixels.
  defp assert_same_layout(left, right, name, limit \\ 0.005) do
    assert left["lines"] == right["lines"], "the line breaks of #{name}"
    assert length(left["boxes"]) == length(right["boxes"])

    for {one, two} <- Enum.zip(left["boxes"], right["boxes"]), {a, b} <- Enum.zip(one, two) do
      assert_in_delta a, b, limit, "#{name}: #{inspect(one)} and #{inspect(two)}"
    end
  end

  defp window(browser, width, height, address),
    do: browser |> new_page(viewport: %{width: width, height: height}) |> open(address)

  defp font_size(page),
    do: js(page, "parseFloat(getComputedStyle(document.documentElement).fontSize)")

  defp resize(page, width, height) do
    Page.set_viewport_size!(page, %{width: width, height: height})
    wait_for(page, "innerWidth === #{width} && innerHeight === #{height}")
  end

  test "the font size follows each window, and a deck with no option keeps the limit", %{
    browser: browser,
    tmp_dir: tmp_dir
  } do
    fit = render(Deck, tmp_dir, "fit")
    limit = render(LimitDeck, tmp_dir, "limit")

    for {width, height, size} <- [
          {390, 844, 14.625},
          {1280, 720, 48.0},
          {1920, 1080, 72.0},
          {2560, 1440, 96.0},
          {2048, 1536, 76.8},
          {2560, 600, 40.0}
        ] do
      assert_in_delta font_size(window(browser, width, height, fit)), size, 0.01

      assert_in_delta font_size(window(browser, width, height, limit)), min(size, 48.0), 0.01
    end
  end

  test "a slide has the same line breaks and the same places in windows of one proportion", %{
    browser: browser,
    tmp_dir: tmp_dir
  } do
    address = render(Deck, tmp_dir)

    for [{width, height} | larger] <- [
          [{1280, 720}, {1920, 1080}, {2560, 1440}],
          [{1280, 960}, {2048, 1536}]
        ],
        position <- ["1.1", "2.1", "2.2", "3.1", "4.1"] do
      selector = "#slide-" <> String.first(position)
      expected = browser |> window(width, height, address <> "#" <> position) |> layout(selector)

      # The two long texts of slide 1 have more than one line. The second line
      # of the first text fills 99.5% of its width, so a line that becomes a
      # little wider in relation to the slide breaks at a different word.
      if position == "1.1", do: assert(length(expected["lines"]) > 6)

      for {width, height} <- larger do
        page = window(browser, width, height, address <> "#" <> position)

        assert_same_layout(
          expected,
          layout(page, selector),
          "#{position} at #{width} by #{height}"
        )
      end
    end
  end

  # Without exact widths, headless Chromium on Linux gives each letter a width
  # of whole pixels, and the second line of slide 1 breaks at a different word
  # at 2048 by 1536. The test above finds it on Linux only, because Chromium on
  # macOS has exact widths in each case. This test reads the rule on each
  # system.
  test "a letter of a slide has its exact width, on the screen and on a page of --pdf", %{
    browser: browser,
    tmp_dir: tmp_dir
  } do
    rendering = fn page, selector ->
      js(page, "getComputedStyle(document.querySelector('#{selector}')).textRendering")
    end

    page = window(browser, 1280, 720, render(Deck, tmp_dir))
    press(page, "m")
    wait_for(page, "document.querySelector('.menu-thumb p, .menu-thumb h1') !== null")

    for selector <- ["#slide-1 h1", ".handout-page h1", ".menu-thumb h1"],
        do: assert(rendering.(page, selector) == "geometricprecision")

    assert rendering.(page, "#menu .menu-step") == "auto"
    # The handout on paper does not change.
    assert page |> emulate("print") |> rendering.(".handout-page h1") == "auto"

    limit = window(browser, 1280, 720, render(LimitDeck, tmp_dir, "limit"))
    assert rendering.(limit, "#slide-1 h1") == "auto"
  end

  # A line of 1 pixel is one part of 720 of the slide at 1280 by 720, and it is
  # hard to see at three times that size. In a small window, a line keeps its
  # pixels, as in a deck with no option.
  test "the lines and the outlines of a slide follow the scale", %{
    browser: browser,
    tmp_dir: tmp_dir
  } do
    address = render(Deck, tmp_dir)

    widths = fn width, height ->
      page = window(browser, width, height, address <> "#2.2")

      js(page, """
      [
        [".table td", "borderBottomWidth"],
        ["#slide-2 .text-box", "outlineWidth"],
        [".chart-line", "strokeWidth"],
        [".window", "borderTopWidth"]
      ].map(([selector, name]) =>
        parseFloat(getComputedStyle(document.querySelector(".screen " + selector))[name]))
      """)
    end

    assert widths.(640, 360) == [1, 4, 3, 1]
    assert widths.(1280, 720) == [1, 4, 3, 1]
    assert widths.(2560, 1440) == [2, 8, 6, 2]
  end

  # A length of a series is in the units of the SVG of its chart, and the
  # browser already makes a unit larger with the window.
  test "a length inside the SVG of a chart grows one time", %{
    browser: browser,
    tmp_dir: tmp_dir
  } do
    address = render(Deck, tmp_dir)

    # The move of the series as a part of the width of the window, then the
    # width and the offset of its outline in units of the SVG.
    measures = fn width, height ->
      page = window(browser, width, height, address <> "#3.1")
      left = "document.querySelector('.screen .chart-series').getBoundingClientRect().left"
      before = js(page, left)
      page |> press("j") |> wait_for_position("3.2")

      js(page, """
      (() => {
        const style = getComputedStyle(document.querySelector(".screen .chart-series"));
        return [(#{left} - #{before}) / innerWidth, style.outlineWidth, style.outlineOffset];
      })()
      """)
    end

    assert [move, "4px", "12px"] = measures.(1280, 720)
    assert move > 0.02
    assert [large, "4px", "12px"] = measures.(2560, 1440)
    assert_in_delta large, move, 0.001
  end

  test "the menu and the list of keys keep the size of their text", %{
    browser: browser,
    tmp_dir: tmp_dir
  } do
    page = window(browser, 2560, 1440, render(Deck, tmp_dir))
    press(page, "m")
    wait_for(page, "document.querySelector('#menu .menu-step') !== null")

    assert js(page, "getComputedStyle(document.querySelector('#menu .menu-step')).fontSize") ==
             "14.4px"

    assert js(page, "getComputedStyle(document.querySelector('#help')).fontSize") == "17.28px"
  end

  test "each page of the overview and each copy of the menu looks as its slide", %{
    browser: browser,
    tmp_dir: tmp_dir
  } do
    page = window(browser, 2560, 1440, render(Deck, tmp_dir) <> "#2.2")
    slide = layout(page, "#slide-2")

    press(page, "m")
    assert_thumbnail(page, "#menu .menu-group:nth-child(2) .menu-thumb", slide)
    page |> press("m") |> press("o")
    assert_thumbnail(page, ".handout-page[data-slide='2'][data-thumbnail]", slide)
  end

  # A page or a copy that is small in the window. A whole pixel is a larger
  # part of it than of a slide, so the limit is larger. A copy of the menu is
  # 144 pixels high or less, and a line of its text is a few pixels high.
  defp assert_thumbnail(page, selector, slide) do
    limit = if selector =~ "#menu", do: 0.04, else: 0.02
    assert_same_layout(slide, layout(page, selector), selector, limit)
  end

  describe "the speaker view in a small window, with a present view at 2560 by 1440" do
    setup %{page: page, context: context, tmp_dir: tmp_dir} = test do
      deck = Map.get(test, :deck, Deck)
      audience = open(page, render(deck, tmp_dir) <> Map.get(test, :position, "#2.2"))
      speaker = popup(context, fn -> press(audience, "s") end)
      resize(speaker, 1440, 900)
      resize(audience, 2560, 1440)
      wait_for(speaker, "document.documentElement.dataset.mirrored === '2560x1440'")
      %{audience: audience, speaker: speaker}
    end

    test "the page of the current step looks as the slide", context do
      assert font_size(context.speaker) == 96
      slide = layout(context.audience, "#slide-2")
      assert_thumbnail(context.speaker, ~s(.handout-page[data-speaker="current"]), slide)
    end

    test "the overview and the menu show each slide as the audience sees it", context do
      %{audience: audience, speaker: speaker} = context
      slide = layout(audience, "#slide-2")

      press(speaker, "m")
      assert_thumbnail(speaker, "#menu .menu-group:nth-child(2) .menu-thumb", slide)
      speaker |> press("m") |> press("o")
      page = ".handout-page[data-slide='2'][data-thumbnail]"
      assert_thumbnail(speaker, page, slide)

      # The four pages are in a grid of two columns that fits the window, as
      # in the present view.
      boxes =
        js(speaker, """
        [...document.querySelectorAll(".handout-page[data-thumbnail]")].map((page) => {
          const box = page.getBoundingClientRect();
          return [box.left, box.top, box.right, box.bottom, box.width / box.height];
        })
        """)

      assert length(boxes) == 4

      for [left, top, right, bottom, proportion] <- boxes do
        assert left >= 0 and top >= 0 and right <= 1440 and bottom <= 900
        assert right - left > 600
        assert_in_delta proportion, 2560 / 1440, 0.02
      end
    end

    # The label is a part of the presenter, so it has the size of `--ui` on the
    # screen, and not a part of the page. A computed length does not include
    # the zoom of the page.
    @tag deck: HiddenDeck, position: "#1.1"
    test "the label of a hidden slide has the same height in the two overviews", context do
      for page <- [context.audience, context.speaker] do
        press(page, "o")

        height =
          js(page, """
          (() => {
            const page = document.querySelector(".handout-page[data-thumbnail][data-hidden]");
            return parseFloat(getComputedStyle(page, "::after").height) * page.currentCSSZoom;
          })()
          """)

        # 1.4em, and 1em is a quarter of the 48 pixels of `--ui`.
        assert_in_delta height, 16.8, 0.2
      end
    end

    test "the dot of the laser has the same part of the slide in the two windows", context do
      %{audience: audience, speaker: speaker} = context
      press(speaker, "l")
      wait_for(audience, ~s|document.body.dataset.laser === "true"|)
      speaker |> Page.mouse() |> Mouse.move!(300, 200)

      parts =
        for {page, slide} <- [
              {audience, "#slide-2"},
              {speaker, ~s(.handout-page[data-speaker="current"])}
            ] do
          wait_for(
            page,
            ~s|getComputedStyle(document.getElementById("laser")).display !== "none"|
          )

          js(page, """
          document.getElementById("laser").getBoundingClientRect().width /
            document.querySelector(#{JSON.encode!(slide)}).getBoundingClientRect().width
          """)
        end

      assert [audience_part, speaker_part] = parts
      # 0.4rem of 26.67rem.
      assert_in_delta audience_part, 0.015, 0.0005
      assert_in_delta speaker_part, audience_part, 0.0005
    end
  end

  describe "paper" do
    # The page of `--pdf` in the media of a printer. The window has the size
    # of the page, so `vw` and `vh` have the values that they have on paper.
    test "a page of the slides has the layout of the present view", %{
      browser: browser,
      tmp_dir: tmp_dir
    } do
      options = %{Expresso.Export.defaults() | pdf_steps: :all}
      html = Deck |> Expresso.parse() |> Expresso.Deck.render()
      path = Path.join(tmp_dir, "print.html")
      File.write!(path, Expresso.Export.print_document(html, options))

      for {width, height} <- [{1280, 720}, {2560, 1440}, {640, 360}] do
        screen = window(browser, width, height, render(Deck, tmp_dir) <> "#2.2")

        paper =
          browser |> window(width, height, "file://#{path}?paused&noembeds") |> emulate("print")

        assert font_size(paper) == font_size(screen)

        assert js(
                 paper,
                 "getComputedStyle(document.querySelector('.handout-page h1')).textRendering"
               ) ==
                 "geometricprecision"

        assert_same_layout(
          layout(screen, "#slide-2"),
          layout(paper, ".handout-page[data-slide='2'][data-step='2']"),
          "the page at #{width} by #{height}"
        )
      end
    end

    test "the handout keeps its size", %{browser: browser, tmp_dir: tmp_dir} do
      page = browser |> window(2560, 1440, render(Deck, tmp_dir)) |> emulate("print")
      assert font_size(page) == 32
    end
  end
end
