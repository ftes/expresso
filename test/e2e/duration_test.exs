defmodule Expresso.E2E.DurationTest do
  use Expresso.E2E, async: true

  # Three slides of one step each, and a talk of 20 minutes.
  defmodule TimedDeck do
    use Expresso

    name "timed deck"
    duration 20

    slide "one" do
      text_box do
        text_area(text: "One")
      end
    end

    slide "two" do
      text_box do
        text_area(text: "Two")
      end
    end

    slide "three" do
      text_box do
        text_area(text: "Three")
      end
    end
  end

  defmodule UntimedDeck do
    use Expresso

    name "untimed deck"

    slide "one" do
      text_box do
        text_area(text: "One")
      end
    end
  end

  # A talk of 10 minutes with a plan: one step of 5 minutes, and then nine
  # steps of 5 minutes together.
  defmodule PlannedDeck do
    use Expresso

    name "planned deck"
    duration 10

    slide "the demo" do
      time 300_000
    end

    slide "the results" do
      steps 9
      time 33_333
    end
  end

  # The same slides with no plan.
  defmodule UnplannedDeck do
    use Expresso

    name "unplanned deck"
    duration 10

    slide "the demo" do
    end

    slide "the results" do
      steps 9
    end
  end

  # The clock of each page at the start of a test, in milliseconds.
  @start 1_767_258_000_000

  # Open the two windows with a fixed clock, and start the timer. The timer
  # starts at the first change of the step, so `j` and then `k` start it at
  # step 1.
  defp start_talk(%{page: page, context: context, tmp_dir: tmp_dir}, deck, parameters \\ "") do
    fix_clock(context, @start)
    audience = open(page, render(deck, tmp_dir) <> parameters)
    speaker = popup(context, fn -> press(audience, "s") end)
    speaker |> press("j") |> wait_for_position("2.1")
    speaker |> press("k") |> wait_for_position("1.1")
    speaker
  end

  # The pace in the speaker view at a time of the talk in seconds. The timer
  # and the pace change together, so the test waits for the text of the timer.
  defp pace_at(speaker, context, seconds) do
    fix_clock(context, @start + seconds * 1_000)

    timer =
      "#{div(seconds, 60)}:#{seconds |> rem(60) |> to_string() |> String.pad_leading(2, "0")}"

    wait_for(speaker, "document.getElementById('speaker-timer').textContent === '#{timer}'")
    js(speaker, "document.getElementById('speaker-left').dataset.pace")
  end

  defp left(page), do: js(page, "document.getElementById('speaker-left').textContent")

  defp style(page, property) do
    js(page, "getComputedStyle(document.getElementById('speaker-left')).#{property}")
  end

  test "the speaker view shows the time of the deck option", %{
    page: page,
    context: context,
    tmp_dir: tmp_dir
  } do
    audience = open(page, render(TimedDeck, tmp_dir))
    speaker = popup(context, fn -> press(audience, "s") end)

    assert left(speaker) == "20:00 left"
    assert style(speaker, "display") == "block"
    # The renderer writes the element into each window, and the style sheet
    # hides it outside the speaker view.
    assert js(audience, "getComputedStyle(document.getElementById('speaker-left')).display") ==
             "none"
  end

  test "?duration= replaces the deck option, and the speaker view gets it from the present view",
       %{page: page, context: context, tmp_dir: tmp_dir} do
    audience = open(page, render(TimedDeck, tmp_dir) <> "?duration=0.05")
    speaker = popup(context, fn -> press(audience, "s") end)

    assert js(speaker, "location.search") =~ "duration=0.05"
    assert left(speaker) == "0:03 left"

    # The first change of the step starts the timer. After 3 seconds the time
    # is up, and the time left gets the color `danger` of the default theme,
    # `#a40000`.
    speaker |> press("j")
    speaker |> Page.locator("#speaker-left") |> Expect.to_have_attribute!("data-pace", "over")

    assert left(speaker) =~ ~r/^\+0:0\d over$/
    assert style(speaker, "color") == "rgb(164, 0, 0)"
  end

  test "a presenter who follows the plan of the time option is on pace", context do
    speaker = start_talk(context, PlannedDeck)

    assert pace_at(speaker, context.context, 120) == "on"
    assert pace_at(speaker, context.context, 299) == "on"

    speaker |> press("j") |> wait_for_position("2.1")
    assert pace_at(speaker, context.context, 300) == "on"

    for step <- 2..9, do: speaker |> press("j") |> wait_for_position("2.#{step}")
    assert pace_at(speaker, context.context, 570) == "on"
    assert pace_at(speaker, context.context, 600) == "on"
    assert pace_at(speaker, context.context, 601) == "over"
  end

  test "a presenter is behind after the planned end of the step and the slack", context do
    speaker = start_talk(context, PlannedDeck)

    # The first step ends at 5:00, and the slack is 1 minute.
    assert pace_at(speaker, context.context, 360) == "on"
    assert pace_at(speaker, context.context, 361) == "behind"
  end

  test "?duration= makes the plan and the slack shorter", context do
    speaker = start_talk(context, PlannedDeck, "?duration=5")

    # The first step ends at 2:30, and the slack is 30 seconds.
    assert left(speaker) == "5:00 left"
    assert pace_at(speaker, context.context, 180) == "on"
    assert pace_at(speaker, context.context, 181) == "behind"
  end

  test "a deck with no time option compares the time with the start of the step", context do
    speaker = start_talk(context, UnplannedDeck)

    assert pace_at(speaker, context.context, 60) == "on"
    assert pace_at(speaker, context.context, 61) == "behind"

    # Step 2 of the ten steps starts at 1:00.
    speaker |> press("j") |> wait_for_position("2.1")
    assert pace_at(speaker, context.context, 120) == "on"
    assert pace_at(speaker, context.context, 121) == "behind"
  end

  test "a deck with no duration shows no time left", %{
    page: page,
    context: context,
    tmp_dir: tmp_dir
  } do
    audience = open(page, render(UntimedDeck, tmp_dir))
    speaker = popup(context, fn -> press(audience, "s") end)

    assert left(speaker) == ""
    assert style(speaker, "display") == "none"
  end
end
