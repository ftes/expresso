defmodule Expresso.Presenter.InterpreterTest do
  # This module holds the tests of `assets/test/state.test.ts`, for the model in
  # Elixir. Some tests stay in TypeScript only, because the model does not hold
  # the code that they test:
  #
  #   * `message`, `isMessage`, `stamp` and `accepts` - the messages between the
  #     windows.
  #   * `side` and `swipe` - the sources of the click events and the swipe events.
  use ExUnit.Case, async: true

  import Expresso.Test.Presenter, only: [program: 1, program: 2, run: 3]

  alias Expresso.Presenter.{Interpreter, Program}
  alias Expresso.Test.Presenter, as: Model

  # Three slides. Slide 2 has three steps, and slide 3 has two steps.
  @three program([1, 3, 2])

  defp at(slide, step, view \\ :present), do: Model.at(@three, slide, step, view)
  defp key(state, key, program \\ @three), do: run(program, state, {:key, key})
  defp keys(state, keys), do: Model.keys(@three, state, keys)

  defp effects(state, key, program \\ @three) do
    {after_key, effects} = Interpreter.run(program, state, {:key, key})
    {after_key, effects, Interpreter.prevented?(state, after_key, effects)}
  end

  describe "the steps" do
    test "the first state is slide 1, step 1, in the present view" do
      assert Interpreter.initial(@three) == at(1, 1)
    end

    test "entry returns the slide and the step, and nil for a deck with no slide" do
      assert Interpreter.entry(@three, at(2, 3)) == {2, 3}
      assert Interpreter.entry(program([]), Interpreter.initial(program([]))) == nil
    end

    test "j moves to the next step, and to the first step of the next slide after the last" do
      assert key(at(2, 1), "j") == at(2, 2)
      assert key(at(2, 3), "j") == at(3, 1)
      assert key(at(1, 1), "j") == at(2, 1)
    end

    test "j on the last step of the last slide does not change the state, and the key goes to the browser" do
      assert effects(at(3, 2), "j") == {at(3, 2), [], false}
    end

    test "k moves to the previous step, and to the last step of the previous slide at the first" do
      assert key(at(2, 3), "k") == at(2, 2)
      assert key(at(3, 1), "k") == at(2, 3)
      assert key(at(2, 1), "k") == at(1, 1)
      assert key(at(1, 1), "k") == at(1, 1)
    end

    test "the arrow keys, the space bar and the page keys move as j and k do" do
      for key <- ["ArrowRight", "ArrowDown", "PageDown", " "] do
        assert key(at(2, 3), key) == at(3, 1), key
      end

      for key <- ["ArrowLeft", "ArrowUp", "PageUp"] do
        assert key(at(3, 1), key) == at(2, 3), key
      end
    end

    test "Home goes to the first slide, and End goes to step 1 of the last slide" do
      assert key(at(2, 2), "Home") == at(1, 1)
      assert key(at(2, 2), "End") == at(3, 1)
      assert effects(at(1, 1), "Home") == {at(1, 1), [], false}
    end

    test "a deck with no slide stays at the first state" do
      empty = program([])
      state = Interpreter.initial(empty)

      for key <- ["j", "k", "Home", "End"] do
        assert key(state, key, empty) == state, key
      end
    end

    test "an unknown key does not change the state" do
      assert effects(at(2, 2), "q") == {at(2, 2), [], false}
    end
  end

  describe "the letter keys" do
    test "an upper-case letter runs the commands of the lower-case letter" do
      assert key(at(2, 2), "B") == key(at(2, 2), "b")
      assert key(at(2, 2), "B") == %{at(2, 2) | blank: true}
      assert key(at(2, 2), "J") == at(2, 3)
    end

    test "a letter of another script runs the commands of the letter of the key code" do
      for key <- ["и", "И"] do
        assert run(@three, at(2, 2), {:key, key, "KeyB"}) == %{at(2, 2) | blank: true}, key
      end

      assert run(@three, at(2, 2), {:key, "о", "KeyJ"}) == at(2, 3)
    end

    test "the key code does not change a Latin letter or a key with no binding" do
      state = at(2, 2)
      assert run(@three, state, {:key, "c", "KeyJ"}) == run(@three, state, {:key, "c"})
      assert run(@three, state, {:key, "Ж", "Semicolon"}) == state
      assert run(@three, state, {:key, "Tab", "KeyB"}) == state
    end
  end

  describe "the views" do
    test "p changes to the handout view, and p again changes back" do
      handout = key(at(2, 2), "p")
      assert handout == at(2, 2, :handout)
      assert key(handout, "p") == at(2, 2)
    end

    test "j and k keep the handout view" do
      assert key(at(2, 1, :handout), "j") == at(2, 2, :handout)
      assert key(at(2, 2, :handout), "k") == at(2, 1, :handout)
    end

    test "the handout view does not know the other keys of the present view" do
      state = at(2, 2, :handout)

      for key <- ["ArrowRight", " ", "PageDown", "Home", "End", "b", "3", "Enter", "f", "o"] do
        assert effects(state, key) == {state, [], false}, key
      end
    end

    test "the speaker view knows the keys of the present view, but not p" do
      state = at(2, 2, :speaker)
      assert key(state, "j") == at(2, 3, :speaker)
      assert key(state, "b") == %{state | blank: true}
      assert key(state, "p") == state
    end

    test "g hides the progress bar in the present view, and g again shows it" do
      hidden = key(at(2, 2), "g")
      assert hidden == %{at(2, 2) | progress: false}
      assert key(hidden, "g") == at(2, 2)

      for view <- [:handout, :speaker] do
        assert key(at(2, 2, view), "g") == at(2, 2, view), inspect(view)
      end
    end

    test "a in the handout view shows every step, and a again shows the selection" do
      every = key(at(2, 2, :handout), "a")
      assert every == %{at(2, 2, :handout) | every: true}
      assert key(every, "a") == at(2, 2, :handout)
    end

    test "a in the present view and in the speaker view stops and starts the clock of the steps" do
      for view <- [:present, :speaker] do
        stopped = key(at(2, 2, view), "a")
        assert stopped == %{at(2, 2, view) | paused: true}, inspect(view)
        assert key(stopped, "a") == at(2, 2, view), inspect(view)

        # The clock stays stopped at a change of the step.
        moved = key(stopped, "j")
        assert moved.paused and moved.index == stopped.index + 1, inspect(view)
      end
    end
  end

  describe "the digits" do
    test "digits and Enter go to step 1 of that slide" do
      assert keys(at(1, 1), ["3", "Enter"]) == at(3, 1)
      assert keys(at(3, 2), ["0", "2", "Enter"]) == at(2, 1)
    end

    test "a digit adds to the digits, and does not move" do
      assert keys(at(1, 1), ["1", "2"]) == %{at(1, 1) | digits: "12"}
    end

    test "a number that is not a slide removes the digits, and the slide stays" do
      assert keys(at(2, 2), ["9", "Enter"]) == at(2, 2)
      assert keys(at(2, 2), ["0", "Enter"]) == at(2, 2)
    end

    test "Enter without digits does not change the state, and the key goes to the browser" do
      assert effects(at(2, 2), "Enter") == {at(2, 2), [], false}
    end

    test "a key that is not a digit removes the digits, and so does a key with no binding" do
      assert keys(at(1, 1), ["3", "j"]) == at(2, 1)
      assert keys(at(1, 1), ["3", "q"]) == at(1, 1)
      assert effects(%{at(1, 1) | digits: "3"}, "q") == {at(1, 1), [], true}
    end
  end

  describe "the black screen and the list of keys" do
    test "b shows a black screen, and the next key shows the slide again and does no more" do
      blank = key(at(2, 2), "b")
      assert blank == %{at(2, 2) | blank: true}

      for key <- ["b", "j", "p", "s", "f"] do
        assert effects(blank, key) == {at(2, 2), [], true}, key
      end
    end

    test "w shows a white screen in each window, and the next key shows the slide again" do
      for view <- [:present, :speaker] do
        white = key(at(2, 2, view), "w")
        assert white == %{at(2, 2, view) | blank: true, white: true}

        for key <- ["w", "b", "j", "s"] do
          assert effects(white, key) == {at(2, 2, view), [], true}, key
        end
      end
    end

    test "b gives a black screen after a white screen that a fragment removed" do
      white = key(at(1, 1), "w")
      shown = run(@three, white, {:hash, "#2"})

      assert shown == at(2, 1)
      assert key(shown, "b") == %{at(2, 1) | blank: true}
    end

    test "? opens the list of keys in each view, and removes the digits" do
      for view <- [:present, :handout, :speaker] do
        assert key(at(2, 2, view), "?") == %{at(2, 2, view) | help: true}, inspect(view)
      end

      assert keys(at(1, 1), ["3", "?"]) == %{at(1, 1) | help: true}
    end

    test "the next key closes the list of keys, and does nothing more" do
      open = %{at(2, 2) | help: true}

      for key <- ["j", "?", "q", "r"] do
        assert key(open, key) == at(2, 2), key
      end
    end

    # The field `help` is not synced, so a black screen of the other window
    # can come while the list of keys is open.
    test "over a black screen, the next event closes only the list of keys" do
      covered = run(@three, key(at(2, 2, :speaker), "?"), message(2, 2, true))
      assert covered == %{at(2, 2, :speaker) | help: true, blank: true}

      for event <- [{:key, "j"}, {:key, "b"}, {:click, :right}, {:swipe, :left}] do
        assert Interpreter.run(@three, covered, event) ==
                 {%{at(2, 2, :speaker) | blank: true}, []},
               inspect(event)
      end
    end
  end

  describe "the built-in functions" do
    test "s opens the speaker view from the present view only, and removes the digits" do
      typed = %{at(1, 1) | digits: "3"}
      assert effects(typed, "s") == {at(1, 1), [:open_speaker], true}
      assert effects(at(1, 1, :speaker), "s") == {at(1, 1, :speaker), [], false}
    end

    test "f is full screen in the present view and the speaker view only" do
      assert effects(at(1, 1), "f") == {at(1, 1), [:fullscreen], true}
      assert effects(at(1, 1, :speaker), "f") == {at(1, 1, :speaker), [:fullscreen], true}
      assert effects(at(1, 1, :handout), "f") == {at(1, 1, :handout), [], false}
    end

    test "r sets the timer in the speaker view only, and removes the digits" do
      typed = %{at(1, 1, :speaker) | digits: "3"}
      assert effects(typed, "r") == {at(1, 1, :speaker), [:reset_timer], true}
      assert effects(at(1, 1), "r") == {at(1, 1), [], false}
    end
  end

  describe "the clicks and the swipes" do
    test "a click or a swipe moves one step, as j and k do" do
      assert run(@three, at(1, 1), {:click, :right}) == at(2, 1)
      assert run(@three, at(2, 1), {:click, :left_third}) == at(1, 1)
      assert run(@three, at(1, 1, :speaker), {:swipe, :left}) == at(2, 1, :speaker)
      assert run(@three, at(2, 1), {:swipe, :right}) == at(1, 1)
      assert run(@three, at(3, 2), {:click, :right}) == at(3, 2)
    end

    test "a click removes the digits" do
      assert run(@three, %{at(1, 1) | digits: "3"}, {:click, :right}) == at(2, 1)
    end

    test "a click closes a black screen or the list of keys, and does nothing more" do
      assert run(@three, %{at(2, 2) | blank: true}, {:click, :right}) == at(2, 2)

      assert run(@three, %{at(2, 2, :handout) | help: true}, {:swipe, :right}) ==
               at(2, 2, :handout)
    end

    test "a click or a swipe has no other function in the handout view" do
      handout = at(2, 2, :handout)

      for event <- [{:click, :right}, {:click, :left_third}, {:swipe, :left}, {:swipe, :right}] do
        assert run(@three, handout, event) == handout, inspect(event)
      end
    end

    test "a click on a page outside the overview moves as a click with no page does" do
      page = Program.element(3)
      assert run(@three, at(1, 1, :speaker), {:click, :right, page}) == at(2, 1, :speaker)
    end
  end

  describe "the address" do
    test "hash returns the slide and the step, and #1.1 for a deck with no slide" do
      assert Interpreter.hash(@three, at(2, 3)) == "#2.3"
      assert Interpreter.hash(program([]), Interpreter.initial(program([]))) == "#1.1"
    end

    test "a fragment goes to a slide and a step, and a slide alone goes to step 1" do
      assert run(@three, at(1, 1), {:hash, "#2.3"}) == at(2, 3)
      assert run(@three, at(1, 1), {:hash, "#3"}) == at(3, 1)
      assert run(@three, at(1, 1, :handout), {:hash, "#2.2"}) == at(2, 2, :handout)
    end

    test "a fragment that the deck does not have does not change the state" do
      state = at(2, 2)

      for hash <- [
            "",
            "#",
            "#0",
            "#4",
            "#x",
            "#2.2.1",
            "#slide-2",
            "#2.2",
            "#3\n",
            "#1.1\n"
          ] do
        assert run(@three, state, {:hash, hash}) == state, hash
      end
    end

    test "a step that the slide does not have becomes the nearest step of the slide" do
      assert run(@three, at(1, 1), {:hash, "#2.9"}) == at(2, 3)
      assert run(@three, at(1, 1), {:hash, "#2.0"}) == at(2, 1)
      assert run(@three, at(2, 2), {:hash, "#1.2"}) == at(1, 1)
    end

    # Slide 3 has 12 steps, and slide 12 has 3 steps.
    test "a fragment goes to a slide and a step of two digits" do
      twelve = program([1, 1, 12, 1, 1, 1, 1, 1, 1, 1, 1, 3])
      start = Model.at(twelve, 1, 1)

      assert run(twelve, start, {:hash, "#12"}) == Model.at(twelve, 12, 1)
      assert run(twelve, start, {:hash, "#12.3"}) == Model.at(twelve, 12, 3)
      assert run(twelve, start, {:hash, "#3.10"}) == Model.at(twelve, 3, 10)
      assert run(twelve, start, {:hash, "##12"}) == start
    end

    test "a fragment removes a black screen and the digits" do
      assert run(@three, %{at(1, 1) | blank: true, digits: "3"}, {:hash, "#2"}) == at(2, 1)
    end
  end

  describe "the messages" do
    defp message(slide, step, blank \\ false, undim \\ false),
      do:
        {:message,
         %{slide: slide, step: step, fields: %{blank: blank, white: false, undim: undim}}}

    test "a message gives the white screen of the other window" do
      event = {:message, %{slide: 3, step: 2, fields: %{blank: true, white: true, undim: false}}}

      assert run(@three, at(1, 1, :speaker), event) ==
               %{at(3, 2, :speaker) | blank: true, white: true}
    end

    test "a message moves to its position, with its black screen" do
      assert run(@three, at(1, 1, :speaker), message(3, 2, true)) ==
               %{at(3, 2, :speaker) | blank: true}
    end

    test "a message for the same position or a position not in the deck does not change the state" do
      state = at(2, 2)

      for event <- [message(2, 2), message(4, 1), message(2, 4), message(0, 1)] do
        assert run(@three, state, event) == state, inspect(event)
      end
    end

    test "a message to another step keeps its own fields after the reset of that step" do
      assert run(@three, at(1, 1), message(2, 1, false, true)) == %{at(2, 1) | undim: true}
      assert run(@three, %{at(1, 1) | undim: true}, message(2, 1)) == at(2, 1)
    end

    test "a message changes only the fields of the option sync" do
      event = {:message, %{slide: 2, step: 1, fields: %{view: :handout, index: 0, help: true}}}
      assert run(@three, at(1, 1), event) == at(2, 1)
    end
  end

  describe "the overview" do
    # A deck of seven slides with one step each has three columns.
    @seven program([1, 1, 1, 1, 1, 1, 1])

    defp grid(selected, slide \\ 4),
      do: %{Model.at(@seven, slide, 1) | overview: true, selected: selected}

    test "o opens the overview at the current slide in the present view and the speaker view" do
      assert run(@seven, Model.at(@seven, 4, 1), {:key, "o"}) == grid(4)

      assert run(@seven, Model.at(@seven, 2, 1, :speaker), {:key, "o"}) ==
               %{grid(2, 2) | view: :speaker}

      assert run(@seven, Model.at(@seven, 1, 1, :handout), {:key, "o"}) ==
               Model.at(@seven, 1, 1, :handout)
    end

    test "the keys of the overview select a slide inside the deck" do
      assert run(@seven, grid(4), {:key, "ArrowRight"}) == grid(5)
      assert run(@seven, grid(4), {:key, "k"}) == grid(3)
      assert run(@seven, grid(4), {:key, "ArrowDown"}) == grid(7)
      assert run(@seven, grid(4), {:key, "ArrowUp"}) == grid(1)
      assert run(@seven, grid(4), {:key, "End"}) == grid(7)
      assert run(@seven, grid(4), {:key, "Home"}) == grid(1)

      for {selected, key} <- [{7, "j"}, {5, "ArrowDown"}, {2, "ArrowUp"}, {1, "ArrowLeft"}] do
        assert run(@seven, grid(selected), {:key, key}) == grid(selected), key
      end
    end

    test "Enter goes to step 1 of the selected slide, and o or Escape keeps the step" do
      deck = program([1, 1, 3, 1, 1, 1, 1])
      deep = %{Model.at(deck, 3, 2) | overview: true, selected: 2}
      on = fn slide, step -> %{Model.at(deck, slide, step) | selected: 2} end

      assert run(deck, deep, {:key, "Enter"}) == on.(2, 1)
      assert run(deck, deep, {:key, "o"}) == on.(3, 2)
      assert run(deck, deep, {:key, "Escape"}) == on.(3, 2)
    end

    test "a click on a page goes to step 1 of its slide, and closes the overview" do
      on = fn slide -> %{Model.at(@seven, slide, 1) | selected: 1} end

      for {slide, expected} <- [{6, on.(6)}, {4, on.(4)}, {9, on.(4)}] do
        assert run(@seven, grid(1), {:click, :right, Program.element(slide)}) == expected
      end
    end

    test "a click between the pages of the overview does nothing" do
      assert run(@seven, grid(4), {:click, :right}) == grid(4)
      assert run(@seven, grid(4), {:swipe, :left}) == grid(4)
    end

    test "the overview knows ?, and no key of the present view" do
      assert run(@seven, grid(4), {:key, "?"}) == %{grid(4) | help: true}

      for key <- ["b", "p", "s", "g", "f", "5"] do
        assert Interpreter.run(@seven, grid(4), {:key, key}) == {grid(4), []}, key
      end
    end

    test "in the overview, a click on a page under the list of keys closes only the list" do
      help = %{grid(4) | help: true}
      assert run(@seven, help, {:click, :right, Program.element(6)}) == grid(4)
    end

    test "a message of the other window keeps the overview" do
      assert run(@seven, grid(2), message(6, 1)) == grid(2, 6)
    end
  end

  describe "the transitions" do
    # Four slides: the kinds of slides 2 to 4 are slide, none and zoom.
    @four program([1, 2, 1, 1], [:fade, :slide, :none, :zoom])

    defp on(slide, step, view \\ :present), do: Model.at(@four, slide, step, view)
    defp transition(before, after_event), do: Interpreter.transition(@four, before, after_event)

    test "a move forward uses the kind of the slide that it goes to" do
      assert transition(on(1, 1), on(2, 1)) == %{kind: "slide", direction: :forward}
      assert transition(on(3, 1), on(4, 1)) == %{kind: "zoom", direction: :forward}
    end

    test "a move back uses the kind of the slide that it leaves" do
      assert transition(on(2, 2), on(1, 1)) == %{kind: "slide", direction: :back}
      # Home from slide 4 to slide 1 uses the kind of slide 4.
      assert transition(on(4, 1), on(1, 1)) == %{kind: "zoom", direction: :back}
    end

    test "the kind none has no transition in the two directions" do
      assert transition(on(2, 2), on(3, 1)) == nil
      assert transition(on(3, 1), on(2, 2)) == nil
    end

    test "a change of the step has no transition" do
      assert transition(on(2, 1), on(2, 2)) == nil
    end

    test "only the present view has a transition" do
      for view <- [:speaker, :handout] do
        assert transition(on(1, 1, view), on(2, 1, view)) == nil, inspect(view)
      end

      assert transition(on(1, 1, :handout), on(2, 1)) == nil
    end

    test "a black screen, the overview, the menu and the list of keys have no transition" do
      for field <- [:blank, :overview, :menu, :help] do
        assert transition(%{on(1, 1) | field => true}, on(2, 1)) == nil, inspect(field)
        assert transition(on(1, 1), %{on(2, 1) | field => true}) == nil, inspect(field)
      end
    end
  end

  # Slide 1 has one step, slide 2 has the steps 0 to 2, and slide 3 has one step.
  describe "a slide with a step 0" do
    @zero Model.program([1, {0, 2}, 1], [], loop: true)

    defp zat(slide, step), do: Model.at(@zero, slide, step)

    test "the steps of the deck have the step 0, and hash writes #2.0" do
      assert Tuple.to_list(@zero.steps) == [{1, 1}, {2, 0}, {2, 1}, {2, 2}, {3, 1}]
      assert Interpreter.hash(@zero, zat(2, 0)) == "#2.0"
    end

    test "j and k move through step 0 and across the slides" do
      assert run(@zero, zat(1, 1), {:key, "j"}) == zat(2, 0)
      assert run(@zero, zat(2, 0), {:key, "j"}) == zat(2, 1)
      assert run(@zero, zat(2, 2), {:key, "j"}) == zat(3, 1)
      assert run(@zero, zat(3, 1), {:key, "k"}) == zat(2, 2)
      assert run(@zero, zat(2, 0), {:key, "k"}) == zat(1, 1)
      assert run(@zero, zat(3, 1), {:key, "j"}) == zat(1, 1)
    end

    test "#N goes to the first step, and #N.0 and #N.1 go to their steps" do
      assert run(@zero, zat(1, 1), {:hash, "#2"}) == zat(2, 0)
      assert run(@zero, zat(1, 1), {:hash, "#2.0"}) == zat(2, 0)
      assert run(@zero, zat(1, 1), {:hash, "#2.1"}) == zat(2, 1)
      assert run(@zero, zat(1, 1), {:hash, "#2.9"}) == zat(2, 2)
    end

    test "#N.0 goes to step 1 of a slide with no step 0" do
      assert run(@zero, zat(2, 2), {:hash, "#3.0"}) == zat(3, 1)
      assert run(@zero, zat(2, 2), {:hash, "#1.0"}) == zat(1, 1)
    end

    test "the slide of a message with step 0 is shown when the slide has a step 0" do
      assert run(@zero, zat(1, 1), message(2, 0)) == zat(2, 0)
      assert run(@zero, zat(1, 1), message(3, 0)) == zat(1, 1)
    end

    test "a typed number, a click on a page and goto_slide go to the first step" do
      assert Model.keys(@zero, zat(1, 1), ["2", "Enter"]) == zat(2, 0)
      assert run(@zero, zat(1, 1), {:click, :right, Program.element(2)}) == zat(2, 0)
      assert run(@zero, zat(3, 1), {:key, "Home"}) == zat(1, 1)
    end

    test "a deck that starts with a step 0 starts there" do
      first = program([{0, 1}, 1])

      assert Interpreter.entry(first, Interpreter.initial(first)) == {1, 0}
      assert run(first, Model.at(first, 2, 1), {:key, "Home"}) == Model.at(first, 1, 0)
    end
  end
end
