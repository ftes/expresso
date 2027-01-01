defmodule Expresso.Overlay.Render do
  @moduledoc """
  Writes the CSS contract of the overlays for the renderer

  `Expresso.Renderer` calls `identify/1`, `attributes/1` and `style/1`.

  `docs/overlays.md` gives the contract.
  """

  alias Expresso.Deck
  alias Expresso.Element.{Chart, Copy, Hierarchy, Math, On, Part, Pause, Tree}
  alias Expresso.Slide

  @doc """
  Give the maximum step number of a slide

  The transformer writes the number into `metadata.max_step`. A slide from the
  imperative API has no such key, and its maximum is 1.
  """
  @spec max_step(Slide.t()) :: pos_integer()
  def max_step(%Slide{metadata: metadata}), do: (metadata || %{})[:max_step] || 1

  @doc """
  Return the first step number of a slide

  The transformer writes `first_step: 0` into the metadata of a slide that
  opens with no child of `reveal`. Each other slide starts at step 1.
  `docs/reveal-first-step.md` gives the rules.
  """
  @spec first_step(Slide.t()) :: 0 | 1
  def first_step(%Slide{metadata: metadata}), do: (metadata || %{})[:first_step] || 1

  @doc """
  Return the steps of a slide, from its first step to its maximum step
  """
  @spec steps(Slide.t()) :: Range.t()
  def steps(%Slide{} = slide), do: first_step(slide)..max_step(slide)//1

  @doc """
  Write the identity of each element with an `on` entity

  The value goes into the `el` field of the element. It holds the number of
  the slide and the position of the element in the tree, such as `s2-e1`. The
  position counts each element of the slide in document order, and a parent
  comes before its children. Therefore the value is stable between two renders
  of the same deck. An element without an `on` entity keeps `nil`.

  The function also writes the effect of each element into its `effect`
  field. The effect is the nearest value of these: the `effect` field of the
  element, the field of the nearest parent with a value, the `:effect` key of
  the metadata of the slide, and the key of the metadata of the deck. The
  default is `:fade`. A list with `reveal true` and an effect therefore gives
  the effect to each item.

  The `speed` and `easing` fields follow the same rule. They have no default,
  and `nil` gives the time and the easing of the theme.
  """
  @spec identify(Deck.t()) :: Deck.t()
  def identify(%Deck{slides: slides, metadata: metadata} = deck) do
    defaults = %{effect: :fade, speed: nil, easing: nil}
    timing = nearest(defaults, metadata || %{})
    %Deck{deck | slides: Enum.map(slides, &identify_slide(&1, timing))}
  end

  # The keys that an element takes from the nearest parent, the slide or the
  # deck.
  @inherited [:effect, :speed, :easing]

  defp nearest(values, source) do
    Map.new(@inherited, fn key -> {key, Map.get(source, key) || values[key]} end)
  end

  defp identify_slide(%Slide{metadata: metadata} = slide, values) do
    prefix = "s#{metadata.slide_number}"

    {elements, _position} =
      identify_elements(Tree.children(slide), prefix, 1, nearest(values, metadata))

    %Slide{slide | elements: elements}
  end

  defp identify_elements(elements, prefix, position, values) do
    Enum.map_reduce(elements, position, fn
      %Pause{} = pause, position ->
        {pause, position}

      element, position ->
        values = nearest(values, element)
        el = if identity?(struct(element, values)), do: "#{prefix}-e#{position}"

        {children, position} =
          identify_elements(Tree.children(element), prefix, position + 1, values)

        {struct(element, [el: el, elements: children] ++ Map.to_list(values)), position}
    end)
  end

  # An element with an `on` entity has an identity. A chart whose marks move
  # also has one, because the rules of its frames and the clips of its bars
  # name it. So does a chart with the `highlight` option, because the rules of
  # its groups name it.
  defp identity?(%Chart{} = chart),
    do: on(chart) != [] or Chart.moves?(chart) or chart.focus != []

  # A tree with `reflow` or with frames moves its boxes, and a tree with the
  # `highlight` option dims its boxes. The rules of the moves and of the
  # groups name it.
  defp identity?(%Hierarchy{reflow: true}), do: true
  defp identity?(%Hierarchy{timeline: [_ | _]}), do: true
  defp identity?(%Hierarchy{focus: [_ | _]}), do: true

  defp identity?(element), do: on(element) != []

  @doc """
  Make the overlay attributes of one element

  An element with step numbers gets `data-on`, with a space between each
  number, and `data-effect` for an effect that is not `:fade`, such as
  `data-effect="fly-up"`. An element with an identity gets `data-el`. An
  element with either also gets `data-speed` and `data-easing` for a value
  that is not `nil`, such as `data-speed="slow"`, `data-speed="450"` and
  `data-easing="ease-out"`. An element with the `morph` option gets
  `data-morph-key`, and an element with a signature from
  `Expresso.Morph.sign/1` gets `data-morph-signature`. The function returns
  an empty list for an element without each of these values, and the render
  function of the element puts the list into its root tag.
  """
  @spec attributes(struct()) :: [{String.t(), String.t()}]
  def attributes(element) do
    on =
      case Map.get(element, :steps) do
        nil -> []
        steps -> [{"data-on", Enum.join(steps, " ")} | effect(Map.get(element, :effect))]
      end

    el =
      case Map.get(element, :el) do
        nil -> []
        el -> [{"data-el", el}]
      end

    morph =
      for {name, field} <- [{"data-morph-key", :morph}, {"data-morph-signature", :signature}],
          value = Map.get(element, field),
          value != nil,
          do: {name, value}

    case on ++ el do
      [] -> morph
      attributes -> attributes ++ timing(element) ++ morph
    end
  end

  # The speed and the easing of an element that animates. An element without
  # a value uses the time and the easing of its parent, as CSS inherits them.
  defp timing(element) do
    for key <- [:speed, :easing], value = Map.get(element, key), value != nil do
      {"data-#{key}", value(value)}
    end
  end

  defp value(value) when is_integer(value), do: Integer.to_string(value)
  defp value(value), do: value |> Atom.to_string() |> String.replace("_", "-")

  # The fade is the rule of the theme for each element with steps, so it needs
  # no attribute. The value uses hyphens, as the other values of the theme do.
  defp effect(effect) when effect in [nil, :fade], do: []

  defp effect(effect), do: [{"data-effect", value(effect)}]

  @doc """
  Make the generated style block of a deck

  The block has these parts:

  - One `@property` rule for each state of the deck. It registers the custom
    property as a number with the initial value 0.
  - One rule for each step number to the maximum step number of the deck. It
    shows each element with that number in its `data-on` attribute, and it
    sets `--shown: 1`. The theme reads that property for an effect. It also
    plays the `--enter-animation` of the effect, and the theme plays the
    `--exit-animation` of a hidden element.
  - One rule for each `on` entity, in document order. It sets the custom
    properties of the entity on the element, at each step of the entity. A
    `dim` value also sets `--dimmed`, which the theme reads for the dimmed
    colors.
  - The rules of the frames and of the `highlight` option of each chart, from
    `Expresso.Element.Chart.rules/1`. Each rule of a frame sets the custom
    properties of the frame at its steps, and each rule of a group dims the
    other series at the step of the group.
  - The rules of the moves of each tree with `reflow` and of the groups of
    its `highlight` option, from `Expresso.Element.Hierarchy.rules/1`.
  - One rule for each speed in milliseconds of the deck, such as
    `[data-speed="450"] { --speed: 450ms; }`. The theme gives the presets.

  Call `identify/1` first, because the third and the fourth parts read the
  fields that it writes.
  """
  @spec style(Deck.t()) :: String.t()
  def style(%Deck{slides: slides}) do
    ons = Enum.flat_map(slides, &ons/1)

    (properties(ons) ++
       reveals(slides) ++
       Enum.map(ons, &rule/1) ++ charts(slides) ++ trees(slides) ++ speeds(slides))
    |> Enum.join("\n")
  end

  # The rules of the frames of each chart. `Expresso.Element.Chart.rules/1`
  # writes them.
  defp charts(slides) do
    for slide <- slides,
        %Chart{} = chart <- Tree.descendants(slide.elements),
        rule <- Chart.rules(chart),
        do: rule
  end

  # The rules of the moves and of the groups of each tree.
  # `Expresso.Element.Hierarchy.rules/1` writes them.
  defp trees(slides) do
    for slide <- slides,
        %Hierarchy{} = tree <- Tree.descendants(slide.elements),
        rule <- Hierarchy.rules(tree),
        do: rule
  end

  # A speed in milliseconds has no preset in the theme, so the block gives it
  # its time. Only an element that animates writes `data-speed`.
  defp speeds(slides) do
    slides
    |> Enum.flat_map(&Tree.descendants(&1.elements))
    |> Enum.filter(&(Map.get(&1, :steps) != nil or Map.get(&1, :el) != nil))
    |> Enum.map(&Map.get(&1, :speed))
    |> Enum.filter(&is_integer/1)
    |> Enum.uniq()
    |> Enum.sort()
    |> Enum.map(&"[data-speed=\"#{&1}\"] { --speed: #{&1}ms; }")
  end

  defp properties(ons) do
    ons
    |> Enum.map(fn {_el, %On{state: state}, _scale} -> state end)
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
    |> Enum.map(fn state ->
      "@property --#{state} { syntax: \"<number>\"; inherits: false; initial-value: 0; }"
    end)
  end

  defp reveals(slides) do
    max = slides |> Enum.map(&max_step/1) |> Enum.max(fn -> 1 end)
    first = slides |> Enum.map(&first_step/1) |> Enum.min(fn -> 1 end)

    for step <- first..max//1 do
      "section[data-step=\"#{step}\"] [data-on~=\"#{step}\"] " <>
        "{ opacity: 1; visibility: visible; transition-delay: 0s; --shown: 1; " <>
        "animation-name: var(--enter-animation); }"
    end
  end

  defp rule({el, %On{steps: steps} = on, scale}) do
    selectors =
      Enum.map_join(steps, ", ", fn step ->
        "section[data-step=\"#{step}\"] [data-el=\"#{el}\"]"
      end)

    "#{selectors} { #{declarations(on, scale)} }"
  end

  # The state `dim`, or a `dim` key of `set`, also sets `--dimmed` to the same
  # value. The theme registers `--dimmed` as a number that inherits, so each
  # element inside a dimmed element is dimmed too, and the colors of its text
  # move to their dimmed colors. `--dim` does not inherit, so an element inside
  # with its own `on` entity would reset it.
  defp declarations(%On{state: state, set: set}, scale) do
    state = if state, do: [{state, 1}], else: []
    properties = state ++ (set || [])

    dimmed =
      case List.keyfind(properties, :dim, 0) do
        {:dim, value} -> [{:dimmed, value}]
        nil -> []
      end

    Enum.map_join(properties ++ dimmed, " ", fn {key, value} ->
      "--#{key}: #{css_value(value, scale)};"
    end)
  end

  # A value comes from the deck. The block is inside a `style` element, so the
  # function escapes `<`, and a value cannot close the element.
  #
  # A length in a viewport unit is a part of the window of the slide, as
  # `Expresso.Element.slide_viewport/1` tells.
  #
  # With `scale`, a length in pixels follows the scale of the slide, as
  # `Expresso.Element.slide_pixels/1` tells. A part and a copy of a diagram
  # have no `scale`: a pixel of such a part is a unit of its SVG file, and
  # the browser already draws the file at the scale of the slide. A part of
  # a formula is in the MathML of the slide, so its pixels are CSS pixels,
  # and they follow the scale as each other length of the deck does.
  defp css_value(value, scale) do
    value = value |> to_string() |> Expresso.Element.slide_viewport()
    value = if scale, do: Expresso.Element.slide_pixels(value), else: value
    String.replace(value, "<", "\\3c ")
  end

  # The on entities of a slide, each with the identity of its element and
  # the `scale` flag of its rule. The flag needs the parent of the element,
  # because a part of a formula and a part of a diagram are the same entity.

  defp ons(%Slide{elements: elements}) do
    for {element, parent} <- with_parents(elements, nil),
        %On{steps: steps} = on <- on(element),
        steps not in [nil, []],
        do: {Map.get(element, :el), on, scale?(element, parent)}
  end

  # Each element of a list and each element under it, in document order, each
  # with its parent. An element of the slide has the parent `nil`.
  defp with_parents(elements, parent) do
    Enum.flat_map(elements || [], fn element ->
      [{element, parent} | with_parents(Tree.children(element), element)]
    end)
  end

  defp scale?(element, parent), do: not part?(element) or is_struct(parent, Math)

  defp part?(element), do: is_struct(element, Part) or is_struct(element, Copy)

  defp on(element), do: Map.get(element, :on) || []
end
