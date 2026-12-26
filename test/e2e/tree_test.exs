defmodule Expresso.E2E.TreeTest do
  use Expresso.E2E, async: false

  alias PlaywrightEx.Page

  # A tree with a long detail, so the text of one box ends with an ellipsis.
  defmodule Deck do
    use Expresso

    name "tree deck"

    slide "plant" do
      tree do
        title "The plant"

        node "Ana" do
          detail "Plant manager"

          node "Ben" do
            detail "Production"
            node "Cy", detail: "Press"
            node "Di", detail: "Paint"
          end

          node "Hal", detail: "Maintenance of each machine of the two lines and of the building"
        end
      end
    end
  end

  # A tree with a color for each branch, a role on one node, an image, an
  # icon, and a slide with a legend.
  defmodule ColorDeck do
    use Expresso

    name "tree colors"
    root "examples"

    slide "branches" do
      tree do
        title "The plant"
        color :branch

        node "Ana" do
          image "logo.png"
          node "Ben", icon: "factory", fields: [team: "42 people"]
          node "Hal", color: :danger
        end
      end
    end

    slide "sites" do
      tree do
        title "The sites"
        color {:field, "site"}

        node "HQ" do
          fields site: "Berlin"
          node "Sales", fields: [site: "Lyon"]
        end
      end
    end
  end

  # A disk with values in bytes, a bar in each box and a limit.
  defmodule DiskDeck do
    use Expresso

    name "tree values"

    slide "disk" do
      tree do
        title "The disk"
        value_format :bytes
        sort :value
        bar true
        limit 2

        node "/" do
          node "photos", value: 400_000_000_000
          node "code", value: 40_000_000_000
          node "music", value: 100_000_000_000
          node "tmp", value: 60_000_000_000
        end
      end
    end
  end

  # A tree from left to right, with the nodes of level 3 stacked.
  defmodule LayoutDeck do
    use Expresso

    name "tree layouts"

    slide "layouts" do
      tree do
        title "The plant"
        layout :left_right
        stack_from 3

        node "Ana" do
          node "Ben" do
            node "Cy"
            node "Di"
          end

          node "Eve"
        end
      end
    end
  end

  # A tree that shows one level at each step and dims the earlier levels, and
  # a tree that shows one branch at each step and moves its boxes.
  defmodule StepsDeck do
    use Expresso

    name "tree steps"

    slide "levels" do
      tree do
        title "The plant"
        reveal :levels
        dim true

        node "Ana" do
          node "Ben" do
            node "Cy"
          end

          node "Eve"
        end
      end
    end

    slide "reflow" do
      tree do
        title "The plant"
        reveal :branches
        reflow true
        effect :grow

        node "Ana" do
          node "Ben" do
            node "Cy"
            node "Di"
          end

          node "Eve" do
            node "Gus"
          end
        end
      end
    end
  end

  # A tree with a node, a branch and a list in focus, one at each step.
  defmodule HighlightDeck do
    use Expresso

    name "tree highlight"

    slide "focus" do
      tree do
        title "The plant"
        highlight ["Ben", branch("Eve")]

        node "Ana" do
          node "Ben" do
            node "Cy"
          end

          node "Eve" do
            node "Gus"
          end
        end
      end
    end
  end

  # A reorg in two frames: Di moves from Ben to Eve, Eve gets a new detail,
  # and Hal comes in.
  defmodule FramesDeck do
    use Expresso

    name "tree frames"

    slide "reorg" do
      tree do
        title "The plant"

        frame "Before" do
          node "Ana" do
            node "Ben" do
              node "Cy"
              node "Di"
            end

            node "Eve", detail: "Quality"
          end
        end

        frame "After" do
          node "Ana" do
            node "Ben" do
              node "Cy"
            end

            node "Eve" do
              detail "Quality and paint"
              node "Di"
              node "Hal"
            end
          end
        end
      end
    end
  end

  # A tree with black lines and borders, with yellow boxes and with red bars.
  # White and yellow have no ink in the red channel. Forced colors with the
  # light color scheme give black borders and white boxes.
  defmodule BorderDeck do
    use Expresso

    name "tree borders"
    css ":root { --tree-border: #000; --tree-line: #000; --tree-box: #ff8; --accent: #f00; }"

    slide "team" do
      tree do
        title "The team"

        node "Ada" do
          node "Ben" do
            on 1, state: :highlight
          end

          node "Cleo" do
            node "Dan" do
              on 1, state: :highlight
            end
          end
        end
      end
    end

    slide "end" do
      heading "The end"
    end
  end

  # The rectangle of each box, the drawing and the list on the screen.
  defp geometry(page) do
    js(page, """
    (() => {
      const rect = (element) => {
        const box = element.getBoundingClientRect();
        return [box.left, box.top, box.width, box.height];
      };
      const figure = document.querySelector(".screen figure.tree");
      return {
        svg: rect(figure.querySelector("svg")),
        boxes: Array.from(figure.querySelectorAll(":scope > svg > g.tree-node"), rect),
        list: rect(figure.querySelector(".tree-list")),
        viewport: [innerWidth, innerHeight]
      };
    })()
    """)
  end

  test "each box shows in its place, in the proportions of the layout, inside the svg",
       %{page: page, tmp_dir: tmp_dir} do
    page = open(page, render(Deck, tmp_dir))
    %{"svg" => [left, top, width, height], "boxes" => boxes} = geometry(page)

    assert length(boxes) == 5
    assert width > 0 and height > 0

    for [x, y, w, h] <- boxes do
      assert x >= left - 1 and x + w <= left + width + 1
      assert y >= top - 1 and y + h <= top + height + 1
      # The default box is 220 by 96, and the SVG keeps the proportions.
      assert_in_delta w / h, 220 / 96, 0.05
    end

    [root, ben, cy, di, _hal] = boxes
    # The root is above Ben, and Cy and Di are side by side under Ben.
    assert Enum.at(root, 1) < Enum.at(ben, 1)
    assert Enum.at(cy, 1) == Enum.at(di, 1)
    assert Enum.at(cy, 0) < Enum.at(di, 0)
  end

  test "the tree fits the slide, and the list for a screen reader takes no space",
       %{page: page, tmp_dir: tmp_dir} do
    page = open(page, render(Deck, tmp_dir))

    %{"svg" => [_left, _top, width, height], "list" => list, "viewport" => [vw, vh]} =
      geometry(page)

    assert width <= vw * 0.8 + 1
    assert height <= vh * 0.72 + 1
    assert list |> Enum.drop(2) |> Enum.map(&round/1) == [1, 1]
  end

  test "a long detail ends with an ellipsis inside its box", %{page: page, tmp_dir: tmp_dir} do
    page = open(page, render(Deck, tmp_dir))

    [scroll, client, overflow] =
      js(page, """
      (() => {
        const details = document.querySelectorAll(".screen .tree-detail");
        const detail = details[details.length - 1];
        const style = getComputedStyle(detail);
        return [detail.scrollWidth, detail.clientWidth, style.textOverflow];
      })()
      """)

    assert scroll > client
    assert overflow == "ellipsis"
  end

  # The color of a custom property of the root, as the browser gives it.
  defp property(page, name) do
    js(page, """
    (() => {
      const probe = document.createElement("span");
      probe.style.color = "var(#{name})";
      document.body.append(probe);
      const color = getComputedStyle(probe).color;
      probe.remove();
      return color;
    })()
    """)
  end

  # The place and the size of each box of a view that shows.
  defp boxes(page, view) do
    js(page, """
    Array.from(document.querySelectorAll("#{view} .tree-node"), (element) => {
      const box = element.getBoundingClientRect();
      return [box.x, box.y, box.width, box.height];
    }).filter(([_x, _y, width]) => width > 0)
    """)
  end

  # The value of a script that reads the pixels of a picture of the window. The
  # function `channel` returns the value of a color channel from 0 to 1 at a
  # pixel of the picture.
  defp pixels(page, script) do
    {:ok, png} = Page.screenshot(page.guid, timeout: 10_000)

    js(page, """
    (async () => {
      const image = new Image();
      image.src = "data:image/png;base64," + #{JSON.encode!(png)};
      await image.decode();
      const board = document.createElement("canvas");
      board.width = image.width;
      board.height = image.height;
      const context = board.getContext("2d");
      context.drawImage(image, 0, 0);
      const { data } = context.getImageData(0, 0, image.width, image.height);
      const channel = (x, y, n) =>
        data[4 * (Math.floor(y) * image.width + Math.floor(x)) + n] / 255;
      #{script}
    })()
    """)
  end

  # What the browser draws for each box of a view, from the pixels of a picture
  # and in the units of the drawing. The computed style does not show it. The
  # sum of the ink of a row of pixels across a border is its width.
  #
  # `borders`: the width of the left, right, top and bottom border. A row has 4
  # units outside the box and 5 units inside it, so it does not touch the bar.
  # `line`: the least ink on the line under the box, from the border to the
  # first corner of the line, or `nil` for a box with no box under it.
  # `bar`: the length of the red bar inside the box and outside it.
  # `blue`: the blue channel of the background of the box, from 0 to 1.
  defp drawn(page, view) do
    boxes = boxes(page, view)

    pixels(page, """
    const black = (x, y) => 1 - channel(x, y, 0);
    const red = (x, y) => channel(x, y, 0) - channel(x, y, 1);
    return #{JSON.encode!(boxes)}.map((box) => {
      const [x, y, width, height] = box.map((length) => length * devicePixelRatio);
      const unit = width / 220;
      const sum = (from, to, ink) => {
        let total = 0;
        for (let at = Math.floor(from); at < to; at += 1) total += ink(at);
        return total / unit;
      };
      const across = (ink) => sum(-4 * unit, 5 * unit, ink);
      // The line can be between two pixels.
      const line = (at) =>
        black(x + width / 2 - 1, at) + black(x + width / 2, at) + black(x + width / 2 + 1, at);
      const under = [];
      for (let at = Math.ceil(y + height - unit); at < y + height + 20 * unit; at += 1) {
        under.push(line(at));
      }
      const bar = (at) =>
        Math.max(...[8, 10, 12, 14, 16].map((place) => red(x + place * unit, at)));
      return {
        borders: [
          across((at) => black(x + at, y + height / 4)),
          across((at) => black(x + width - 1 - at, y + height / 4)),
          across((at) => black(x + width / 4, y + at)),
          across((at) => black(x + width / 4, y + height - 1 - at))
        ],
        line: under.at(-1) > 0 ? Math.min(...under) : null,
        bar: [
          sum(y, y + height, bar),
          sum(y - 12 * unit, y - 1, bar) + sum(y + height + 1, y + height + 12 * unit, bar)
        ],
        blue: channel(x + width / 4, y + height / 4, 2)
      };
    });
    """)
  end

  # The menu shows a copy of a slide with a `zoom` of approximately 0.1. The
  # browser draws no CSS `border` thinner than one pixel of the screen, so the
  # borders of the boxes had 10 units in the copy. It also moves each edge of
  # an HTML box to a whole pixel. Thus the drawing has the borders, the
  # backgrounds and the bars.
  for forced_colors <- ["none", "active"] do
    test "the menu draws a box as the slide does, with forced colors #{forced_colors}",
         %{browser: browser, tmp_dir: tmp_dir} do
      page =
        browser
        |> new_page(
          forced_colors: unquote(forced_colors),
          color_scheme: :light,
          device_scale_factor: 2.0
        )
        |> open(render(BorderDeck, tmp_dir))

      slide = drawn(page, "#slide-1")
      # The menu gives the row of the current slide a tint, so slide 2 is the
      # current slide.
      page |> press("j") |> wait_for_position("2.1") |> press("m")
      menu = drawn(page, ".menu-thumb")

      # A border has less than one pixel in the menu, so the ink is less
      # accurate there.
      for {boxes, delta} <- [{slide, 0.2}, {menu, 0.6}] do
        assert [ada, ben, cleo, dan] = boxes
        for box <- boxes, border <- box["borders"], do: assert_in_delta(border, 2, delta)

        blue = if unquote(forced_colors) == "none", do: 0x88 / 255, else: 1
        for box <- boxes, do: assert_in_delta(box["blue"], blue, 0.01)

        # The line touches the border of the box above it.
        assert ada["line"] > 0.5
        assert cleo["line"] > 0.5
        assert {ben["line"], dan["line"]} == {nil, nil}
      end

      # The bar of the state `highlight` is inside the border, and the box has
      # 96 units of height. In forced colors, the bar is not red.
      if unquote(forced_colors) == "none" do
        for [_ada, ben, _cleo, dan] <- [slide, menu],
            %{"bar" => [inside, outside]} <- [ben, dan] do
          assert_in_delta inside, 92, 3
          assert outside < 0.5
        end
      end
    end
  end

  test "a box of a branch has a border in the color of the palette, and a role comes first",
       %{page: page, tmp_dir: tmp_dir} do
    page = open(page, render(ColorDeck, tmp_dir))

    borders =
      js(page, """
      Array.from(
        document.querySelectorAll(".screen .tree-box"),
        (box) => [
          box.querySelector(".tree-label").textContent,
          getComputedStyle(box.closest(".tree-node").querySelector(".tree-edge")).stroke
        ]
      ).slice(0, 3)
      """)
      |> Enum.map(fn [label, color] -> [label, rgb(color)] end)

    assert borders == [
             ["Ana", rgb(property(page, "--muted"))],
             ["Ben", rgb(property(page, "--chart-1"))],
             ["Hal", rgb(property(page, "--danger"))]
           ]
  end

  test "the image is a circle, and the icon has the color of its box",
       %{page: page, tmp_dir: tmp_dir} do
    page = open(page, render(ColorDeck, tmp_dir))

    [[width, height, radius, loaded], icon] =
      js(page, """
      (() => {
        const image = document.querySelector(".screen .tree-image");
        const style = getComputedStyle(image);
        const box = image.getBoundingClientRect();
        const icon = document.querySelector(".screen .tree-icon");
        return [
          [box.width, box.height, style.borderRadius, image.naturalWidth > 0],
          getComputedStyle(icon).color
        ];
      })()
      """)

    assert width > 0 and abs(width - height) < 1
    assert radius == "50%"
    assert loaded
    assert rgb(icon) == rgb(property(page, "--chart-1"))
  end

  test "the legend shows each value with the color of its boxes",
       %{page: page, tmp_dir: tmp_dir} do
    page = open(page, render(ColorDeck, tmp_dir))
    press(page, "j")

    legend =
      js(page, """
      (() => {
        const figure = document.querySelectorAll(".screen figure.tree")[1];
        const svg = figure.querySelector("svg").getBoundingClientRect();
        return Array.from(figure.querySelectorAll(".tree-legend li"), (item) => {
          const box = item.getBoundingClientRect();
          return [
            item.textContent.trim(),
            getComputedStyle(item.querySelector(".tree-swatch")).backgroundColor,
            box.height > 0 && box.bottom <= svg.bottom + 1
          ];
        });
      })()
      """)

    assert legend == [
             ["Berlin", property(page, "--chart-1"), true],
             ["Lyon", property(page, "--chart-2"), true]
           ]
  end

  test "the bar of a box has the length of its part of the value of the root",
       %{page: page, tmp_dir: tmp_dir} do
    page = open(page, render(DiskDeck, tmp_dir))

    texts =
      js(page, """
      Array.from(document.querySelectorAll(".screen .tree-box"), (box) => [
        box.querySelector(".tree-label").textContent,
        box.querySelector(".tree-value").textContent
      ])
      """)

    assert texts == [
             ["/", "600 GB"],
             ["photos", "400 GB"],
             ["music", "100 GB"],
             ["2 more", "100 GB"]
           ]

    # The end of the pixels with the color of the bar, as a part of the width
    # inside the border. The bar has 6 units of height.
    ratios =
      pixels(page, """
      return #{JSON.encode!(boxes(page, ".screen"))}.map(([x, y, width, height]) => {
        const unit = width / 220;
        const color = (at) =>
          [0, 1, 2].map((n) => channel(at, y + height - 5 * unit, n)).join();
        let end = x + 10 * unit;
        while (color(end) === color(x + 10 * unit)) end += 1;
        return (end - x - 2 * unit) / (width - 4 * unit);
      });
      """)

    for {ratio, expected} <- Enum.zip(ratios, [1, 2 / 3, 1 / 6, 1 / 6]) do
      assert_in_delta ratio, expected, 0.01
    end
  end

  test "a left to right tree has its levels in columns, and a stacked level has an indent",
       %{page: page, tmp_dir: tmp_dir} do
    page = open(page, render(LayoutDeck, tmp_dir))

    boxes =
      js(page, """
      Object.fromEntries(Array.from(document.querySelectorAll(".screen .tree-box"), (box) => {
        const rect = box.getBoundingClientRect();
        return [box.querySelector(".tree-label").textContent, [rect.left, rect.top, rect.bottom]];
      }))
      """)

    [ana_left, ana_top, ana_bottom] = boxes["Ana"]
    [ben_left, ben_top, _ben_bottom] = boxes["Ben"]
    [eve_left, eve_top, _eve_bottom] = boxes["Eve"]
    [cy_left, cy_top, _cy_bottom] = boxes["Cy"]
    [di_left, di_top, _di_bottom] = boxes["Di"]

    # Ben and Eve are in one column at the right of Ana, one under the other.
    assert ben_left > ana_left and abs(ben_left - eve_left) < 1
    assert ben_top < eve_top
    assert ana_top < eve_top and ana_bottom > ben_top
    # Cy and Di are stacked under Ben with an indent, in one column.
    assert cy_left > ben_left and abs(cy_left - di_left) < 1
    assert ben_top < cy_top and cy_top < di_top
  end

  # The slide that the present view shows.
  @current ~s|[...document.querySelectorAll("section.slide")].find((section) => section.style.display === "flex")|

  # The opacity, the color of the label and the left edge of each box of the
  # current slide, by its label.
  defp boxes(page) do
    page
    |> boxes_js()
    |> Map.new(fn {label, [opacity, color, left]} -> {label, [opacity, rgb(color), left]} end)
  end

  defp boxes_js(page) do
    js(page, """
    Object.fromEntries(
      Array.from(#{@current}.querySelectorAll(".tree-node"), (node) => [
        node.querySelector(".tree-label").textContent,
        [
          Number(getComputedStyle(node).opacity),
          getComputedStyle(node.querySelector(".tree-box")).color,
          Math.round(node.getBoundingClientRect().left)
        ]
      ])
    )
    """)
  end

  test "reveal :levels shows one level at each step, and dim dims the earlier levels",
       %{page: page, tmp_dir: tmp_dir} do
    page = page |> open(render(StepsDeck, tmp_dir)) |> slow_motion(0)
    text = rgb(property(page, "--text"))
    dimmed = rgb(property(page, "--text-dim"))

    # The slide opens at step 0, and no box shows.
    wait_for_position(page, "1.0")
    assert page |> boxes() |> Map.values() |> Enum.map(&hd/1) |> Enum.uniq() == [0]

    press(page, "j")
    wait_for_position(page, "1.1")
    at_1 = boxes(page)
    assert {at_1["Ana"] |> Enum.take(2), at_1["Ben"] |> hd()} == {[1, text], 0}

    press(page, "j")
    wait_for_position(page, "1.2")
    at_2 = boxes(page)
    assert Enum.take(at_2["Ana"], 2) == [1, dimmed]
    assert Enum.take(at_2["Ben"], 2) == [1, text]
    assert hd(at_2["Cy"]) == 0
  end

  test "reflow moves a box when a later branch shows, and grow draws each line",
       %{page: page, tmp_dir: tmp_dir} do
    page = page |> open(render(StepsDeck, tmp_dir) <> "#2") |> slow_motion(0)
    wait_for_position(page, "2.0")
    press(page, "j")
    wait_for_position(page, "2.1")
    press(page, "j")
    wait_for_position(page, "2.2")
    [_opacity, _color, ben_alone] = boxes(page)["Ben"]

    press(page, "j")
    wait_for_position(page, "2.3")
    [_opacity, _color, ben_with_eve] = boxes(page)["Ben"]

    # Ben is at the center of the slide alone, and at the left with Eve.
    assert ben_with_eve < ben_alone

    offsets =
      js(page, """
      Array.from(#{@current}.querySelectorAll("path.tree-line"))
        .filter((line) => getComputedStyle(line).visibility === "visible")
        .map((line) => getComputedStyle(line).strokeDashoffset)
      """)

    # The lines to Ben, Cy, Di, Eve and Gus show, and each one is drawn.
    assert length(offsets) == 5
    assert Enum.all?(offsets, &(&1 in ["0", "0px", "0%"]))
  end

  test "highlight dims each box and each line outside the group of the step",
       %{page: page, tmp_dir: tmp_dir} do
    page = page |> open(render(HighlightDeck, tmp_dir)) |> slow_motion(0)
    text = rgb(property(page, "--text"))
    dimmed = rgb(property(page, "--text-dim"))

    colors = fn ->
      page |> boxes() |> Map.new(fn {label, [_opacity, color, _left]} -> {label, color} end)
    end

    assert colors.() == %{
             "Ana" => dimmed,
             "Ben" => text,
             "Cy" => dimmed,
             "Eve" => dimmed,
             "Gus" => dimmed
           }

    press(page, "j")
    wait_for_position(page, "1.2")

    assert colors.() == %{
             "Ana" => dimmed,
             "Ben" => dimmed,
             "Cy" => dimmed,
             "Eve" => text,
             "Gus" => text
           }

    # The lines to Eve and to Gus keep their color, and the others dim.
    lines =
      js(page, """
      Array.from(#{@current}.querySelectorAll("path.tree-line"), (line) => getComputedStyle(line).getPropertyValue("--dimmed").trim())
      """)

    assert lines == ["1", "0", "1", "0"]
  end

  # The opacity, the left edge and the visible detail of each box of the
  # drawing that moves, by its label, and the visible lines and label.
  defp frame_state(page) do
    js(page, """
    (() => {
      const shown = (element) => getComputedStyle(element).visibility === "visible";
      const figure = #{@current}.querySelector("figure.tree");
      const boxes = Array.from(figure.querySelectorAll(":scope > svg > g.tree-node"));
      return {
        boxes: Object.fromEntries(boxes.map((node) => {
          const card = Array.from(node.querySelectorAll(".tree-box")).find(shown);
          return [
            node.querySelector(".tree-label").textContent,
            [
              Number(getComputedStyle(node).opacity),
              Math.round(node.getBoundingClientRect().left),
              card?.querySelector(".tree-detail")?.textContent ?? null
            ]
          ];
        })),
        lines: Array.from(figure.querySelectorAll(":scope > svg path.tree-line")).filter(shown).length,
        label: Array.from(figure.querySelectorAll(".tree-frame-label")).filter(shown).map((p) => p.textContent)
      };
    })()
    """)
  end

  test "a tree with frames moves its boxes and changes their content at the step of a frame",
       %{page: page, tmp_dir: tmp_dir} do
    page = page |> open(render(FramesDeck, tmp_dir)) |> slow_motion(0)
    %{"boxes" => before, "lines" => 4, "label" => ["Before"]} = frame_state(page)
    assert hd(before["Hal"]) == 0
    assert {hd(before["Di"]), List.last(before["Eve"])} == {1, "Quality"}

    press(page, "j")
    wait_for_position(page, "1.2")
    %{"boxes" => after_, "lines" => 5, "label" => ["After"]} = frame_state(page)
    assert hd(after_["Hal"]) == 1
    assert List.last(after_["Eve"]) == "Quality and paint"
    # Ben keeps only Cy, so it moves to the left, above Cy.
    assert Enum.at(after_["Ben"], 1) < Enum.at(before["Ben"], 1)
  end

  test "the handout view shows a small tree for each frame in place of the tree that moves",
       %{page: page, tmp_dir: tmp_dir} do
    page = open(page, render(FramesDeck, tmp_dir))

    shown =
      js(page, """
      (() => {
        document.body.dataset.view = "handout";
        const figure = Array.from(document.querySelectorAll("figure.tree")).find(
          (figure) => figure.getBoundingClientRect().width > 0
        );
        return [
          getComputedStyle(figure.querySelector(":scope > svg")).display,
          Array.from(figure.querySelectorAll(".tree-copy"), (copy) => copy.getBoundingClientRect().width > 0),
          Array.from(figure.querySelectorAll(".tree-copy figcaption"), (caption) => caption.textContent.trim())
        ];
      })()
      """)

    assert shown == ["none", [true, true], ["Before", "After"]]
  end
end
