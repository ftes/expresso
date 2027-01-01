defmodule Expresso.Presenter.Interpreter do
  @moduledoc """
  Runs the program of the presenter on a state

  This module is the reference interpreter that
  `docs/research/elixir-presenter-report.md` describes in its section
  "Interpreter". Each function is pure. `run/3` takes a state and an event,
  and it returns the next state. Thus the tests of the presenter behavior
  need no browser.

  `run/3` does the first three steps that the interpreter in the browser does:

    1. It finds the first mode whose condition the state matches.
    2. It finds the commands of the event in that mode.
    3. It applies the commands to the state, one after the other.

  A change of the step sets each field in the option `reset` of the presenter
  to its first value. Thus the key `d`, which turns off the dimming of code,
  has an effect only on the step where the presenter pressed it.

  The interpreter does not apply the modes to the fragment of the address or
  to the messages between the two windows. These two events go to a slide and
  a step of the deck directly.
  """

  alias Expresso.Presenter.Program

  @typedoc "The state of the presenter. `Expresso.Presenter.Definition` declares the fields."
  @type state :: %{atom() => term()}

  @typedoc """
  An event

  A click can hold the commands of the element under it, such as a page of the
  overview. A key can hold the value of `KeyboardEvent.code` as a third element.
  The interpreter then finds the binding of a letter key in upper case, and of a
  letter key on a layout of another script. A message holds the slide and the
  step of the other window, and its fields of the option `sync`, such as the
  black screen. The script already made sure of their types.
  """
  @type event ::
          {:key, String.t()}
          | {:key, String.t(), String.t()}
          | {:click, :left_third | :right}
          | {:click, :left_third | :right, [term()] | nil}
          | {:swipe, :left | :right}
          | {:hash, String.t()}
          | {:message, %{slide: integer(), step: integer(), fields: map()}}

  @typedoc "The kind and the direction of a transition"
  @type transition :: %{kind: String.t(), direction: :forward | :back}

  @doc """
  Return the first state of a program, with some fields replaced

  The script replaces the view for the speaker view, `progress` from the deck
  and `every` from the address.
  """
  @spec initial(Program.t(), map()) :: state()
  def initial(program, fields \\ %{}), do: Map.merge(program.state, fields)

  @doc """
  Apply one event to a state

  Returns the new state and the built-in functions that the event calls, such
  as `:open_speaker`, in sequence.
  """
  @spec run(Program.t(), state(), event()) :: {state(), [atom()]}
  def run(program, state, {:hash, fragment}) do
    # `\z`: in PCRE, `$` also matches before a final newline, but in JavaScript it does not.
    case Regex.run(~r/^#(\d+)(?:\.(\d+))?\z/, fragment) do
      [_all, slide] ->
        slide = number(slide)

        {position(program, state, slide, in_slide(program, slide, 0), %{
           blank: false,
           white: false
         }), []}

      [_all, slide, step] ->
        slide = number(slide)

        {position(program, state, slide, in_slide(program, slide, number(step)), %{
           blank: false,
           white: false
         }), []}

      nil ->
        {state, []}
    end
  end

  def run(program, state, {:message, %{slide: slide, step: step, fields: fields}}),
    do: {position(program, state, slide, step, Map.take(fields, program.sync)), []}

  def run(program, state, {:click, region}), do: run(program, state, {:click, region, nil})

  def run(program, state, event) do
    case Enum.find(program.modes, &matches?(&1.when, state)) do
      nil ->
        {state, []}

      mode ->
        {after_event, effects} =
          mode
          |> commands(event)
          |> Enum.reduce({state, []}, &apply_command(program, event, &1, &2))

        {reset(program, state, after_event), effects}
    end
  end

  # A change of the step gives each field of the option `reset` its first
  # value.
  defp reset(_program, %{index: index}, %{index: index} = after_event), do: after_event

  defp reset(program, _before, after_event),
    do: Map.merge(after_event, Map.take(program.state, program.reset))

  @doc """
  Tell if the browser must not use an event

  The result is true when the state changed or the event called a built-in
  function. A key that changes nothing goes to the browser, so the arrow keys
  still scroll the pages of the handout view.
  """
  @spec prevented?(state(), state(), [atom()]) :: boolean()
  def prevented?(before, after_event, effects), do: after_event != before or effects != []

  @doc """
  Return the slide and the step of the current state, or nil for a deck with no slide
  """
  @spec entry(Program.t(), state()) :: {pos_integer(), non_neg_integer()} | nil
  def entry(program, state) do
    if state.index < tuple_size(program.steps), do: elem(program.steps, state.index)
  end

  @doc """
  Return the fragment of the address for a state, such as `#4.2`

  For a deck with no slide, the function returns `#1.1`. A slide with a step 0
  has the address `#4.0` at that step.
  """
  @spec hash(Program.t(), state()) :: String.t()
  def hash(program, state) do
    {slide, step} = entry(program, state) || {1, 1}
    "##{slide}.#{step}"
  end

  @doc """
  Return the transition between two states, or nil

  Only a move to a different slide in the present view has a transition. A
  black screen, the overview, the menu and the list of keys cover the slide, so
  a move from them or to them has no transition. In the two directions, the
  kind comes from the slide with the higher number. The kind `"none"` has no
  transition.

  With the option `loop` of the deck, the step after the last step of the
  talk is the first step of the talk. That move goes forward, and its kind
  comes from the slide that it goes to.
  """
  @spec transition(Program.t(), state(), state()) :: transition() | nil
  def transition(program, before, after_event) do
    from = slide(program, before)
    to = slide(program, after_event)
    loop = to < from and next(program, before.index) == after_event.index
    border = if loop, do: to, else: max(from, to)

    with false <- from == to or quiet?(before) or quiet?(after_event),
         kind when kind != "none" <- kind(program, border) do
      %{kind: kind, direction: if(to > from or loop, do: :forward, else: :back)}
    else
      _no_transition -> nil
    end
  end

  # The index of the step after a step in the talk, or nil.
  defp next(program, index) do
    if index < tuple_size(program.moves), do: program.moves |> elem(index) |> elem(1)
  end

  defp quiet?(state) do
    state.view != :present or state.blank or state.overview or state.menu or state.help
  end

  defp kind(program, slide) do
    if slide <= tuple_size(program.slides),
      do: elem(program.slides, slide - 1).transition,
      else: "fade"
  end

  defp matches?(condition, state),
    do: Enum.all?(condition, fn {key, value} -> state[key] == value end)

  defp commands(%{any: any}, _event) when is_list(any), do: any
  defp commands(mode, {:key, key}), do: commands(mode, {:key, key, nil})
  defp commands(mode, {:key, key, code}), do: keyed(mode, key, code) || mode.other || []

  defp commands(%{element: each}, {:click, _region, element})
       when is_list(each) and is_list(element),
       do: each ++ element

  defp commands(mode, {:click, region, _element}), do: Map.get(mode.click, region, [])
  defp commands(mode, {:swipe, direction}), do: Map.get(mode.swipe, direction, [])

  # The commands of a key in a mode, or nil. The lookup tries the value of
  # `KeyboardEvent.key`, as it is. Then it tries the same value in lower case,
  # when it is one character. Last, when the value is not a Latin letter, it
  # tries the Latin letter of `KeyboardEvent.code`, such as "b" for "KeyB".
  defp keyed(mode, key, code) do
    with nil <- Map.get(mode.keys, key),
         1 <- String.length(key),
         lower = String.downcase(key),
         nil <- Map.get(mode.keys, lower),
         false <- lower =~ ~r/^[a-z]$/,
         [_, letter] <- Regex.run(~r/^Key([A-Z])$/, code || "") do
      Map.get(mode.keys, String.downcase(letter))
    else
      found when is_list(found) -> found
      _no -> nil
    end
  end

  defp apply_command(_program, _event, {:builtin, name}, {state, effects}),
    do: {state, effects ++ [name]}

  defp apply_command(program, event, command, {state, effects}),
    do: {command(program, event, command, state), effects}

  defp command(_program, _event, {:set, field, value}, state), do: %{state | field => value}

  defp command(_program, _event, {:toggle, field}, state),
    do: %{state | field => not state[field]}

  defp command(program, _event, {:clear, field}, state),
    do: %{state | field => program.state[field]}

  defp command(program, _event, {:assign, :selected, {:entry, :slide}}, state),
    do: %{state | selected: slide(program, state)}

  defp command(_program, {:key, key}, {:append, :digits}, state),
    do: %{state | digits: state.digits <> key}

  defp command(_program, {:key, key, _code}, {:append, :digits}, state),
    do: %{state | digits: state.digits <> key}

  defp command(program, _event, {:step, by}, state), do: step(program, state, by)
  defp command(program, _event, {:goto, index}, state), do: goto(program, state, index)

  defp command(program, _event, {:goto_slide, :selected}, state),
    do: goto_slide(program, state, state.selected)

  defp command(program, _event, {:goto_slide, slide}, state),
    do: goto_slide(program, state, slide)

  defp command(program, _event, {:select, slide}, state), do: select(program, state, slide)

  defp command(program, _event, {:select_by, by}, state),
    do: select(program, state, state.selected + by)

  defp command(_program, _event, {:copy, to, from}, state), do: %{state | to => state[from]}

  # A move past the first step or the last step makes no change.
  defp command(program, _event, {:move, field, by}, state) do
    value = state[field] + by

    if value >= 0 and value < tuple_size(program.steps),
      do: %{state | field => value},
      else: state
  end

  defp command(program, _event, {:go, field}, state), do: goto(program, state, state[field])

  defp command(_program, _event, :go_typed, %{digits: ""} = state), do: state

  defp command(program, _event, :go_typed, state),
    do: goto_number(program, %{state | digits: ""}, number(state.digits))

  # A move goes to the step before or the step after in the talk, one step at
  # a time, so it skips each hidden slide. A move past the first step or the
  # last step of the talk makes no change.
  defp step(program, state, by) do
    case move(program, state.index, by) do
      nil -> state
      index -> %{state | index: index}
    end
  end

  defp move(_program, index, 0), do: index

  defp move(program, index, by) when index < tuple_size(program.moves) do
    {previous, next} = elem(program.moves, index)

    case if(by > 0, do: next, else: previous) do
      nil -> nil
      index -> move(program, index, by - div(by, abs(by)))
    end
  end

  # A deck with no slide has no step.
  defp move(_program, _index, _by), do: nil

  defp goto(program, state, index)
       when is_integer(index) and index >= 0 and index < tuple_size(program.steps),
       do: %{state | index: index}

  defp goto(_program, state, _index), do: state

  defp goto_slide(program, state, slide) do
    case first_index(program, slide) do
      nil -> state
      index -> %{state | index: index}
    end
  end

  # Go to the first step of the slide of the talk with a number. A hidden slide has no
  # number, and a number that no slide has makes no change.
  defp goto_number(program, state, number) do
    program.slides
    |> Tuple.to_list()
    |> Enum.find(&(&1.number == number))
    |> case do
      nil -> state
      %{first: first} -> %{state | index: first}
    end
  end

  # A slide outside the deck makes no change.
  defp select(program, state, slide) when slide >= 1 and slide <= tuple_size(program.slides),
    do: %{state | selected: slide}

  defp select(_program, state, _slide), do: state

  # Go to a slide and a step, and set the fields of a fragment or of a message.
  # A change of the step resets the fields of the option `reset` before the
  # fields apply. A slide and a step that the deck does not have make no
  # change, and the current position with the same fields also makes no change.
  defp position(program, state, slide, step, fields) do
    with index when index != nil <- index_of(program, slide, step),
         moved = program |> reset(state, %{state | index: index}) |> Map.merge(fields),
         true <- moved != state do
      %{moved | digits: ""}
    else
      _no_change -> state
    end
  end

  # A step of a fragment that the slide does not have becomes its nearest step:
  # the first step for a smaller number, and the last step for a number past
  # the last step. Thus `#3.0` goes to step 1 of a slide with no step 0, and an
  # old bookmark shows the right slide after the slide loses a step.
  defp in_slide(program, slide, step) do
    if slide >= 1 and slide <= tuple_size(program.slides) do
      %{first_step: first_step, steps: steps} = elem(program.slides, slide - 1)
      step |> max(first_step) |> min(first_step + steps - 1)
    else
      step
    end
  end

  # The index of the first entry of a slide, or nil.
  defp first_index(program, slide) do
    if slide >= 1 and slide <= tuple_size(program.slides),
      do: elem(program.slides, slide - 1).first
  end

  defp index_of(program, slide, step) do
    if slide >= 1 and slide <= tuple_size(program.slides) do
      %{first: first, first_step: first_step, steps: steps} = elem(program.slides, slide - 1)
      if step >= first_step and step < first_step + steps, do: first + step - first_step
    end
  end

  defp slide(program, state) do
    case entry(program, state) do
      {slide, _step} -> slide
      nil -> 1
    end
  end

  defp number(digits), do: String.to_integer(digits)
end
