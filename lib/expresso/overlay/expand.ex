defmodule Expresso.Overlay.Expand do
  @moduledoc """
  Expands the overlay specifications of one slide

  `slide/2` does the work of the transformer, and it is a pure function on an
  `Expresso.Slide` struct.

  `docs/overlays.md` gives the rules.
  """

  alias Expresso.Element.{Chart, Code, Hierarchy, Note, On, Pause}
  alias Expresso.Element.Hierarchy.Steps
  alias Expresso.Overlay
  alias Expresso.Slide
  alias Shoddy.Result

  @doc """
  Expand the specifications of a slide

  The function reads the elements in document order, and it replaces each
  `:next` with the value of the counter. The counter of the slide starts at 1.
  A `pause` at the level of the slide increments the counter, and the function
  removes it. Inside an element, the `at` option reads the counter first, then
  each `on` entity in order, then each child element. A `pause` inside an
  element stays in place, and the verifier reports it.

  The maximum step number is the `steps` option of the slide when the slide
  declares it. Otherwise it is the largest step number of the specifications,
  or 1 when no specification has a step number. The function writes the
  maximum into `metadata.max_step`, and it puts the step numbers of each
  specification into the `steps` field of the element or of the `on` entity.
  An element without an `at` option keeps `nil` in that field.

  The `auto_reveal` option of the slide gives an implicit `[from: :next]` to
  each element at the level of the slide that has no `at` option, but not to a
  `footnote` or a `spacer`. The function applies the option before the
  counter walk. It changes no nested element, and a nested element without an
  `at` option keeps `nil`.

  The `reveal` option of an element, such as a `list` or a `table`, gives the
  same implicit specification to each child of the element that has no `at`
  option. With a `header` option, the first child keeps `nil`. A code element
  holds a list in the option, and `Expresso.Element.Code.build/1` makes its
  children with the specification before this function runs.

  The children of an element with an absolute `at` option read a counter that
  starts at the first step of the element, and the counter of the slide does
  not change. The same counter gives the steps of the `whole_first` option,
  of the groups of the `highlight` option and of the frames of a chart. The
  descendants of the children read the same counter. Therefore they show one
  after the other from the first step of the element.

  An element with a lead step, such as a code element with `whole_first`, shows at
  its lead step. When the element has a relative `at` option or gets one from
  `auto_reveal`, the specification takes that step, and the function adds no
  second step before the first group.

  An implicit specification has the mark `implicit`. When a marked specification
  takes step 1, the function writes `first_step: 0` into `metadata`, so the
  slide opens at step 0 with no child of `reveal`. A slide with no such
  specification has no `first_step` key. A specification in an `on` entity, in
  a chart frame or in a highlight group never counts. The function clears each
  mark afterward.

  A `reveal` element that gets its specification from `auto_reveal` takes no
  step of its own. It shows with the first thing inside it that takes a step.
  When nothing inside it takes a step, the element takes one step. The option
  `reveal_with_slide` of the slide, or of the deck when the slide has none,
  turns off this rule and the step 0. Each step is then the same as it was
  before the step 0 existed. `docs/reveal-first-step.md` gives the rules.

  The `reveal` option of a tree gives each group of nodes one step, and the
  `dim` option of a tree dims each node. `Expresso.Element.Hierarchy.Steps`
  gives the rules.

  The `dim` option of a list, a table or a code element gives each child the
  state `dim` from the first step of a later child. The function adds an `on`
  entity with the state after the expansion, with the steps of the child from
  that step. A child without steps does not dim.

  A tag with the attribute `at` in the text of a text area or of an item is a
  part of the text. `Expresso.Overlay.Inline.extract/1` makes a child of the
  element for each part before the counter walk, so a part reads the counter
  after the `at` option and the `on` entities of its element, in the order of
  the text.

  The function gives an error when a specification has a step number that is
  more than the maximum. It gives the same error for a step of the `handout`
  option of the slide. That option does not change the maximum.

  A `note` entity takes no step from the counter, and it does not change the
  maximum. The function puts the step numbers of its `at` option into its
  `steps` field, and it gives an error for a step that the slide does not
  have. A note with no `at` option keeps `nil`, also with `auto_reveal`.

  The `label` option of a `pause` names the step that the pause starts, and
  the `labels` option of the slide names each step from step 1. The function
  writes the names into `metadata.labels`, a map from a step number to its
  name. It gives an error for a name of a step that the slide does not have,
  and for a step with two names.
  """
  @spec slide(Slide.t(), keyword()) :: {:ok, Slide.t()} | {:error, String.t()}
  def slide(%Slide{} = slide, opts \\ []) do
    with_slide = effective(slide.reveal_with_slide, Keyword.get(opts, :reveal_with_slide))

    with {:ok, elements} <- Overlay.Inline.extract(slide.elements || []),
         do: expand_slide(slide, elements, with_slide)
  end

  defp effective(nil, nil), do: false
  defp effective(nil, deck), do: deck
  defp effective(slide, _deck), do: slide

  defp expand_slide(%Slide{} = slide, elements, with_slide) do
    elements = auto_reveal(elements, slide.auto_reveal, mark(with_slide))
    paused = pause_labels(elements, 1)
    {elements, _counter} = resolve(elements, 1, not with_slide)
    first = if not with_slide and implicit_first?(elements), do: 0
    elements = Enum.map(elements, &clear/1)
    max = slide.steps || max_step(elements) || 1

    with {:ok, elements} <- expand(elements, max),
         {:ok, _steps} <- handout(slide.handout, max),
         {:ok, labels} <- labels(slide.labels, paused, max) do
      metadata =
        (slide.metadata || %{})
        |> Map.put(:max_step, max)
        |> then(&if labels == %{}, do: &1, else: Map.put(&1, :labels, labels))
        |> then(&if first, do: Map.put(&1, :first_step, first), else: &1)

      {:ok, %Slide{slide | elements: elements, metadata: metadata}}
    end
  end

  defp mark(true), do: Overlay.from_next()
  defp mark(false), do: Overlay.implicit_next()

  # An element, a child or a tree node with a marked specification that takes
  # step 1. A specification of an `on` entity, of a frame or of a highlight
  # group has no mark, and this function does not read them.
  defp implicit_first?(elements) do
    Enum.any?(elements, fn
      %Pause{} ->
        false

      %Note{} ->
        false

      element ->
        marked_first?(at(element)) or implicit_first?(children(element))
    end)
  end

  defp marked_first?(%Overlay{implicit: true} = spec), do: Overlay.first_step(spec) == 1
  defp marked_first?(_spec), do: false

  # Remove the mark from each specification of an element and its children.
  defp clear(%Pause{} = pause), do: pause
  defp clear(%Note{} = note), do: note

  defp clear(element) do
    element =
      case at(element) do
        %Overlay{} = spec -> %{element | at: Overlay.clear(spec)}
        _none -> element
      end

    if Map.has_key?(element, :elements),
      do: %{element | elements: Enum.map(children(element), &clear/1)},
      else: element
  end

  # The step that each pause with a label starts. The walk gives the counter
  # as `resolve/2` does, and it keeps only the labels.
  defp pause_labels([], _counter), do: []

  defp pause_labels([%Pause{label: label} | rest], counter) do
    named = if label, do: [{counter + 1, label}], else: []
    named ++ pause_labels(rest, counter + 1)
  end

  defp pause_labels([element | rest], counter) do
    {_element, counter} = resolve_element(element, counter, false)
    pause_labels(rest, counter)
  end

  # The names of the steps: the labels option of the slide from step 1, and
  # the label of each pause.
  defp labels(list, paused, max) do
    listed =
      for {label, step} <- Enum.with_index(List.wrap(list), 1), label != nil, do: {step, label}

    all = listed ++ paused

    cond do
      step = Enum.find_value(all, fn {step, _label} -> step > max && step end) ->
        {:error, "step #{step} has a label, and the slide has #{max} steps"}

      step = all |> Enum.map(&elem(&1, 0)) |> duplicate() ->
        {:error,
         "step #{step} has two labels. Give it a label in the labels option or in a pause, and not in both"}

      true ->
        {:ok, Map.new(all)}
    end
  end

  defp duplicate(steps) do
    steps
    |> Enum.frequencies()
    |> Enum.find_value(fn {step, count} -> count > 1 && step end)
  end

  # The handout option can name a step only after the maximum is known. A step
  # that the slide does not have is an error, as it is for an element.
  defp handout(nil, _max), do: {:ok, []}
  defp handout(handout, max), do: Expresso.Handout.pages(handout, max)

  # The implicit specification of the auto_reveal option. It goes on each
  # element at the level of the slide that has no at option. A pause has no at
  # field, so the third clause does not match it. A footnote and a spacer
  # keep nil, because neither has visible content of its own on the slide. A
  # note with no at option is a note for each step.

  defp auto_reveal(elements, auto, spec \\ Overlay.implicit_next())

  defp auto_reveal(elements, true, spec) do
    Enum.map(elements, fn
      %Expresso.Element.Footnote{} = footnote -> footnote
      %Expresso.Element.Spacer{} = spacer -> spacer
      %Note{} = note -> note
      %{at: nil} = element -> %{element | at: spec}
      element -> element
    end)
  end

  defp auto_reveal(elements, _auto_reveal, _spec), do: elements

  # The counter walk at the level of the slide

  defp resolve([], counter, _rule4), do: {[], counter}

  defp resolve([%Pause{} | rest], counter, rule4), do: resolve(rest, counter + 1, rule4)

  defp resolve([element | rest], counter, rule4) do
    {element, counter} = resolve_element(element, counter, rule4)
    {rest, counter} = resolve(rest, counter, rule4)
    {[element | rest], counter}
  end

  # The counter walk inside an element

  defp resolve_element(%Pause{} = pause, counter, _rule4), do: {pause, counter}

  # A note has only step numbers, and it takes no step from the counter.
  defp resolve_element(%Note{} = note, counter, _rule4), do: {note, counter}

  # Rule 4: a `reveal` element with the implicit specification of
  # `auto_reveal` takes the value of the counter, and it takes no step of its
  # own. The rule applies at the level of the slide only.
  defp resolve_element(element, counter, rule4) do
    entry = counter
    spec = at(element)
    shared = rule4 and shares?(element, spec)

    {at, counter} =
      if shared,
        do: {elem(Overlay.resolve_next(spec, counter), 0), counter},
        else: resolve_spec(spec, counter)

    {on, counter} =
      Enum.map_reduce(on(element), counter, fn %On{} = on, counter ->
        {at, counter} = resolve_spec(on.at, counter)
        {%On{on | at: at}, counter}
      end)

    {focus, children, counter, frames_from} =
      resolve_inside(element, spec, entry, counter, shared)

    element = element |> put(at, on, children) |> put_focus(focus)

    {element, counter} =
      case frames(element) do
        [] ->
          {element, counter}

        _frames ->
          {first, last} = frames_from
          {element, last} = resolve_frames(element, first, last)
          if absolute?(spec), do: {element, counter}, else: {element, last}
      end

    {element, if(shared and counter == entry, do: counter + 1, else: counter)}
  end

  defp shares?(element, %Overlay{implicit: true}), do: revealing?(element)
  defp shares?(_element, _spec), do: false

  # An element with the `reveal` option set: true, a list that is not empty, or
  # an atom.
  defp revealing?(element), do: Map.get(element, :reveal) not in [nil, false, []]

  # The lead step, the groups of the highlight option and the children of an
  # element. They read a local counter that starts at the first step of an
  # element with an absolute specification, and the counter of the slide does
  # not change. Otherwise they read the counter of the slide. The last value
  # goes to the frames of a chart, with the entry value of the counter.
  defp resolve_inside(element, spec, entry, counter, shared) do
    if absolute?(spec) do
      first = Overlay.first_step(spec)
      {focus, children, local} = resolve_steps(element, first, false)
      {focus, children, counter, {first, local}}
    else
      own = spec != nil and not shared
      {focus, children, counter} = resolve_steps(element, counter, own)
      {focus, children, counter, {entry, counter}}
    end
  end

  # An element with a relative specification that takes a step of its own
  # (`own`) shows at its lead step, so the lead step adds nothing to the
  # counter.
  defp resolve_steps(element, counter, own) do
    counter = if own, do: counter, else: counter + lead(element)
    {focus, counter} = Enum.map_reduce(focus(element), counter, &resolve_element(&1, &2, false))
    {element, counter} = groups(element, counter)

    {children, counter} =
      Enum.map_reduce(reveal(element), counter, &resolve_element(&1, &2, false))

    {focus, children, counter}
  end

  # The groups of the reveal option of a tree. Each group of nodes takes one
  # step from the counter, and the nodes of a group get that step.
  # `Expresso.Element.Hierarchy.Steps` gives the rules.
  defp groups(%Hierarchy{} = tree, counter), do: Steps.groups(tree, counter)
  defp groups(element, counter), do: {element, counter}

  # The frames of a chart. The first frame shows at the steps of the series,
  # and each later frame takes the next value of the counter. When nothing of
  # the chart took a step, the first frame takes one, so the second frame does
  # not show at the first step of the chart. The frames of a chart with an
  # absolute specification read a counter that starts at the first step of
  # the chart, as the children of such an element do, and the counter of the
  # slide does not change.
  defp resolve_frames(element, entry, counter) do
    counter = if counter == entry, do: counter + 1, else: counter
    [first | rest] = frames(element)

    {rest, counter} =
      Enum.map_reduce(rest, counter, fn frame, counter ->
        {at, counter} = Overlay.resolve_next(Overlay.from_next(), counter)
        {%{frame | at: at}, counter}
      end)

    {%{element | timeline: [first | rest]}, counter}
  end

  defp frames(element), do: Map.get(element, :timeline) || []

  # The groups of the highlight option of a chart. Each group takes one step
  # from the counter, after the steps of the at option, of the on entities and
  # of the whole_first option of the chart, and before the series.
  defp focus(element), do: Map.get(element, :focus) || []

  defp put_focus(element, focus) do
    if Map.has_key?(element, :focus), do: %{element | focus: focus}, else: element
  end

  # The steps that an element takes before its children, as a pause does.
  defp lead(%Code{} = code), do: Code.lead(code)
  defp lead(%Chart{} = chart), do: Chart.lead(chart)
  defp lead(%Hierarchy{whole_first: true}), do: 1
  defp lead(_element), do: 0

  # The implicit specification of the reveal option. It goes on each child of
  # the element that has no at option. The header of a table is the first
  # child, and it keeps nil.

  defp reveal(%{reveal: true} = element) do
    children = children(element)

    {header, rest} =
      if Map.get(element, :header) == true, do: Enum.split(children, 1), else: {[], children}

    header ++ auto_reveal(rest, true)
  end

  defp reveal(element), do: children(element)

  defp absolute?(nil), do: false
  defp absolute?(%Overlay{} = spec), do: not Overlay.relative?(spec)

  defp resolve_spec(nil, counter), do: {nil, counter}
  defp resolve_spec(%Overlay{} = spec, counter), do: Overlay.resolve_next(spec, counter)

  # The largest explicit step number of the elements

  defp max_step(elements) do
    elements
    |> Enum.flat_map(&specs/1)
    |> Enum.map(&Overlay.max_step/1)
    |> Enum.reject(&is_nil/1)
    |> Enum.max(fn -> nil end)
  end

  defp specs(%Pause{}), do: []

  # A note does not add a step to its slide.
  defp specs(%Note{}), do: []

  defp specs(element) do
    at = List.wrap(at(element))
    on = Enum.map(on(element), & &1.at)
    timeline = for %{at: %Overlay{} = at} <- frames(element), do: at
    focus = for %{at: %Overlay{} = at} <- focus(element), do: at
    at ++ on ++ timeline ++ focus ++ Enum.flat_map(children(element), &specs/1)
  end

  # The expansion into step numbers

  defp expand(elements, max) do
    elements
    |> Stream.map(&expand_element(&1, max))
    |> Result.collect()
  end

  defp expand_element(%Pause{} = pause, _max), do: {:ok, pause}

  defp expand_element(%Note{at: nil} = note, _max), do: {:ok, note}

  defp expand_element(%Note{at: at} = note, max) do
    case Overlay.max_step(at) do
      step when is_integer(step) and step > max ->
        {:error,
         "a note has the step #{step}, and the slide has #{max} steps. A note does not " <>
           "add a step to its slide"}

      _step ->
        at |> Overlay.steps(max) |> Result.map_ok(&%Note{note | steps: &1})
    end
  end

  defp expand_element(element, max) do
    with {:ok, steps} <- expand_spec(at(element), max),
         {:ok, on} <- expand_on(on(element), max),
         {:ok, focus} <- expand(focus(element), max),
         {:ok, children} <- expand(children(element), max),
         {:ok, element} <- expand_frames(element, max) do
      element = element |> put(at(element), on, dim(element, children)) |> put_focus(focus)
      {:ok, %{element | steps: steps}}
    end
  end

  # The steps of each frame after the first: from its first step to the step
  # before the next frame, or to the maximum. The first frame has no steps,
  # and it shows at each step at which no later frame shows.
  defp expand_frames(element, max) do
    case frames(element) do
      [] -> {:ok, element}
      [first | rest] -> frame_steps(element, first, rest, max)
    end
  end

  defp frame_steps(element, first, rest, max) do
    firsts = Enum.map(rest, &Overlay.first_step(&1.at))
    lasts = Enum.map(Enum.drop(firsts, 1), &(&1 - 1)) ++ [max]

    if Enum.any?(firsts, &(&1 > max)) do
      {:error, "the step #{Enum.max(firsts)} is more than the maximum step #{max}"}
    else
      rest =
        for {frame, from, to} <- Enum.zip([rest, firsts, lasts]),
            do: %{frame | steps: Enum.to_list(from..to//1)}

      {:ok, %{element | timeline: [first | rest]}}
    end
  end

  # The dim option. A child dims from the first step of a later child, which
  # is the smallest first step that is more than its own first step. The state
  # applies only at the steps of the child, so the child shows at each step of
  # its on entity. A child without steps never dims, and a later child does
  # not wait for it. The on entity goes after the on entities of the child.

  # A box of a tree is not inside the box of its parent, so the dim option of
  # a tree applies to each node, with the steps of its box.
  defp dim(%Hierarchy{dim: true}, children), do: Steps.dim(children)

  defp dim(%{dim: true}, children) do
    firsts = for %{steps: [first | _]} <- children, uniq: true, do: first

    Enum.map(children, fn
      %{steps: [first | _] = steps} = child ->
        case Enum.filter(firsts, &(&1 > first)) do
          [] -> child
          later -> dim_child(child, steps, Enum.min(later))
        end

      child ->
        child
    end)
  end

  defp dim(_element, children), do: children

  defp dim_child(child, steps, from) do
    case Enum.filter(steps, &(&1 >= from)) do
      [] ->
        child

      steps ->
        {:ok, at} = Overlay.new(steps)
        %{child | on: on(child) ++ [%On{at: at, state: :dim, steps: steps}]}
    end
  end

  defp expand_on(on, max) do
    on
    |> Stream.map(fn %On{} = on ->
      on.at |> expand_spec(max) |> Result.map_ok(&%On{on | steps: &1})
    end)
    |> Result.collect()
  end

  defp expand_spec(nil, _max), do: {:ok, nil}
  defp expand_spec(%Overlay{} = spec, max), do: Overlay.steps(spec, max)

  # The fields of an element

  defp at(element), do: Map.get(element, :at)
  defp on(element), do: Map.get(element, :on) || []
  defp children(element), do: Expresso.Element.Tree.children(element)

  defp put(element, at, on, children) do
    element = %{element | at: at, on: on}

    if Map.has_key?(element, :elements) do
      %{element | elements: children}
    else
      element
    end
  end
end
