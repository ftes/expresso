defmodule Expresso.Presenter.InterpreterPropertyTest do
  # This module holds the properties of the Elixir interpreter.
  # `assets/test/interpreter_property.test.ts` runs some of them on the TypeScript
  # interpreter. The properties of `accepts`, `stamp`, `side` and `swipe` stay in
  # TypeScript only, because the model does not hold that code.
  use ExUnit.Case, async: true
  use ExUnitProperties

  import Expresso.Test.Presenter, only: [program: 2, program: 3, run: 3, where: 2]

  alias Expresso.Presenter.{Interpreter, Program}

  # Each property runs 500 times, as in the TypeScript tests.
  @runs 500

  @kinds [:none, :fade, :slide, :zoom]
  @forward ["j", "ArrowRight", "ArrowDown", "PageDown", " "]
  @digits Enum.map(0..9, &Integer.to_string/1)
  @keys ~w(j k ArrowRight ArrowLeft ArrowUp ArrowDown PageDown PageUp Home End Enter b d m p s r f g a o ? Escape) ++
          [" "] ++ @digits

  # A deck of 1 to 12 slides, each with 1 to 6 steps and a kind of transition.
  defp decks do
    gen all slides <-
              list_of(tuple({integer(1..6), member_of(@kinds)}), min_length: 1, max_length: 12) do
      {counts, kinds} = Enum.unzip(slides)
      program(counts, kinds)
    end
  end

  # Each key of the definition, and some keys with no binding.
  defp key do
    frequency([{9, member_of(@keys)}, {1, member_of(["q", "Tab", "F5", "Shift"])}])
  end

  # A slide number or a step number, inside and outside the deck.
  defp near(maximum), do: integer(-1..(maximum + 2))

  defp slides(program), do: tuple_size(program.slides)

  defp fragment(program) do
    one_of([
      string(:printable, max_length: 6),
      map(near(slides(program)), &"##{&1}"),
      map(tuple({near(slides(program)), near(6)}), fn {slide, step} -> "##{slide}.#{step}" end)
    ])
  end

  # Each field of the option `sync` holds true or false.
  defp message(program) do
    gen all slide <- near(slides(program)),
            step <- near(6),
            fields <- fixed_map(Map.new(program.sync, &{&1, boolean()})) do
      {:message, %{slide: slide, step: step, fields: fields}}
    end
  end

  defp event(program) do
    frequency([
      {12, map(key(), &{:key, &1})},
      {1, map(member_of([:right, :left_third]), &{:click, &1})},
      {1, map(member_of([:left, :right]), &{:swipe, &1})},
      {1, map(near(slides(program)), fn slide -> {:click, :right, Program.element(slide)} end)},
      {1,
       map(integer(0..(tuple_size(program.steps) - 1)), fn index ->
         {:click, :right, Program.menu(index)}
       end)},
      {1, map(fragment(program), &{:hash, &1})},
      {1, message(program)}
    ])
  end

  # A state that the presenter can go to in a deck: the first state of the
  # present view or the speaker view, after 0 to 60 events.
  defp state_in(program) do
    gen all view <- member_of([:present, :speaker]),
            events <- list_of(event(program), max_length: 60) do
      Enum.reduce(events, Interpreter.initial(program, %{view: view}), &run(program, &2, &1))
    end
  end

  defp reachable do
    gen(all program <- decks(), state <- state_in(program), do: {program, state})
  end

  # A reachable state with no black or white screen, no list of keys and no
  # menu.
  defp shown do
    map(reachable(), fn {program, state} ->
      {program, %{state | blank: false, white: false, help: false, menu: false}}
    end)
  end

  # Each state from `state` to the last step, with the key j.
  defp forward_all(program, state) do
    Stream.unfold(state, fn
      nil ->
        nil

      state ->
        ahead = run(program, state, {:key, "j"})
        {state, if(ahead != state, do: ahead)}
    end)
  end

  property "a reachable state stays inside the deck" do
    check all {program, state} <- reachable(), max_runs: @runs do
      assert state.index in 0..(tuple_size(program.steps) - 1)
      assert state.cursor in 0..(tuple_size(program.steps) - 1)
      assert state.selected in 1..slides(program)
      assert state.digits =~ ~r/^\d*$/
    end
  end

  property "the key j goes through each step of the deck one time, in sequence" do
    check all program <- decks(), max_runs: @runs do
      indexes = program |> forward_all(Interpreter.initial(program)) |> Enum.map(& &1.index)
      assert indexes == Enum.to_list(0..(tuple_size(program.steps) - 1))
    end
  end

  property "a forward key and then k return to the same step, and a forward key changes nothing only at the last step" do
    check all {program, state} <- shown(),
              key <- member_of(@forward),
              max_runs: @runs do
      state = %{state | view: :present, overview: false, digits: ""}
      ahead = run(program, state, {:key, key})
      last = state.index == tuple_size(program.steps) - 1

      assert ahead == state == last
      unless last, do: assert(run(program, ahead, {:key, "k"}).index == state.index)
    end
  end

  property "the fragment of a state goes to the step of that state" do
    check all {program, state} <- reachable(), max_runs: @runs do
      read = run(program, Interpreter.initial(program), {:hash, Interpreter.hash(program, state)})
      assert read.index == state.index
    end
  end

  property "a fragment goes to the nearest step of its slide, and other fragments do not change the state" do
    check all program <- decks(),
              state <- state_in(program),
              hash <- fragment(program),
              max_runs: @runs do
      read = run(program, state, {:hash, hash})

      inside =
        case Regex.run(~r/^#(\d+)(?:\.(\d+))?\z/, hash) do
          [_all, slide] -> {String.to_integer(slide), 1}
          [_all, slide, step] -> {String.to_integer(slide), String.to_integer(step)}
          nil -> nil
        end

      case nearest(program, inside) do
        nil -> assert read == state
        position -> assert where(program, read) == position
      end
    end
  end

  # The nearest step of a slide of the deck, or nil for a slide that the deck
  # does not have.
  defp nearest(_program, nil), do: nil

  defp nearest(program, {slide, step}) do
    steps = program.steps |> Tuple.to_list() |> Enum.filter(&(elem(&1, 0) == slide))

    case steps do
      [] -> nil
      _ -> {slide, step |> max(1) |> min(length(steps))}
    end
  end

  property "a message of a state goes to the step and to the fields of sync of that state" do
    check all program <- decks(),
              sender <- state_in(program),
              receiver <- state_in(program),
              max_runs: @runs do
      {slide, step} = where(program, sender)

      fields = Map.take(sender, program.sync)
      read = run(program, receiver, {:message, %{slide: slide, step: step, fields: fields}})
      assert Map.take(read, [:index | program.sync]) == Map.take(sender, [:index | program.sync])
    end
  end

  property "a message with a slide and a step that the deck does not have does not change the state" do
    check all program <- decks(),
              state <- state_in(program),
              {:message, data} = message <- message(program),
              max_runs: @runs do
      if {data.slide, data.step} not in Tuple.to_list(program.steps) do
        assert run(program, state, message) == state
      end
    end
  end

  property "in the two directions, the kind of a transition comes from the slide with the higher number" do
    check all program <- decks(),
              a <- state_in(program),
              b <- state_in(program),
              max_runs: @runs do
      there = Interpreter.transition(program, a, b)
      back = Interpreter.transition(program, b, a)

      if there && back do
        {from, _step} = where(program, a)
        {to, _step} = where(program, b)
        higher = elem(program.slides, max(from, to) - 1).transition

        assert there.kind == higher
        assert back.kind == higher
        assert there.direction != back.direction
        assert there.direction == if(to > from, do: :forward, else: :back)
      else
        assert there == back
      end
    end
  end

  property "a change of the slide in the present view with no black screen, overview, menu or list of keys has a transition, except the kind none" do
    check all program <- decks(),
              a <- state_in(program),
              b <- state_in(program),
              max_runs: @runs do
      quiet? = fn state ->
        state.view != :present or state.blank or state.overview or state.menu or state.help
      end

      {from, _step} = where(program, a)
      {to, _step} = where(program, b)
      kind = elem(program.slides, max(from, to) - 1).transition
      moves = from != to and not quiet?.(a) and not quiet?.(b) and kind != "none"

      assert Interpreter.transition(program, a, b) != nil == moves
    end
  end

  property "with the option loop, the step after the last step is the first step, and the move goes forward" do
    check all slides <-
                list_of(tuple({integer(1..6), member_of(@kinds)}), min_length: 2, max_length: 8),
              key <- member_of(@forward),
              max_runs: @runs do
      {counts, kinds} = Enum.unzip(slides)
      program = program(counts, kinds, loop: true)
      last = Interpreter.initial(program, %{index: tuple_size(program.steps) - 1})
      first = run(program, last, {:key, key})

      assert where(program, first) == {1, 1}

      # The kind comes from the first slide, which the move goes to.
      case elem(program.slides, 0).transition do
        "none" ->
          assert Interpreter.transition(program, last, first) == nil

        kind ->
          assert Interpreter.transition(program, last, first) ==
                   %{kind: kind, direction: :forward}
      end

      # The key of the previous step does not go from the first step to the
      # last step.
      assert run(program, first, {:key, "k"}) == first
    end
  end

  property "with no option loop, the key of the next step makes no change at the last step" do
    check all program <- decks(),
              key <- member_of(@forward),
              max_runs: @runs do
      last = Interpreter.initial(program, %{index: tuple_size(program.steps) - 1})
      assert run(program, last, {:key, key}) == last
    end
  end

  property "a stops and starts the clock of the steps, and each other key keeps it" do
    check all {program, state} <- shown(),
              paused <- boolean(),
              key <- member_of(["j", "k", "Home", "End", "a", "b", "l"]),
              view <- member_of([:present, :speaker]),
              max_runs: @runs do
      state = %{state | paused: paused, view: view, blank: false, help: false, overview: false}
      after_key = run(program, state, {:key, key})

      assert after_key.paused == if(key == "a", do: not paused, else: paused)
    end
  end

  property "a key with no binding in the mode does not change the state" do
    check all {program, state} <- shown(), key <- key(), max_runs: @runs do
      state = %{state | digits: ""}

      mode =
        Enum.find(program.modes, fn mode ->
          Enum.all?(mode.when, fn {k, v} -> state[k] == v end)
        end)

      if not Map.has_key?(mode.keys, key) do
        assert Interpreter.run(program, state, {:key, key}) == {state, []}
      end
    end
  end

  property "on a black screen or on the list of keys, each key and each click closes it, and does nothing more" do
    check all {program, state} <- shown(),
              cover <- member_of([:blank, :help]),
              event <-
                one_of([
                  map(key(), &{:key, &1}),
                  constant({:click, :right}),
                  constant({:swipe, :right})
                ]),
              max_runs: @runs do
      assert Interpreter.run(program, %{state | cover => true}, event) == {state, []}
    end
  end

  property "a digit adds to the slide number, Enter goes to step 1 of that slide, and each other key removes the digits" do
    check all {program, state} <- shown(),
              view <- member_of([:present, :speaker]),
              digits <- map(list_of(member_of(@digits), max_length: 3), &Enum.join/1),
              key <- key(),
              max_runs: @runs do
      typing = %{state | view: view, overview: false, digits: digits}
      after_key = run(program, typing, {:key, key})

      cond do
        key in @digits ->
          assert after_key.digits == digits <> key

        key == "Enter" ->
          assert after_key.digits == ""
          target = if digits != "", do: {String.to_integer(digits), 1}

          if target in Tuple.to_list(program.steps) do
            assert where(program, after_key) == target
          else
            assert after_key.index == state.index
          end

        true ->
          assert after_key.digits == ""
      end
    end
  end

  property "in the overview, o and Escape close it with the same step, and Enter goes to step 1 of the selected slide" do
    check all {program, state} <- shown(),
              selected <- integer(1..slides(program)),
              max_runs: @runs do
      state = %{state | overview: true, selected: selected}

      for key <- ["o", "Escape"] do
        assert run(program, state, {:key, key}) == %{state | overview: false}
      end

      picked = run(program, state, {:key, "Enter"})
      assert picked.overview == false
      assert where(program, picked) == {selected, 1}
    end
  end

  property "a click on a page of the overview goes to step 1 of its slide, or only closes the overview for a slide outside the deck" do
    check all {program, state} <- shown(),
              slide <- integer(-2..(slides(program) + 2)),
              max_runs: @runs do
      state = %{state | overview: true}
      chosen = run(program, state, {:click, :right, Program.element(slide)})

      if {slide, 1} in Tuple.to_list(program.steps) do
        # A change of the step also turns the dimming of code on again, and
        # it turns the laser pointer and the zoom off.
        same = chosen.index == state.index
        undim = state.undim and same
        laser = state.laser and same
        zoom = state.zoom and same

        assert %{chosen | index: state.index} ==
                 %{state | overview: false, undim: undim, laser: laser, zoom: zoom}

        assert where(program, chosen) == {slide, 1}
      else
        assert chosen == %{state | overview: false}
      end
    end
  end

  property "a change of the step turns the laser pointer off, and l turns it on and off" do
    check all {program, state} <- shown(),
              key <- member_of(["j", "k", "Home", "End", "l"]),
              view <- member_of([:present, :speaker]),
              max_runs: @runs do
      state = %{state | laser: true, view: view, blank: false, help: false, overview: false}
      after_key = run(program, state, {:key, key})

      cond do
        key == "l" -> assert after_key.laser == false and after_key.index == state.index
        after_key.index != state.index -> assert after_key.laser == false
        true -> assert after_key.laser == true
      end

      assert run(program, %{state | laser: false}, {:key, "l"}).laser == true
    end
  end

  property "x turns the drawing on and off, and a change of the step keeps it" do
    check all {program, state} <- shown(),
              key <- member_of(["j", "k", "Home", "End", "x"]),
              view <- member_of([:present, :speaker]),
              max_runs: @runs do
      state = %{state | draw: true, view: view, blank: false, help: false, overview: false}
      after_key = run(program, state, {:key, key})

      if key == "x" do
        assert after_key.draw == false and after_key.index == state.index
      else
        assert after_key.draw == true
      end

      assert run(program, %{state | draw: false}, {:key, "x"}).draw == true
    end
  end

  property "the laser pointer and the drawing do not go together" do
    check all {program, state} <- shown(),
              view <- member_of([:present, :speaker]),
              max_runs: @runs do
      state = %{state | view: view, blank: false, help: false, overview: false}

      drawn = run(program, %{state | laser: true, draw: false}, {:key, "x"})
      assert {drawn.draw, drawn.laser} == {true, false}

      pointed = run(program, %{state | laser: false, draw: true}, {:key, "l"})
      assert {pointed.draw, pointed.laser} == {false, true}
    end
  end

  property "z turns the zoom on and off, and a change of the step turns it off" do
    check all {program, state} <- shown(),
              key <- member_of(["j", "k", "Home", "End", "z"]),
              view <- member_of([:present, :speaker]),
              max_runs: @runs do
      state = %{state | zoom: true, view: view, blank: false, help: false, overview: false}
      after_key = run(program, state, {:key, key})

      if key == "z" or after_key.index != state.index do
        assert after_key.zoom == false
      else
        assert after_key.zoom == true
      end

      assert run(program, %{state | zoom: false}, {:key, "z"}).zoom == true
    end
  end

  property "the zoom does not go with the laser pointer or with the drawing" do
    check all {program, state} <- shown(),
              view <- member_of([:present, :speaker]),
              max_runs: @runs do
      state = %{state | view: view, blank: false, help: false, overview: false}

      zoomed = run(program, %{state | laser: true, draw: true, zoom: false}, {:key, "z"})
      assert {zoomed.zoom, zoomed.laser, zoomed.draw} == {true, false, false}

      pointed = run(program, %{state | laser: false, zoom: true}, {:key, "l"})
      assert {pointed.laser, pointed.zoom} == {true, false}

      drawn = run(program, %{state | draw: false, zoom: true}, {:key, "x"})
      assert {drawn.draw, drawn.zoom} == {true, false}
    end
  end

  property "Escape turns the zoom off and calls the function that shows the full slide" do
    check all {program, state} <- shown(),
              zoom <- boolean(),
              view <- member_of([:present, :speaker]),
              max_runs: @runs do
      state = %{state | zoom: zoom, view: view, blank: false, help: false, overview: false}

      assert Interpreter.run(program, state, {:key, "Escape"}) ==
               {%{state | zoom: false, digits: ""}, [:zoom_out]}
    end
  end

  property "h changes the tool, and c calls the function that removes the drawing" do
    check all {program, state} <- shown(),
              view <- member_of([:present, :speaker]),
              max_runs: @runs do
      state = %{state | view: view, blank: false, help: false, overview: false}

      assert run(program, state, {:key, "h"}).highlighter == not state.highlighter

      assert Interpreter.run(program, state, {:key, "c"}) ==
               {%{state | digits: ""}, [:clear_drawing]}
    end
  end

  property "a change of the step turns the dimming of code on again, and d turns it off" do
    check all {program, state} <- shown(),
              key <- member_of(["j", "k", "Home", "End", "d"]),
              max_runs: @runs do
      state = %{state | undim: true, view: :present, blank: false, help: false, overview: false}
      after_key = run(program, state, {:key, key})

      cond do
        key == "d" -> assert after_key.undim == false and after_key.index == state.index
        after_key.index != state.index -> assert after_key.undim == false
        true -> assert after_key.undim == true
      end

      assert run(program, %{state | undim: false}, {:key, "d"}).undim == true
    end
  end

  property "m opens the menu with the cursor at the current step, and the step does not change" do
    check all {program, state} <- shown(),
              view <- member_of([:present, :speaker]),
              max_runs: @runs do
      state = %{state | view: view, blank: false, help: false, overview: false, menu: false}
      opened = run(program, state, {:key, "m"})

      assert opened.menu and opened.cursor == state.index
      assert opened.index == state.index
    end
  end

  property "in the menu, j and k move the cursor inside the deck, and the step does not change" do
    check all {program, state} <- shown(),
              keys <- list_of(member_of(["j", "k", "ArrowDown", "ArrowUp"]), max_length: 12),
              max_runs: @runs do
      state = %{
        state
        | blank: false,
          help: false,
          overview: false,
          menu: true,
          cursor: state.index
      }

      moved =
        Enum.reduce(keys, state, fn key, state ->
          after_key = run(program, state, {:key, key})
          step = if key in ["j", "ArrowDown"], do: 1, else: -1
          expected = state.cursor + step

          if expected in 0..(tuple_size(program.steps) - 1)//1,
            do: assert(after_key.cursor == expected),
            else: assert(after_key.cursor == state.cursor)

          after_key
        end)

      assert moved.index == state.index and moved.menu
    end
  end

  property "in the menu, Enter goes to the step of the cursor and closes the menu, and m closes it with no move" do
    check all {program, state} <- shown(),
              cursor <- integer(0..(tuple_size(program.steps) - 1)),
              max_runs: @runs do
      state = %{state | blank: false, help: false, overview: false, menu: true, cursor: cursor}

      gone = run(program, state, {:key, "Enter"})
      assert gone.index == cursor and not gone.menu

      for key <- ["m", "Escape"] do
        closed = run(program, state, {:key, key})
        assert closed.index == state.index and not closed.menu
      end
    end
  end

  property "a click, a tap or a swipe in the handout view or in the overview does not change the state" do
    check all {program, state} <- shown(),
              where <- member_of([:handout, :overview]),
              event <-
                member_of([
                  {:click, :right},
                  {:click, :left_third},
                  {:swipe, :left},
                  {:swipe, :right}
                ]),
              max_runs: @runs do
      still =
        if where == :handout,
          do: %{state | view: :handout, overview: false},
          else: %{state | overview: true}

      assert run(program, still, event) == still
    end
  end

  property "columns returns the smallest number of columns with as many rows as columns or fewer" do
    check all slides <- integer(1..100_000), max_runs: @runs do
      width = Program.columns(slides)
      assert width * width >= slides
      assert width == 1 or (width - 1) * (width - 1) < slides
    end
  end
end
