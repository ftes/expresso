defmodule Expresso.E2E.MirroredLayoutTest do
  use Expresso.E2E, async: false

  alias PlaywrightEx.Page

  # The first slide has two columns. The text of the right column is far from
  # the center of the slide, where an error of the layout is large. The other
  # slides have lengths that are a part of the window: a width in percent, the
  # default width of a chart, and a move in `vw` and `vh`.
  defmodule Deck do
    use Expresso

    name "mirrored layout deck"

    slide "columns" do
      heading "Columns"

      columns do
        column do
          text_area(text: "Left")
        end

        column do
          text_area(text: "Right")
        end
      end
    end

    slide "percent" do
      heading "A width in percent"
      image "test/fixtures/dot.png", alt: "a dot", width: "30%"
    end

    slide "chart" do
      chart :bar do
        title "Orders"
        categories ["2024", "2025"]
        series "Orders", [120, 180]
      end
    end

    slide "move" do
      text_area do
        text "Moves"
        on 1, set: [x: "10vw", y: "20vh"]
      end
    end
  end

  @screen ".screen"
  @current ~s(.handout-page[data-speaker="current"])

  # The tag `scale` gives the `scale` option of the deck.
  setup %{page: page, context: context, tmp_dir: tmp_dir} = test do
    {:ok, deck} = Expresso.to_deck(Deck)
    deck = %{deck | metadata: Map.put(deck.metadata, :scale, Map.get(test, :scale, :limit))}
    audience = open(page, render(deck, tmp_dir))
    speaker = popup(context, fn -> press(audience, "s") end)
    %{audience: audience, speaker: speaker}
  end

  defp resize(page, width, height) do
    response =
      PlaywrightEx.send(
        %{
          guid: page.guid,
          method: :set_viewport_size,
          params: %{viewportSize: %{width: width, height: height}}
        },
        timeout: 10_000
      )

    refute is_map_key(response, :error), "set_viewport_size failed: #{inspect(response)}"
    wait_for(page, "innerWidth === #{width} && innerHeight === #{height}")
    page
  end

  # The element that holds the text, the nearest one with a box of its own.
  @find """
  const find = (text) => {
    const walker = document.createTreeWalker(root, NodeFilter.SHOW_TEXT);
    while (walker.nextNode()) {
      if (walker.currentNode.textContent.trim() === text) {
        return walker.currentNode.parentElement;
      }
    }
    return null;
  };
  """

  # The box of the element with the text as parts of the box of the slide:
  # left, top, right, bottom.
  defp parts(page, selector, text) do
    js(page, """
    (() => {
      const root = document.querySelector(#{JSON.encode!(selector)});
      #{@find}
      const box = root.getBoundingClientRect();
      const rect = find(#{JSON.encode!(text)}).getBoundingClientRect();
      return [
        (rect.left - box.left) / box.width,
        (rect.top - box.top) / box.height,
        (rect.right - box.left) / box.width,
        (rect.bottom - box.top) / box.height
      ];
    })()
    """)
  end

  # The center of the element with the text, in pixels of the window.
  defp center(page, selector, text) do
    js(page, """
    (() => {
      const root = document.querySelector(#{JSON.encode!(selector)});
      #{@find}
      const rect = find(#{JSON.encode!(text)}).getBoundingClientRect();
      return [rect.left + rect.width / 2, rect.top + rect.height / 2];
    })()
    """)
  end

  defp sized(
         audience,
         speaker,
         {width, height} \\ {1920, 1080},
         {speaker_width, speaker_height} \\ {1440, 900}
       ) do
    resize(audience, width, height)
    resize(speaker, speaker_width, speaker_height)
    wait_for(speaker, "document.documentElement.dataset.mirrored === '#{width}x#{height}'")

    # The script scales the current page in the `resize` event, which comes after
    # the change of `innerWidth`.
    wait_for(speaker, """
    Math.abs(
      document.querySelector('#{@current}')?.getBoundingClientRect().width -
        0.6 * Math.min(innerWidth, (innerHeight * #{width}) / #{height})
    ) < 1
    """)
  end

  # Go to a slide in the two windows.
  defp go(audience, speaker, slide) do
    js(audience, "location.hash = '#{slide}.1'")
    wait_for_position(audience, "#{slide}.1")
    wait_for(speaker, "document.querySelector('#{@current}').dataset.slide === '#{slide}'")
  end

  # The box of an element as parts of the box of its slide: left, top, width.
  defp share(page, slide, element) do
    js(page, """
    (() => {
      const slide = document.querySelector(#{JSON.encode!(slide)});
      const box = slide.getBoundingClientRect();
      const rect = slide.querySelector(#{JSON.encode!(element)}).getBoundingClientRect();
      return [
        (rect.left - box.left) / box.width,
        (rect.top - box.top) / box.height,
        rect.width / box.width
      ];
    })()
    """)
  end

  # The box of each page that shows: left, top, width, height.
  defp pages(page) do
    js(page, """
    [...document.querySelectorAll(".handout-page")]
      .filter((page) => getComputedStyle(page).display !== "none")
      .map((page) => {
        const box = page.getBoundingClientRect();
        return [box.left, box.top, box.width, box.height];
      })
    """)
  end

  # The slide of each page that shows, with the width of its outline in pixels
  # of the window. A computed width does not include the zoom of the page.
  defp outlines(page) do
    js(page, """
    [...document.querySelectorAll(".handout-page")]
      .filter((page) => getComputedStyle(page).display !== "none")
      .map((page) => [
        Number(page.dataset.slide),
        parseFloat(getComputedStyle(page).outlineWidth) * page.currentCSSZoom
      ])
    """)
  end

  # The size of the present window, and the size of the speaker window.
  @windows [{{1920, 1080}, {1280, 720}}, {{1920, 1080}, {1440, 900}}, {{1280, 720}, {1000, 700}}]

  test "the same part of the slide holds the same content in two windows of different sizes",
       %{audience: audience, speaker: speaker} do
    sized(audience, speaker)

    for text <- ["Left", "Right", "Columns"] do
      [left, top, right, bottom] = parts(audience, @screen, text)

      wait_for(
        speaker,
        """
        (() => {
          const root = document.querySelector(#{JSON.encode!(@current)});
          #{@find}
          const box = root.getBoundingClientRect();
          const rect = find(#{JSON.encode!(text)}).getBoundingClientRect();
          return Math.abs((rect.left - box.left) / box.width - #{left}) < 0.004;
        })()
        """
      )

      [speaker_left, speaker_top, speaker_right, speaker_bottom] =
        parts(speaker, @current, text)

      assert_in_delta speaker_left, left, 0.004
      assert_in_delta speaker_top, top, 0.004
      assert_in_delta speaker_right, right, 0.004
      assert_in_delta speaker_bottom, bottom, 0.004
    end
  end

  test "the dot of the laser lands on the same element in the other window",
       %{audience: audience, speaker: speaker} do
    sized(audience, speaker)
    speaker |> press("l")
    wait_for(audience, ~s|document.body.dataset.laser === "true"|)

    [x, y] = center(speaker, @current, "Right")
    {:ok, _result} = Page.mouse_move(speaker.guid, timeout: 10_000, x: x, y: y)
    wait_for(audience, ~s|getComputedStyle(document.getElementById("laser")).display !== "none"|)

    [dot_x, dot_y] =
      js(audience, """
      (() => {
        const rect = document.getElementById("laser").getBoundingClientRect();
        return [rect.left + rect.width / 2, rect.top + rect.height / 2];
      })()
      """)

    [target_x, target_y] = center(audience, @screen, "Right")
    assert_in_delta dot_x, target_x, 2
    assert_in_delta dot_y, target_y, 2
  end

  for scale <- [:limit, :fit] do
    describe "a deck with scale #{inspect(scale)}" do
      @describetag scale: scale

      test "a width in percent is the same part of the slide in the two windows",
           %{audience: audience, speaker: speaker} do
        go(audience, speaker, 2)

        for {present, own} <- @windows do
          sized(audience, speaker, present, own)
          [left, top, width] = share(audience, "#slide-2", ".image img")
          assert_in_delta width, 0.3, 0.002

          [speaker_left, speaker_top, speaker_width] = share(speaker, @current, ".image img")
          assert_in_delta speaker_width, width, 0.004
          assert_in_delta speaker_left, left, 0.004
          assert_in_delta speaker_top, top, 0.004
        end
      end

      test "a move in vw and vh is the same part of the slide in the two windows",
           %{audience: audience, speaker: speaker} do
        go(audience, speaker, 4)

        for {present, own} <- @windows do
          sized(audience, speaker, present, own)
          [left, top, _width] = share(audience, "#slide-4", ".text-area")
          [speaker_left, speaker_top, _width] = share(speaker, @current, ".text-area")
          assert_in_delta speaker_left, left, 0.004
          assert_in_delta speaker_top, top, 0.004
        end
      end

      # A page of the overview and a copy in the menu have the size of the speaker
      # window. With `scale :fit`, they have the size of the present window.
      test "the overview and the menu of the speaker view keep the widths of a slide",
           %{audience: audience, speaker: speaker} do
        sized(audience, speaker, {1920, 1080}, {1280, 720})

        press(speaker, "o")
        wait_for(speaker, "document.body.dataset.overview === 'true'")
        page = &~s(.handout-page[data-thumbnail][data-slide="#{&1}"])
        [_left, _top, image] = share(speaker, page.(2), ".image img")
        [_left, _top, chart] = share(speaker, page.(3), ".chart svg")
        assert_in_delta image, 0.3, 0.004
        assert_in_delta chart, 0.8, 0.004

        speaker |> press("o") |> press("m")
        wait_for(speaker, "document.body.dataset.menu === 'true'")
        copy = &".menu-group:nth-child(#{&1}) .menu-thumb"
        [_left, _top, image] = share(speaker, copy.(2), ".image img")
        [_left, _top, chart] = share(speaker, copy.(3), ".chart svg")
        assert_in_delta image, 0.3, 0.01
        assert_in_delta chart, 0.8, 0.01
      end

      # Each slide has one step, so the page of the current step and the page of
      # the next step are pages of the overview.
      test "each page of the overview of the speaker view has the same size",
           %{audience: audience, speaker: speaker} do
        go(audience, speaker, 2)

        for {present, {own_width, own_height} = own} <- [{{1280, 720}, {1280, 720}} | @windows] do
          sized(audience, speaker, present, own)
          speaker_pages = pages(speaker)
          assert length(speaker_pages) == 2

          press(speaker, "o")
          wait_for(speaker, "document.body.dataset.overview === 'true'")
          boxes = pages(speaker)
          assert length(boxes) == 4

          sizes = for [_left, _top, width, height] <- boxes, do: {round(width), round(height)}
          assert [_size] = Enum.uniq(sizes)

          for [left, top, width, height] <- boxes do
            assert left >= 0 and top >= 0
            assert left + width <= own_width and top + height <= own_height
          end

          # The overview selects slide 2. Chromium cuts the width of an outline to
          # whole pixels, so 3.99 pixels become 3 pixels.
          for [slide, outline] <- outlines(speaker) do
            assert_in_delta outline, if(slide == 2, do: 4, else: 1), 1.1
          end

          press(speaker, "o")
          wait_for(speaker, "document.body.dataset.overview !== 'true'")
          assert pages(speaker) == speaker_pages
        end
      end

      # Paper has its own size, so the size of the present window does not change
      # a page that the user prints from the speaker view.
      test "a print from the speaker view has the lengths of a print from the present view",
           %{audience: audience, speaker: speaker} do
        sized(audience, speaker, {1920, 1080}, {1280, 720})
        emulate(speaker, "print")
        page = &~s(.handout-page[data-slide="#{&1}"])

        assert js(speaker, "getComputedStyle(document.documentElement).fontSize") == "32px"
        [_left, _top, image] = share(speaker, page.(2), ".image img")
        [_left, _top, chart] = share(speaker, page.(3), ".chart svg")
        assert_in_delta image, 0.3, 0.002
        assert_in_delta chart, 0.8, 0.002
      end
    end
  end
end
