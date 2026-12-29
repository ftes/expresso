defmodule Expresso.E2E.LoopMediaTest do
  use Expresso.E2E, async: true

  # A deck with one slide of two steps and the option `loop`. The slide plays
  # a chime one time. The step after the last step is the first step, and the
  # slide stays the same.
  defmodule Deck do
    use Expresso

    name "one slide loop"
    loop true

    slide "once" do
      steps 2

      audio "test/fixtures/chime.wav" do
        title "A chime one time"
      end
    end
  end

  @sound ~s|document.querySelector("#slide-1 audio")|

  setup %{page: page, tmp_dir: tmp_dir} do
    %{page: open(page, render(Deck, tmp_dir))}
  end

  test "a sound without loop plays again in each round of the deck", %{page: page} do
    # A browser plays no sound before the first key, so the first key starts it.
    page |> press("j")
    assert position(page) == "1.2"
    wait_for(page, "!#{@sound}.paused")
    wait_for(page, "#{@sound}.ended")

    js(page, """
    (() => {
      window.plays = 0;
      #{@sound}.addEventListener("play", () => { window.plays += 1; });
      return true;
    })()
    """)

    # The step after the last step is the first step of the next round.
    page |> press("j")
    assert position(page) == "1.1"
    wait_for(page, "window.plays === 1")
  end
end
