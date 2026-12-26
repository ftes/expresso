defmodule Expresso.E2E.MediaKeysTest do
  use Expresso.E2E, async: false

  alias PlaywrightEx.Page

  # The controls of the browser on a sound and on a video, with one slide
  # after each of them. A key that goes to the presenter changes the slide.
  defmodule Deck do
    use Expresso

    slide "sound" do
      audio "test/fixtures/chime.wav" do
        title "A chime"
        loop true
        controls true
      end
    end

    slide "after the sound" do
      text_box do
        text_area(text: "Two")
      end
    end

    slide "film" do
      video "examples/animations/clip.webm" do
        title "A clip"
        poster "examples/animations/clip.png"
        controls true
      end
    end

    slide "after the film" do
      text_box do
        text_area(text: "Four")
      end
    end
  end

  setup %{page: page, tmp_dir: tmp_dir} do
    url = render(Deck, tmp_dir)
    %{url: url, page: open_painted(page, url)}
  end

  # Open the deck. Before its first frame, Chromium loses a click on the
  # controls.
  defp open_painted(page, url), do: page |> open(url) |> painted()

  # Wait until the browser painted a frame. The first callback comes before the
  # next frame, and the second one comes after it.
  defp painted(page) do
    assert js(page, """
           new Promise((resolve) =>
             requestAnimationFrame(() => requestAnimationFrame(() => resolve(true))))
           """)

    page
  end

  @sound ~s|document.querySelector("#slide-1 audio")|
  @film ~s|document.querySelector("#slide-3 video")|

  # A point in the controls of a medium, in pixels from the left edge and from
  # the bottom edge. A negative number counts from the right edge. A page
  # cannot find the buttons of the controls, so the tests give their places in
  # Chromium.
  defp point(page, medium, dx, up) do
    box = js(page, "#{medium}.getBoundingClientRect().toJSON()")
    x = if dx < 0, do: box["right"] + dx, else: box["left"] + dx
    {x, box["bottom"] - up}
  end

  defp click_at(page, {x, y}), do: click(page, x, y)

  defp move(page, {x, y}) do
    {:ok, _result} = Page.mouse_move(page.guid, timeout: 10_000, x: x, y: y, steps: 5)
    page
  end

  defp black?(page), do: js(page, "document.body.dataset.blank") == "true"

  defp focused(page), do: js(page, "document.activeElement.tagName")

  test "after a click on the play button of a sound, each key goes to the presenter", %{
    page: page
  } do
    click_at(page, point(page, @sound, 26, 27))
    wait_for(page, "!#{@sound}.paused && #{@sound}.currentTime > 0")

    press_focused(page, "b")
    assert black?(page)
    press_focused(page, "b")
    refute black?(page)

    press_focused(page, "ArrowRight")
    assert position(page) == "2.1"
    wait_for(page, "#{@sound}.paused")
  end

  test "after a click on the play button of a video, each key goes to the presenter", %{
    page: page
  } do
    keys(page, ["j", "j"])
    wait_for(page, "!#{@film}.paused && #{@film}.currentTime > 0")

    click_at(page, point(page, @film, 24, 48))
    wait_for(page, "#{@film}.paused")

    press_focused(page, "b")
    assert black?(page)
    press_focused(page, "b")
    press_focused(page, "Space")
    assert position(page) == "4.1"
  end

  test "a drag on the time line sets the time, and the next key goes to the presenter", %{
    page: page
  } do
    play = point(page, @sound, 26, 27)
    click_at(page, play)
    wait_for(page, "!#{@sound}.paused && #{@sound}.currentTime > 0")
    click_at(page, play)
    wait_for(page, "#{@sound}.paused")

    move(page, point(page, @sound, 155, 27))
    {:ok, _result} = Page.mouse_down(page.guid, timeout: 10_000)
    wait_for(page, "#{@sound}.currentTime < 0.8")
    move(page, point(page, @sound, 195, 27))
    {:ok, _result} = Page.mouse_up(page.guid, timeout: 10_000)
    wait_for(page, "#{@sound}.currentTime > 0.9")

    press_focused(page, "j")
    assert position(page) == "2.1"
  end

  # The first item of the menu has the focus when the menu opens. The arrow
  # key goes to the item for the speed, and `Enter` opens the list of the
  # speeds. The menu moves its focus after a frame, and it loses a key that
  # comes before that.
  defp select_speed(page) do
    wait_for(page, "document.activeElement === #{@sound}")
    painted(page)

    for key <- ["ArrowDown", "Enter", "ArrowDown", "Enter"] do
      page |> press_focused(key) |> painted()
    end

    wait_for(page, "#{@sound}.playbackRate !== 1")
    assert position(page) == "1.1"
  end

  test "the menu of the controls stays open after a click, and it takes the keys", %{page: page} do
    click_at(page, point(page, @sound, -26, 27))
    select_speed(page)
  end

  test "the menu of the controls stays open after a tap, and it takes the keys", %{
    browser: browser,
    url: url
  } do
    page = browser |> new_page(has_touch: true) |> open_painted(url)
    {x, y} = point(page, @sound, -26, 27)
    tap(page, x, y)
    select_speed(page)
  end

  test "after Tab, the controls use the space bar and the arrow keys, and the presenter gets the other keys",
       %{page: page} do
    press_focused(page, "Tab")
    assert focused(page) == "AUDIO"

    press_focused(page, "Space")
    wait_for(page, "!#{@sound}.paused && #{@sound}.currentTime > 0")
    press_focused(page, "Space")
    wait_for(page, "#{@sound}.paused")
    press_focused(page, "ArrowDown")
    wait_for(page, "#{@sound}.volume < 1")
    press_focused(page, "ArrowRight")
    assert position(page) == "1.1"

    press_focused(page, "j")
    assert position(page) == "2.1"

    # The sound is not on the screen, so it does not have the focus, and the
    # space bar does not start it.
    assert focused(page) == "BODY"
    press_focused(page, "Space")
    assert position(page) == "3.1"
    assert js(page, "#{@sound}.paused")
  end

  test "a black screen takes the focus from the controls, and the space bar goes to the presenter",
       %{page: page} do
    press_focused(page, "Tab")
    press_focused(page, "b")
    assert black?(page)
    assert focused(page) == "BODY"

    press_focused(page, "Space")
    refute black?(page)
    assert position(page) == "1.1"
  end
end
