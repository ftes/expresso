defmodule Expresso.E2E.StepZeroTest do
  use Expresso.E2E, async: false

  # Slide 1 has one step. Slide 2 has a list with `reveal true`, so it has the
  # steps from 0 to 3. Slide 3 has one step. The handout option gives each
  # step a page, and the page of step 0 is never one of them.
  defmodule Deck do
    use Expresso

    name "step zero deck"
    handout :all

    slide "intro" do
      heading "The intro"
    end

    slide "plan" do
      heading "The plan"
      note "The note of the slide."
      note "The note of the first step.", at: 1

      list do
        reveal true
        item "Freeze"
        item "Test"
        item "Release"
      end
    end

    slide "end" do
      heading "The end"
    end
  end

  # Slide 1 has the steps from 0 to 2, and its handout option selects step 2.
  defmodule SelectedDeck do
    use Expresso

    name "step zero selected"

    slide "plan" do
      handout :last
      heading "The plan"

      list do
        reveal true
        item "Freeze"
        item "Test"
      end
    end

    slide "end" do
      heading "The end"
    end
  end

  # The same slide with the option `reveal_with_slide` on the slide.
  defmodule SlideOptionDeck do
    use Expresso

    name "step zero slide option"

    slide "plan" do
      reveal_with_slide true
      heading "The plan"

      list do
        reveal true
        item "Freeze"
        item "Test"
      end
    end
  end

  # The same slide with the option `reveal_with_slide` on the deck.
  defmodule DeckOptionDeck do
    use Expresso

    name "step zero deck option"
    reveal_with_slide true

    slide "plan" do
      heading "The plan"

      list do
        reveal true
        item "Freeze"
        item "Test"
      end
    end
  end

  # A `pause()` in front of the list moves the first item to step 2.
  defmodule PauseDeck do
    use Expresso

    name "step zero pause"

    slide "before" do
      heading "Before"
    end

    slide "plan" do
      heading "The plan"
      pause()

      list do
        reveal true
        item "Freeze"
        item "Test"
      end
    end
  end

  # Under `auto_reveal`, a box and a list that takes two steps.
  defmodule AutoDeck do
    use Expresso

    name "step zero auto reveal"

    slide "auto" do
      auto_reveal true
      heading "Auto"

      text_box do
        text_area(text: "The box")
      end

      list do
        reveal true
        item "First"
        item "Second"
      end
    end
  end

  # A tree with two frames on the slide of a revealed list.
  defmodule TreeDeck do
    use Expresso

    name "step zero tree"

    slide "reorg" do
      heading "Reorg"

      list do
        reveal true
        item "Freeze"
        item "Test"
      end

      tree do
        title "The plant"

        frame "Before" do
          node "Ana" do
            node "Ben"
            node "Eve"
          end
        end

        frame "After" do
          node "Ana" do
            node "Ben" do
              node "Eve"
            end
          end
        end
      end
    end
  end

  # Slide 1 holds three links to slide 2, which has a step 0, and a table of
  # contents. Slide 3 has a step 0 and a section.
  defmodule LinkDeck do
    use Expresso

    name "step zero links"

    slide "contents" do
      toc()

      text_box do
        text_area(text: "No step", goto: [slide: 2])
      end

      text_box do
        text_area(text: "Step one", goto: [slide: 2, step: 1])
      end
    end

    slide "first" do
      section "First"

      list do
        reveal true
        item "One"
        item "Two"
      end
    end

    slide "second" do
      section "Second"

      list do
        reveal true
        item "One"
        item "Two"
      end
    end
  end

  # Each step has 4 seconds. Slide 2 has a step 0.
  defmodule TimedDeck do
    use Expresso

    name "step zero timed"
    advance 4_000

    slide "one" do
      heading "One"
    end

    slide "two" do
      heading "Two"

      list do
        reveal true
        item "One"
        item "Two"
      end
    end
  end

  # The clock of each page at the start of a test, in milliseconds.
  @start 1_767_258_000_000

  # The state of an element of the screen. The element shows when its
  # visibility is `visible` and its opacity is more than zero.
  defp shows(page, slide, selector) do
    js(page, """
    Array.from(
      document.querySelectorAll(#{JSON.encode!("section#slide-#{slide} #{selector}")}),
      (element) => {
        const style = getComputedStyle(element);
        return style.visibility === "visible" && Number(style.opacity) > 0;
      }
    )
    """)
  end

  defp announced(page), do: js(page, "document.getElementById('announce').textContent")

  defp speaker_position(page),
    do: js(page, "document.getElementById('speaker-position').textContent")

  defp speaker(context, audience), do: popup(context, fn -> press(audience, "s") end)

  defp open_deck(%{page: page, tmp_dir: tmp_dir}, deck, address \\ "") do
    open(page, render(deck, tmp_dir) <> address)
  end

  defp toc_center(page) do
    js(page, """
    (() => {
      const box = document.querySelectorAll(".screen #slide-1 .toc-entry")[0].getBoundingClientRect();
      return { x: box.x + box.width / 2, y: box.y + box.height / 2 };
    })()
    """)
  end

  # The center of the link with a text, in the viewport.
  defp center(page, text) do
    js(page, """
    (() => {
      const box = [...document.querySelectorAll(".screen #slide-1 a.goto, .screen #slide-1 .goto")]
        .filter((element) => element.textContent.trim() === #{JSON.encode!(text)})
        .map((element) => element.getBoundingClientRect())
        .find((box) => box.width > 0);
      return { x: box.x + box.width / 2, y: box.y + box.height / 2 };
    })()
    """)
  end

  test "a slide with a revealed list opens at step 0 with the heading and no item", context do
    page = context |> open_deck(Deck) |> press("j")

    assert position(page) == "2.0"
    assert shows(page, 2, "h1") == [true]
    assert shows(page, 2, "li") == [false, false, false]

    press(page, "j")
    assert position(page) == "2.1"
    assert shows(page, 2, "li") == [true, false, false]
  end

  test "reveal_with_slide on the slide opens at step 1 with the first item", context do
    page = open_deck(context, SlideOptionDeck)

    assert position(page) == "1.1"
    assert shows(page, 1, "li") == [true, false]
  end

  test "reveal_with_slide on the deck opens at step 1 with the first item", context do
    page = open_deck(context, DeckOptionDeck)

    assert position(page) == "1.1"
    assert shows(page, 1, "li") == [true, false]
  end

  test "a slide that starts with pause() opens at step 1 with no item and has no step 0",
       context do
    page = context |> open_deck(PauseDeck) |> press("j")

    assert position(page) == "2.1"
    assert shows(page, 2, "h1") == [true]
    assert shows(page, 2, "li") == [false, false]

    press(page, "k")
    assert position(page) == "1.1"
  end

  test "the address of a slide goes to its first step, and #N.1 goes to step 1", context do
    for {address, position} <- [
          {"#2", "2.0"},
          {"#2.0", "2.0"},
          {"#2.1", "2.1"},
          {"#1.0", "1.1"},
          {"#3.0", "3.1"}
        ] do
      page = open_deck(context, Deck, address)
      assert {address, position(page)} == {address, position}
    end
  end

  test "the address of a slide without step 0 and with #M.0 goes to step 1", context do
    page = open_deck(context, PauseDeck, "#2.0")

    assert position(page) == "2.1"
  end

  test "the key for the previous step goes from step 1 to step 0, and then to the slide before",
       context do
    page = open_deck(context, Deck, "#2.1")

    press(page, "k")
    assert position(page) == "2.0"
    assert js(page, "location.hash") == "#2.0"

    press(page, "k")
    assert position(page) == "1.1"
  end

  test "the key for the next step goes from the last step of a slide to step 0 of the next",
       context do
    page = open_deck(context, Deck)

    press(page, "j")
    assert position(page) == "2.0"

    page |> keys(["j", "j", "j"])
    assert position(page) == "2.3"

    page |> press("k") |> keys(["k", "k", "k"])
    assert position(page) == "1.1"

    page |> press("End")
    assert position(page) == "3.1"
    press(page, "Home")
    press(page, "j")
    assert position(page) == "2.0"
  end

  test "the live region tells the name of a slide at step 0, and then the step", context do
    page = open_deck(context, Deck)

    press(page, "j")
    assert announced(page) =~ ~r/^Slide 2 of 3, step 0 of 3: /

    press(page, "j")
    assert announced(page) == "Step 1 of 3"
  end

  test "the speaker view at step 0 shows the note of the slide and not a note of a step",
       context do
    audience = open_deck(context, Deck, "#2")
    speaker = speaker(context.context, audience)

    wait_for(speaker, "document.getElementById('speaker-position').textContent !== ''")
    assert speaker_position(speaker) =~ ~r/^Slide 2 of 3, step 0 of 3/

    notes = fn ->
      js(speaker, """
      [...document.querySelectorAll("#speaker-notes > .note")].map((note) => note.innerText.trim())
      """)
    end

    assert notes.() == ["The note of the slide."]

    press(speaker, "j")

    wait_for(
      speaker,
      "document.getElementById('speaker-position').textContent.includes('step 1')"
    )

    assert notes.() == ["The note of the slide.", "The note of the first step."]
  end

  test "the two windows stay at the same step into step 0 and out of it", context do
    audience = open_deck(context, Deck)
    speaker = speaker(context.context, audience)

    press(speaker, "j")
    wait_for_position(audience, "2.0")
    wait_for_position(speaker, "2.0")

    press(audience, "j")
    wait_for_position(audience, "2.1")
    wait_for_position(speaker, "2.1")

    speaker |> press("k") |> press("k")
    wait_for_position(audience, "1.1")
    wait_for_position(speaker, "1.1")
  end

  test "the menu has a row for step 0, and Enter on it goes to step 0", context do
    page = context |> open_deck(Deck, "#2.2") |> press("m")

    rows =
      js(page, """
      [...document.querySelectorAll(".menu-group:nth-child(2) .menu-step")].length
      """)

    assert rows == 4

    page |> keys(["k", "k", "Enter"])
    assert position(page) == "2.0"
  end

  test "Enter on the page of a slide in the overview goes to step 0 of the slide", context do
    page = context |> open_deck(Deck) |> keys(["o", "ArrowRight", "Enter"])

    assert position(page) == "2.0"
  end

  test "the handout view shows no page for step 0 with handout :all", context do
    page = context |> open_deck(Deck) |> press("p")

    assert shown_pages(page) == ["1.1", "2.1", "2.2", "2.3", "3.1"]
  end

  test "the key a and a print show each step, and still no page for step 0", context do
    page = context |> open_deck(SelectedDeck) |> keys(["p", "a"])

    assert shown_pages(page) == ["1.1", "1.2", "2.1"]
    assert pdf_pages(page) == 3
  end

  test "a link of a toc and a link of the goto option with no step go to step 0", context do
    page = open_deck(context, LinkDeck)

    %{"x" => x, "y" => y} = toc_center(page)
    click(page, x, y)
    assert position(page) == "2.0"

    press(page, "Home")
    %{"x" => x, "y" => y} = center(page, "No step")
    click(page, x, y)
    assert position(page) == "2.0"
  end

  test "a link of the goto option with step 1 goes to step 1", context do
    page = open_deck(context, LinkDeck)

    %{"x" => x, "y" => y} = center(page, "Step one")
    click(page, x, y)
    assert position(page) == "2.1"
  end

  test "auto_reveal shows the box at step 1, and the list with its first item at step 2",
       context do
    page = open_deck(context, AutoDeck)

    assert position(page) == "1.0"
    assert shows(page, 1, ".text-area") == [false]
    assert shows(page, 1, "li") == [false, false]

    press(page, "j")
    assert position(page) == "1.1"
    assert shows(page, 1, ".text-area") == [true]
    assert shows(page, 1, "li") == [false, false]

    press(page, "j")
    assert position(page) == "1.2"
    assert shows(page, 1, "li") == [true, false]

    press(page, "j")
    assert position(page) == "1.3"
    assert shows(page, 1, "li") == [true, true]

    press(page, "j")
    assert position(page) == "1.3"
  end

  test "the first frame of a tree shows at step 0 of a slide with a revealed list", context do
    page = open_deck(context, TreeDeck)

    assert position(page) == "1.0"

    lines =
      js(page, """
      [...document.querySelectorAll("section#slide-1 figure.tree > svg path.tree-line")]
        .filter((line) => getComputedStyle(line).visibility === "visible").length
      """)

    boxes =
      js(page, """
      [...document.querySelectorAll("section#slide-1 figure.tree > svg > g.tree-node")]
        .filter((node) => Number(getComputedStyle(node).opacity) === 1).length
      """)

    assert lines == 2
    assert boxes == 3
    assert shows(page, 1, ".list li") == [false, false]
  end

  test "a deck with the advance option goes to step 0 of the next slide by time", context do
    fix_clock(context.context, @start)
    audience = open_deck(context, TimedDeck)
    speaker = speaker(context.context, audience)

    fix_clock(context.context, @start + 4_000)
    wait_for_position(audience, "2.0")
    wait_for_position(speaker, "2.0")

    fix_clock(context.context, @start + 8_000)
    wait_for_position(audience, "2.1")
  end
end

defmodule Expresso.E2E.StepZeroExportTest do
  # The export starts its own headless browser, so the module does not use the
  # Playwright of `Expresso.E2E`. The tag puts it with the browser tests.
  use ExUnit.Case, async: false

  alias Expresso.Export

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

  # Slide 1 has the steps from 0 to 2, and slide 2 has one step.
  @deck """
  defmodule StepZeroExportDeck do
    use Expresso

    name "step zero export"

    slide "one" do
      heading "One"

      list do
        reveal true
        item "First"
        item "Second"
      end
    end

    slide "two" do
      heading "Two"
    end
  end

  StepZeroExportDeck
  """

  setup %{tmp_dir: dir} do
    input = Path.join(dir, "deck.exs")
    File.write!(input, @deck)
    %{input: input, pdf: Path.join(dir, "deck.pdf"), png: Path.join(dir, "slides")}
  end

  test "--pdf-steps all writes no page for step 0", context do
    options = %{Export.defaults() | pdf: context.pdf, pdf_steps: :all}

    assert Export.export(context.input, nil, options) ==
             {:ok, ["Wrote #{context.pdf}: 3 pages."]}
  end

  test "--png-steps all writes no file for step 0", context do
    options = %{Export.defaults() | png: context.png, png_steps: :all}

    assert Export.export(context.input, nil, options) ==
             {:ok, ["Wrote 3 PNG files to #{context.png}."]}

    assert context.png |> File.ls!() |> Enum.sort() ==
             ~w(slide-1-step-1.png slide-1-step-2.png slide-2-step-1.png)
  end
end
