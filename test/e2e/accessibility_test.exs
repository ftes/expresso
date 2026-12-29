defmodule Expresso.E2E.AccessibilityTest do
  use Expresso.E2E, async: false

  # A deck with a heading, an image, a list that builds, a table, code, a chart,
  # a callout and a stat, so axe-core reads many kinds of element.
  defmodule Deck do
    use Expresso

    name "a11y deck"

    slide "intro" do
      heading "Hello"
      text_area(text: "A deck for the accessibility test.")
    end

    slide "detail" do
      heading "The detail"

      list do
        reveal true
        item "One"
        item "Two"
      end

      table do
        caption "The values"
        header true
        row_header true
        row ["Name", "Value"]
        row ["a", "1"]
      end

      table do
        caption "The other values"
        caption_hidden true
        row ["b", "2"]
      end

      callout :tip do
        text_area(text: "A tip.")
      end

      chart :bar do
        title "Orders each year"
        categories ["2024", "2025"]
        series "Orders", [120, 180]
      end
    end

    slide "numbers" do
      labels [nil, "The total"]

      code "elixir" do
        text "x = 1 + 2"
      end

      stat 3 do
        label "the total"
        at 2
      end
    end
  end

  # A German deck with a described diagram and a video with captions.
  defmodule OptionsDeck do
    use Expresso

    name "Optionen"
    lang "de"

    slide "start" do
      heading "Der Ablauf"

      diagram "test/fixtures/flow.svg" do
        alt "Eine Anfrage geht vom Browser zum Server und zurück"
      end
    end

    slide "video" do
      heading "Die Vorführung"

      video "test/fixtures/clip.webm" do
        title "Ein Testbild"
        poster "test/fixtures/dot.png"
        captions "test/fixtures/captions.vtt"
      end
    end
  end

  # A tree with a plain box, and with boxes that have a color, the bar of a
  # value and the bar of the state `highlight`.
  defmodule TreeDeck do
    use Expresso

    name "tree a11y deck"

    slide "tree" do
      heading "The disk"

      tree do
        title "The disk"
        bar true

        node "Files" do
          node "Photos" do
            value 4
            color :danger
            on 1, state: :highlight
          end

          node "Music" do
            value 1
            color :success
          end
        end
      end
    end

    slide "end" do
      heading "The end"
    end
  end

  @axe Path.expand("../../node_modules/axe-core/axe.min.js", __DIR__)

  defp load_axe(page) do
    if js(page, "typeof window.axe") != "object" do
      js(page, "(() => { #{File.read!(@axe)}; window.axe = axe; return true })()")
    end
  end

  # The violations of axe-core in the page, as a list of rule ids and targets.
  defp violations(page) do
    load_axe(page)

    js(page, """
    axe.run(document).then((result) =>
      result.violations.map((v) => v.id + ": " + v.nodes.map((n) => n.target.join(" ")).join(", ")))
    """)
  end

  test "axe-core finds no violation in each view", %{page: page, tmp_dir: tmp_dir} do
    page = open(page, render(Deck, tmp_dir))
    assert {"present view", violations(page)} == {"present view", []}

    page |> press("j") |> press("j")

    assert {"present view at a later step", violations(page)} ==
             {"present view at a later step", []}

    press(page, "m")
    assert {"menu", violations(page)} == {"menu", []}
    press(page, "Escape")

    press(page, "?")
    assert {"list of keys", violations(page)} == {"list of keys", []}
    press(page, "Escape")

    press(page, "o")
    assert {"overview", violations(page)} == {"overview", []}
    press(page, "o")

    press(page, "p")
    assert {"handout view", violations(page)} == {"handout view", []}
  end

  # The label of each box in a view, the background color that axe-core finds
  # behind the label, and the color that the browser draws in the box.
  defp tree_backgrounds(page, view) do
    load_axe(page)

    js(page, """
    (() => {
      const context = document.createElement("canvas").getContext("2d", { willReadFrequently: true });
      const drawn = (color) => {
        context.fillStyle = color;
        context.fillRect(0, 0, 1, 1);
        return [...context.getImageData(0, 0, 1, 1).data].slice(0, 3);
      };
      axe.setup(document.body);
      const result = [...document.querySelectorAll("#{view} .tree-label")].map((label) => {
        const color = axe.commons.color.getBackgroundColor(label);
        const edge = label.closest(".tree-node").querySelector(".tree-edge");
        return [
          label.textContent,
          color && [color.red, color.green, color.blue],
          drawn(getComputedStyle(edge).fill)
        ];
      });
      axe.teardown();
      return result;
    })()
    """)
  end

  # The SVG of a tree draws the background of a box, and axe-core reads the
  # background color of HTML elements only. In the menu, a row covers its slide,
  # and axe-core finds no color there.
  test "axe-core finds the color of a box of a tree behind its text, on the slide and in the overview",
       %{page: page, tmp_dir: tmp_dir} do
    page = open(page, render(TreeDeck, tmp_dir))
    slide = tree_backgrounds(page, "#slide-1")
    page |> press("j") |> wait_for_position("2.1") |> press("o")
    overview = tree_backgrounds(page, "[data-thumbnail]")

    for boxes <- [slide, overview] do
      assert ["Files", "Photos", "Music"] = Enum.map(boxes, &hd/1)
      assert boxes |> Enum.map(&List.last/1) |> Enum.uniq() |> length() == 3

      for [_label, found, drawn] <- boxes do
        assert [_, _, _] = found
        for {a, b} <- Enum.zip(found, drawn), do: assert_in_delta(a, b, 1)
      end
    end
  end

  test "a slide with no heading has a hidden h1 with its name", %{page: page, tmp_dir: tmp_dir} do
    page = open(page, render(Deck, tmp_dir))
    hidden = "document.querySelector('#slide-3 h1.slide-hidden-heading')"

    assert js(page, "#{hidden}.textContent") == "numbers"
    assert js(page, "#{hidden}.getBoundingClientRect().width") <= 1
    assert js(page, "document.querySelectorAll('#slide-1 h1').length") == 1
  end

  test "the live region tells the slide and the step after each move", %{
    page: page,
    tmp_dir: tmp_dir
  } do
    page = open(page, render(Deck, tmp_dir))
    announced = fn -> js(page, "document.getElementById('announce').textContent") end

    assert announced.() == ""

    # The list builds, so the slide opens at step 0.
    press(page, "j")
    assert announced.() == "Slide 2 of 3, step 0 of 2: The detail"

    press(page, "j")
    assert announced.() == "Step 1 of 2"

    press(page, "j")
    assert announced.() == "Step 2 of 2"

    press(page, "End")
    assert announced.() == "Slide 3 of 3, step 1 of 2: numbers"
    # The deck has six steps with step 0 of slide 2, so the progress is 4 of 5.
    assert js(page, "document.getElementById('progress').getAttribute('aria-valuenow')") == "80"
  end

  test "the live region tells the opening of the overview and each selected slide", %{
    page: page,
    tmp_dir: tmp_dir
  } do
    page = open(page, render(Deck, tmp_dir))
    announced = fn -> js(page, "document.getElementById('announce').textContent") end

    # The overview shows the last step of each slide, and Enter goes to the
    # first step, so the name of a selected slide has no step.
    press(page, "o")
    assert announced.() == "Overview. Slide 1 of 3: Hello"

    press(page, "ArrowRight")
    assert announced.() == "Slide 2 of 3: The detail"

    press(page, "End")
    assert announced.() == "Slide 3 of 3: numbers"

    press(page, "Escape")
    assert announced.() == "Slide 1 of 3: Hello"
    assert position(page) == "1.1"

    page |> press("o") |> press("ArrowRight") |> press("Enter")
    assert announced.() == "Slide 2 of 3, step 0 of 2: The detail"
    assert position(page) == "2.0"
  end

  test "the open menu has the focus, and its cursor is the selected option", %{
    page: page,
    tmp_dir: tmp_dir
  } do
    page = open(page, render(Deck, tmp_dir))
    listbox = "document.querySelector('#menu [role=listbox]')"

    press(page, "m")
    assert js(page, "document.activeElement === #{listbox}")
    assert js(page, "#{listbox}.getAttribute('aria-activedescendant')") == "menu-step-0"

    assert js(page, "document.getElementById('menu-step-0').getAttribute('aria-current')") ==
             "step"

    press(page, "ArrowDown")
    assert js(page, "#{listbox}.getAttribute('aria-activedescendant')") == "menu-step-1"

    assert js(page, "document.getElementById('menu-step-1').getAttribute('aria-selected')") ==
             "true"

    assert js(page, "document.getElementById('menu-step-0').getAttribute('aria-selected')") ==
             "false"

    press(page, "Escape")
    refute js(page, "document.activeElement === #{listbox}")
  end

  test "the options of a deck give the language, the text of a diagram and the captions", %{
    page: page,
    tmp_dir: tmp_dir
  } do
    page = open(page, render(OptionsDeck, tmp_dir))

    assert js(page, "document.documentElement.lang") == "de"
    assert {"diagram", violations(page)} == {"diagram", []}

    press(page, "j")
    assert {"video", violations(page)} == {"video", []}

    wait_for(page, "document.querySelector('.screen video').textTracks[0].cues?.length === 1")

    assert js(page, "document.querySelector('.screen video').textTracks[0].mode") == "showing"
  end

  # A graph as Graphviz writes it, with the marks of `Diagram.draw/1`, so the
  # test needs no tool. The nodes `a` and `b` have a link, and `b` shows from
  # step 2.
  @graph """
  <svg xmlns:xlink="http://www.w3.org/1999/xlink" viewBox="0 0 200 60"><g class="graph">
  <g id="a" class="node" data-graph-kind="node"><title>node a</title>
  <g><a xlink:href="https://example.com/a" xlink:title="tip a"><ellipse cx="40" cy="30" rx="30" ry="20"></ellipse>
  <text x="30" y="34">One</text></a></g></g>
  <g id="b" class="node" data-graph-kind="node"><title>node b</title>
  <g><a xlink:href="https://example.com/b" xlink:title="tip b"><ellipse cx="150" cy="30" rx="30" ry="20"></ellipse>
  <text x="140" y="34">Two</text></a></g></g>
  <g id="a->b" class="edge" data-graph-kind="edge" data-graph-from="a" data-graph-to="b" data-graph-arrow="->">
  <title>edge title</title><path d="M70,30L120,30"></path></g></g></svg>
  """

  defp link_deck do
    diagram =
      struct!(
        Expresso.Builder.diagram("graph.dot",
          width: "60%",
          elements: [Expresso.Builder.part("b", at: [from: 2])]
        ),
        svg: @graph,
        names: ["a", "b", "a->b"]
      )

    slide = Expresso.Builder.slide("graph", heading: "Graph", elements: [diagram])
    Expresso.Builder.deck([slide], name: "links")
  end

  # The names that Chromium gives to a screen reader, by the role. A snapshot of
  # Playwright does not hold a link with `xlink:href`, so the test reads the
  # tree of Chromium.
  defp read_names(context, page) do
    params = %{page: %{guid: page.guid}}
    %{result: %{session: session}} = send!(context.guid, "newCDPSession", params)

    %{result: %{result: %{nodes: nodes}}} =
      send!(session.guid, "send", %{method: "Accessibility.getFullAXTree"})

    for %{ignored: false, role: %{value: role}, name: %{value: name}} <- nodes,
        role in ["StaticText", "link", "group", "graphics-document", "SvgRoot"],
        reduce: %{},
        do: (names -> Map.update(names, role, [name], &(&1 ++ [name])))
  end

  defp send!(guid, method, params) do
    %{result: _result} =
      PlaywrightEx.send(%{guid: guid, method: method, params: params}, timeout: 10_000)
  end

  # The element that has the focus: its tag, the address of a link, and if an
  # element around it is hidden from a screen reader.
  @focused """
  (() => {
    const element = document.activeElement;
    return [element.tagName, element.getAttribute("xlink:href"),
      element.closest("[aria-hidden=true]") !== null];
  })()
  """

  test "a screen reader reads each link of a graph and no other part of its SVG", %{
    context: context,
    page: page,
    tmp_dir: tmp_dir
  } do
    page = open(page, render(link_deck(), tmp_dir))
    assert {"step 1", violations(page)} == {"step 1", []}

    names = read_names(context, page)
    assert names["group"] == ["Slide 1 of 1: Graph"]
    assert names["link"] == ["One"]
    assert Enum.sort(names["StaticText"]) == ["Graph", "One", "One, to Two", "Two", "links"]
    refute Map.has_key?(names, "SvgRoot")

    press(page, "j")
    assert {"step 2", violations(page)} == {"step 2", []}

    assert read_names(context, page)["link"] == ["One", "Two"]
  end

  test "Tab goes to each link of a graph that shows, and Enter and a click open it", %{
    page: page,
    tmp_dir: tmp_dir
  } do
    page = open(page, render(link_deck(), tmp_dir))

    # The listener records each link that the browser would open, and it keeps
    # the page.
    js(page, """
    window.addEventListener("click", (event) => {
      const link = event.target.closest("a");
      window.opened = event.defaultPrevented ? null : link?.getAttribute("xlink:href");
      event.preventDefault();
    })
    """)

    press_focused(page, "Tab")
    assert js(page, @focused) == ["a", "https://example.com/a", false]
    assert js(page, "getComputedStyle(document.activeElement).outlineStyle") != "none"

    press_focused(page, "Tab")
    assert ["BODY", _address, _hidden] = js(page, @focused)

    press(page, "j")
    press_focused(page, "Tab")
    press_focused(page, "Tab")
    assert js(page, @focused) == ["a", "https://example.com/b", false]

    press_focused(page, "Enter")
    assert js(page, "window.opened") == "https://example.com/b"

    [x, y] =
      js(page, """
      (() => {
        const box = document.querySelector(".screen a ellipse").getBoundingClientRect();
        return [box.x + box.width / 2, box.y + box.height / 4];
      })()
      """)

    click(page, x, y)
    assert js(page, "window.opened") == "https://example.com/a"
    assert position(page) == "1.2"
  end
end
