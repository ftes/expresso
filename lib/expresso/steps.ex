defmodule Expresso.Steps do
  @moduledoc """
  Makes the list of each step in a deck for the presenter

  The renderer writes the list into the document as JSON, in the element
  `script#expresso-deck`. The presenter script reads it at load. The script
  holds the index of the current step in the list, and it reads each other
  value from the list. It calculates nothing from the deck.

  The JSON object has three keys:

    * `"steps"` - one entry for each step of each slide, in sequence. An entry
      is `[slide, step, fraction, done, position, previous, next, advance]`.
      `entries/1` tells what each value is.
    * `"slides"` - one object for each slide, in sequence. `slides/1` tells
      what each key is.
    * `"duration_ms"` - the length of the talk in milliseconds, or `null`.
      `duration/1` returns it.

  A slide with the option `hidden true` is not a part of the talk. The list
  holds its steps, because the presenter can go to it. The talk skips it.
  `docs/hidden-slides.md` gives the design.

  `docs/timed-advance.md` gives the design for the `advance` option and the
  `loop` option. `docs/reference/time-option.md` gives the rules of the `time`
  option.

  `docs/research/elixir-presenter-report.md` gives the reason for the list.
  """

  alias Expresso.{Deck, Slide}
  alias Expresso.Overlay.Render
  alias Expresso.Presenter.Schema.Record

  @typedoc "One step of a deck"
  @type entry :: %{
          slide: pos_integer(),
          step: non_neg_integer(),
          fraction: float(),
          done: float(),
          position: String.t(),
          previous: non_neg_integer() | nil,
          next: non_neg_integer() | nil,
          advance: pos_integer() | nil
        }

  @typedoc "One slide of a deck"
  @type slide :: %{
          first: non_neg_integer(),
          first_step: 0 | 1,
          steps: pos_integer(),
          transition: String.t(),
          number: pos_integer() | nil,
          name: String.t() | nil
        }

  # The number of decimal places of `fraction` and `done`. Four places are
  # sufficient for the width of the progress bar and for the pace.
  @places 4

  @doc """
  Return one entry for each step of each slide, in sequence

  The first slide is slide 1. The first step of a slide is step 1, or step 0 for a
  slide with a step 0. `slide` is the
  place of the slide in the deck, and a hidden slide has a place too. An
  entry holds:

    * `fraction` - the part of the talk before the step, from 0 at the first
      step to 1 at the last step. The progress bar shows it. A talk with one
      step gets 0.
    * `done` - the part of the talk that the speaker view compares with the
      time that the presenter used. It is the part of the steps of the talk
      before the step. The last step also has its part, so the value is less
      than 1. In a deck with a plan, it is the planned end of the step, from 0
      to 1. A deck has a plan when it has the option `duration`, and a slide of
      the talk has the option `time`.
    * `position` - the text of the speaker view, such as
      `"Slide 4 of 13, step 2 of 3"`. A slide with one step gets no step part.
      The last number is the largest step number, so a slide with the steps 0 to
      3 reads "step 0 of 3" to "step 3 of 3".
      A step with a label gets the label after a colon, such as
      `"Slide 4 of 13, step 2 of 3: The restart"`.
    * `previous` and `next` - the index of the step that the key of the
      previous step and the key of the next step go to, or `nil` at an end of
      the talk. With the option `loop true` of the deck, the `next` of the
      last step is the first step of the talk.
    * `advance` - the time of the step in milliseconds, or `nil` for a step
      that waits for a key. The option `advance` of the slide gives it, then
      the option of the deck. The value `false` of a slide gives `nil`. A
      list gives the time of each step in sequence from the first step of the
      slide, and a step after the end of the list takes the last time of the
      list.

  In a plan, a step with a time from the option `time` has that time, and the
  other steps share the rest of `duration` in equal parts. When the times are
  longer than `duration`, each time gets shorter in proportion, and a step with
  no time gets no part. When each step has a time and the sum is less than
  `duration`, the rest stays free after the last step. A list has the rules of
  the option `advance`.

  The numbers of `position` count only the slides of the talk. A step of a
  hidden slide gets `"Hidden slide after slide 4 of 13"`, and
  `"Hidden slide before slide 1 of 13"` in front of the first slide of the
  talk. Its `fraction` and its `done` are the values of the last step of the
  talk before it, so the progress bar does not move on a hidden slide.

  `previous` and `next` go to the nearest step of the same slide or of a
  slide of the talk. Thus they skip each hidden slide, and on a hidden slide
  they go through its steps and then back into the talk.

  The presenter adds ", black screen" or ", white screen" to the position
  while the screen is black or white.
  """
  @spec entries(Deck.t()) :: [entry()]
  def entries(%Deck{} = deck) do
    count = Deck.talk_length(deck)
    steps = steps(deck)
    talk = Enum.reject(steps, & &1.hidden)
    total = length(talk)
    done = deck |> duration() |> done(Enum.map(talk, & &1.time)) |> List.to_tuple()
    places = steps |> Enum.map(&{&1.slide, &1.hidden}) |> List.to_tuple()
    first = first(deck, steps)

    {entries, _before} =
      steps
      |> Enum.with_index()
      |> Enum.map_reduce(0, fn {step, index}, before ->
        # `before` is the number of steps of the talk in front of this step. A
        # step of a hidden slide takes the place of the step of the talk
        # before it.
        place = if step.hidden, do: max(before - 1, 0), else: before

        entry = %{
          slide: step.slide,
          step: step.step,
          fraction: part(place, total - 1),
          done: if(total == 0, do: 0.0, else: elem(done, place)),
          position: position(step, count) <> step_part(step) <> label(step.label),
          previous: move(places, index, -1),
          next: move(places, index, 1) || first,
          advance: step.advance
        }

        {entry, if(step.hidden, do: before, else: before + 1)}
      end)

    entries
  end

  # Each step of a deck with the number of its slide in the talk. A hidden
  # slide holds the number of the slide of the talk before it, or 0.
  defp steps(%Deck{slides: slides} = deck) do
    {steps, _shown} =
      slides
      |> Enum.with_index(1)
      |> Enum.flat_map_reduce(0, fn {slide, place}, shown ->
        hidden = Slide.hidden?(slide)
        number = if hidden, do: shown, else: shown + 1
        max = Render.max_step(slide)
        first_step = Render.first_step(slide)
        labels = (slide.metadata || %{})[:labels] || %{}

        steps =
          for step <- Render.steps(slide) do
            %{slide: place, step: step, first_step: first_step, last: max}
            |> Map.merge(%{label: labels[step], hidden: hidden, number: number})
            |> Map.put(:advance, advance(deck, slide, step - first_step))
            |> Map.put(:time, time(slide, :time, step - first_step))
          end

        {steps, number}
      end)

    steps
  end

  # With the option `loop`, the step after the last step is the first step of
  # the talk. The function returns its index, or nil for a deck with no loop
  # and for a deck with no slide of the talk.
  defp first(%Deck{metadata: %{loop: true}}, steps),
    do: Enum.find_index(steps, &(not &1.hidden))

  defp first(_deck, _steps), do: nil

  # The index of the nearest step in a direction that is a step of the same
  # slide or of a slide of the talk, or nil.
  defp move(places, index, by) do
    {slide, _hidden} = elem(places, index)

    (index + by)
    |> Stream.iterate(&(&1 + by))
    |> Enum.find(&(&1 < 0 or &1 >= tuple_size(places) or stays?(elem(places, &1), slide)))
    |> then(&if &1 >= 0 and &1 < tuple_size(places), do: &1)
  end

  defp stays?({slide, _hidden}, slide), do: true
  defp stays?({_other, hidden}, _slide), do: not hidden

  @doc """
  Return one map for each slide, in sequence

  A map holds:

    * `first` - the index of the first entry of the slide in the list of
      `entries/1`. This entry is step 0 or step 1.
    * `first_step` - the number of the first step of the slide: 0 or 1.
    * `steps` - the number of entries of the slide. The last step number of
      the slide is `first_step + steps - 1`.
    * `transition` - the kind of the transition into the slide, such as
      `"fade"` or `"wipe-down"`. The option of the slide comes first, then the
      option of the deck, then `"fade"`. `kind/1` gives the name.
    * `number` - the number of the slide in the talk, or `nil` for a hidden
      slide. The presenter goes to the slide with this number when the
      presenter types the number.
    * `name` - the name of the slide, or `nil`. The speaker view writes it
      into the lines of the `advance` option that it makes from the time of
      each slide.
  """
  @spec slides(Deck.t()) :: [slide()]
  def slides(%Deck{slides: slides} = deck) do
    {list, _next} =
      Enum.map_reduce(slides, {0, 0}, fn slide, {first, shown} ->
        first_step = Render.first_step(slide)
        steps = Render.max_step(slide) - first_step + 1
        {number, shown} = if Slide.hidden?(slide), do: {nil, shown}, else: {shown + 1, shown + 1}
        entry = %{first: first, first_step: first_step, steps: steps}

        entry =
          Map.merge(entry, %{transition: transition(deck, slide), number: number})

        {Map.put(entry, :name, name(slide)), {first + steps, shown}}
      end)

    list
  end

  @doc """
  Return the length of the talk in milliseconds, or nil

  The `duration` option of the deck gives the length in minutes. A value that
  is not a positive integer gives nil. The address parameter `?duration=`
  replaces the length in the browser.
  """
  @spec duration(Deck.t()) :: pos_integer() | nil
  def duration(%Deck{metadata: metadata}) do
    case metadata do
      %{duration: minutes} when is_integer(minutes) and minutes > 0 -> minutes * 60_000
      _other -> nil
    end
  end

  @doc """
  Return the sum of the planned times of the talk in milliseconds

  The option `time` of a slide gives the time of each of its steps. A step with
  no time and a step of a hidden slide add nothing.
  `Expresso.TimeVerifier` compares the sum with the length of the talk.
  """
  @spec planned(Deck.t()) :: non_neg_integer()
  def planned(%Deck{} = deck) do
    deck
    |> steps()
    |> Enum.reject(& &1.hidden)
    |> Enum.map(& &1.time)
    |> sum()
  end

  @doc """
  Return the list of the steps as JSON for the `script` element

  `Expresso.Json.for_script/1` writes the text, so it has no `<`, and a value
  cannot close the `script` element.

  The keys of each object are in alphabetical order, so each render of a deck
  gives the same text.
  """
  @spec json(Deck.t()) :: String.t()
  def json(deck) do
    # The keys are strings and not atoms. The order of the atom keys of a small
    # map comes from the order in which the VM made the atoms, and a different VM
    # can make them in a different order. A map with string keys keeps them in
    # alphabetical order.
    %{
      "steps" => Enum.map(entries(deck), &Record.write(:written_entry, &1)),
      "slides" =>
        Enum.map(slides(deck), fn slide ->
          %{
            "first" => slide.first,
            "first_step" => slide.first_step,
            "name" => slide.name,
            "number" => slide.number,
            "steps" => slide.steps,
            "transition" => slide.transition
          }
        end),
      "duration_ms" => duration(deck)
    }
    |> Expresso.Json.for_script()
  end

  # The part `index / total`. A total of 0 occurs for a deck with one step.
  defp part(_index, 0), do: 0.0
  defp part(index, total), do: Float.round(index / total, @places)

  defp label(nil), do: ""
  defp label(label), do: ": " <> label

  defp position(%{hidden: false, number: number}, count), do: "Slide #{number} of #{count}"
  defp position(%{hidden: true}, 0), do: "Hidden slide"
  defp position(%{hidden: true, number: 0}, count), do: "Hidden slide before slide 1 of #{count}"

  defp position(%{hidden: true, number: number}, count),
    do: "Hidden slide after slide #{number} of #{count}"

  defp step_part(%{first_step: first, last: first}), do: ""
  defp step_part(%{step: step, last: last}), do: ", step #{step} of #{last}"

  # The time of a step for the clock of the steps: the option of the slide,
  # then the option of the deck. The value `false` of a slide gives no time.
  defp advance(_deck, %Slide{metadata: %{advance: false}}, _index), do: nil

  defp advance(deck, slide, index),
    do: time(slide, :advance, index) || positive(deck.metadata[:advance])

  # The time of a step from the option `advance` or `time` of its slide, or nil.
  # A list gives the time of each step from the first step of the slide, and a
  # step after its end takes its last time. `index` is the place of the step in
  # the slide.
  defp time(slide, option, index) do
    case (slide.metadata || %{})[option] do
      [_time | _rest] = times -> positive(Enum.at(times, index, List.last(times)))
      time -> positive(time)
    end
  end

  # The `done` of each step of the talk, from the length of the talk and the
  # planned time of each step. With no length or with no planned time, it is the
  # start of the step, and each step has the same part.
  defp done(duration, times) do
    if duration == nil or Enum.all?(times, &is_nil/1),
      do: starts(length(times)),
      else: ends(duration, times)
  end

  defp starts(total), do: Enum.map(1..total//1, &part(&1 - 1, total))

  # A step with no time gets an equal part of the rest. When the planned times
  # are longer than the talk, the rest is 0, and `whole` is the sum of the times.
  # Each time then gets shorter in proportion.
  defp ends(duration, times) do
    planned = sum(times)
    whole = max(duration, planned)
    share = (whole - planned) / max(Enum.count(times, &is_nil/1), 1)

    times
    |> Enum.scan(0, fn time, start -> start + (time || share) end)
    |> Enum.map(&part(&1, whole))
  end

  defp sum(times), do: times |> Enum.reject(&is_nil/1) |> Enum.sum()

  # The name of a slide as text, or nil for a slide with no name.
  defp name(%Slide{name: name}) when is_binary(name), do: name
  defp name(_slide), do: nil

  defp positive(time) when is_integer(time) and time > 0, do: time
  defp positive(_other), do: nil

  defp transition(deck, slide) do
    [(slide.metadata || %{})[:transition], (deck.metadata || %{})[:transition]]
    |> Enum.find(:fade, & &1)
    |> kind()
  end

  @doc """
  Give the kind of a transition, as the presenter and the style sheet write it

  The kind is the name of the atom with a hyphen for each underscore, as for
  an effect. The style sheet then gives the rule for
  `html[data-transition="wipe-down"]`.

      iex> Expresso.Steps.kind(:wipe_down)
      "wipe-down"
  """
  @spec kind(atom()) :: String.t()
  def kind(transition), do: transition |> Atom.to_string() |> String.replace("_", "-")
end
