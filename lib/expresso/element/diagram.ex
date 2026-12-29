defmodule Expresso.Element.Diagram do
  @moduledoc """
  Defines the element that shows an SVG file as a diagram

  The `src` option gives the path of the SVG file. As for an image, the path
  is relative to the working directory of the command or to the `root` option
  of the deck. The render function puts the SVG into the document as an
  element, and not as a data URI as `Expresso.Element.Image` does. Therefore
  the rules of the theme apply to the parts of the diagram, and a part can
  show at a step.

  A `part` entity names an element of the file by its `id`, and the `at`
  option and the `on` entities of the part give the steps. The parts are the
  children of the diagram. Therefore the transformer gives each part its
  steps, and the verifier makes sure that each part agrees with the diagram.
  The render function writes the overlay attributes of a part on the element
  of the file that has its `id`.

  The render function puts a part with an `on` entity, or with an effect that
  moves or grows it, into a wrapper. The wrapper is a `g` element with the
  class `diagram-part`, and it gets the overlay attributes. The theme moves,
  turns and outlines the wrapper, so the part keeps its own `transform`
  attribute, and a turn goes around the center of the part. A `g` element is
  valid only in an `svg`, a `g` or an `a` element. A part in a different
  parent, such as a `tspan`, gets the attributes itself, and it can then only
  fade, dim and change its color.

  The `width` option gives the width of the diagram, as the option of an image
  does. A percentage is relative to the width of the slide. A diagram without
  the option takes the width that the file gives.

  The `alt` option gives the text of the diagram for a screen reader. A
  diagram with an empty `alt` option, or with one that holds only spaces, is
  decorative, as an image with an empty `alt` is. The render function then
  writes `aria-hidden="true"`, and a screen reader skips the diagram.

  A graph without the `alt` option gets a list for a screen reader, from
  `Expresso.Element.Diagram.Outline`. `Expresso.Element.Diagram.Links` hides
  the SVG of the graph from the screen reader, apart from its links.

  The render function puts the file into the document as it is, with one
  change. The document holds one copy of the file for the present view, one
  for each page of the handout view and one in the menu. A browser resolves a
  reference such as `url(#fill)` to the first element of the document with
  that `id`. A `<style>` element applies to the whole document. Therefore
  `Expresso.SvgCopy.number/2` gives each copy its own ids, its own references
  and its own style rules. `Expresso.Copies` gives the number.

  A part with a `class` in a `text` element keeps its class next to the
  class `diagram-part`. The render function finds a part by its `id`
  attribute, so an id such as `step.1` or `a:b` works.

  A `.dot` or a `.gv` file is the source of a graph in the language of
  Graphviz. A `.d2` file is the source of a graph in the language of D2.
  `draw/1` runs the tool before the render, and it keeps the SVG and the
  names of the graph in the struct. `Expresso.Element.Diagram.Graphviz` and
  `Expresso.Element.Diagram.D2` give each element of the graph a name from the
  source, so a part names the element as the source names it. The `layout`
  option gives the layout engine of the tool. `docs/graph-diagrams.md` gives
  the plan.

  A `.mmd` file is the source of a diagram in the language of Mermaid, and
  `Expresso.Element.Diagram.Pele` draws it with Pele in Node. The `source`
  option gives the text of a diagram in the deck in place of a file, and the
  `lang` option names its language, such as `:mermaid`.
  `docs/mermaid-diagrams.md` gives the plan.

  `Expresso.Deck.render/1` writes the document with Floki, which writes each
  name of the SVG in lowercase. A browser reads `viewbox` as `viewBox` and
  `lineargradient` as `linearGradient` inside an `svg` element, so the
  diagram keeps its meaning.
  """

  use Expresso.Element

  alias Expresso.Element.Diagram.{Cache, Pele, Tool}

  @typedoc "The struct of a diagram"
  @type t :: %__MODULE__{}

  defstruct [
              :class,
              :src,
              :source,
              :lang,
              :width,
              :alt,
              :layout,
              :edges,
              :colors,
              :font,
              # The SVG and the names of a graph, from `draw/1`.
              :svg,
              :names,
              elements: [],
              __spark_metadata__: nil
            ] ++ Expresso.Overlay.fields()

  @doc """
  Replace each `move_to` of the parts of a deck with a move

  An `on` entity of a part can take `move_to`, the id of an element of the
  SVG file. This function reads the file of each diagram with such an entity,
  and `Expresso.Element.Diagram.Geometry.distance/3` gives the distance from
  the center of the part to the center of that element. The function puts the
  distance into `set` as `x` and `y`, in the units of the file, and the render
  writes it as for each other `set`. A change of the file then changes the
  move at the next render.

  `Expresso.Renderer` calls this function before the render. It raises for
  an id that the file does not have, and for an element with no shape.
  """
  @spec place(Expresso.Deck.t()) :: Expresso.Deck.t()
  def place(%Expresso.Deck{} = deck), do: Expresso.Element.Tree.map_deck(deck, &place_one/1)

  defp place_one(%__MODULE__{elements: parts} = diagram) do
    parts = Enum.map(parts, &Expresso.Element.Copy.moves/1)
    diagram = %__MODULE__{diagram | elements: parts}
    if Enum.any?(parts, &moves?/1), do: place_parts(diagram), else: diagram
  end

  defp place_one(element), do: element

  defp moves?(%Expresso.Element.Part{on: on}), do: Enum.any?(on, &(&1.move_to != nil))

  defp place_parts(%__MODULE__{src: src, elements: parts} = diagram) do
    tree = diagram |> parse() |> copies(parts)
    %__MODULE__{diagram | elements: Enum.map(parts, &place_part(&1, tree, src))}
  end

  defp place_part(%Expresso.Element.Part{id: id, on: on} = part, tree, src) do
    on =
      Enum.map(on, fn
        %Expresso.Element.On{move_to: nil} = entity ->
          entity

        %Expresso.Element.On{move_to: target, set: set} = entity ->
          case Expresso.Element.Diagram.Geometry.distance(tree, id, target) do
            {:ok, {x, y}} ->
              %Expresso.Element.On{entity | set: [x: pixels(x), y: pixels(y)] ++ (set || [])}

            {:error, message} ->
              raise ArgumentError, "the diagram \"#{src}\" #{message}"
          end
      end)

    %Expresso.Element.Part{part | on: on}
  end

  # A length of CSS in the units of the file. The theme moves a part in the
  # coordinates of its parent, and a pixel of CSS is one unit there.
  defp pixels(value) do
    rounded = Float.round(value, 2)
    if rounded == Float.round(rounded), do: "#{trunc(rounded)}px", else: "#{rounded}px"
  end

  @doc """
  Make the assigns of the render function from the struct

  The key `overlay` holds the attributes of the overlay contract, from
  `Expresso.Overlay.Render.attributes/1`, and, with the `alt` option, the
  role `img` and the name of the diagram. With an empty `alt` option, it holds
  `aria-hidden` in place of the role and the name. The key `svg` holds the
  SVG with the attributes of each part on its element. The function raises for
  a file that it cannot read, and for an `id` that the file does not hold. The
  message for an `id` names the id and the path.
  """
  @spec get_assigns(t()) :: map()
  @impl Expresso.Element
  def get_assigns(diagram) do
    %__MODULE__{width: width, alt: alt, colors: colors} = diagram
    diagram = draw_one(diagram)

    # A graph gets a list for a screen reader, and its SVG is then hidden from
    # the screen reader, apart from its links. With the `alt` option, the diagram
    # is one image with that name, or it is decorative, and it gets no list.
    outline =
      if tool(diagram) && alt == nil,
        do: Expresso.Element.Diagram.Outline.items(diagram.svg),
        else: []

    outline_name = if outline != [], do: outline_name(diagram.svg)

    %{
      svg: svg(diagram, outline_name),
      outline: outline,
      outline_name: outline_name,
      kind: kind(tool(diagram), colors),
      overlay: Expresso.Overlay.Render.attributes(diagram) ++ width(width) ++ alt(alt)
    }
  end

  # The name of the list: the title of the graph, or "Graph" without a title.
  defp outline_name(svg), do: Expresso.Element.Diagram.Outline.title(svg) || "Graph"

  # The classes of the diagram. A graph with the colors of the theme has the
  # class `diagram-graph` and a class for its tool, so the style sheet gives
  # it the colors of the theme.
  defp kind(nil, _colors), do: "diagram"
  defp kind(_tool, :tool), do: "diagram"

  defp kind(Expresso.Element.Diagram.Graphviz, _colors),
    do: "diagram diagram-graph diagram-graphviz"

  defp kind(Expresso.Element.Diagram.D2, _colors), do: "diagram diagram-graph diagram-d2"
  defp kind(Pele, _colors), do: "diagram diagram-graph diagram-pele"

  # A diagram with a text is one image for a screen reader, and the text of
  # the SVG is then not read. An empty text makes the diagram decorative, and a
  # screen reader skips it. The role `img` with an empty name is not valid.
  # Without the option, a screen reader reads the text of the SVG.
  defp alt(nil), do: []

  defp alt(alt) do
    if String.trim(alt) == "",
      do: [{"aria-hidden", "true"}],
      else: [{"role", "img"}, {"aria-label", alt}]
  end

  defp width(nil), do: []

  defp width(width) do
    [{"style", "--diagram-width: #{Expresso.Element.slide_length(width)}"}]
  end

  defp svg(%__MODULE__{elements: parts} = diagram, outline_name) do
    tree = diagram |> parse() |> hide(outline_name) |> copies(parts)

    parts
    |> Enum.reduce(tree, fn %Expresso.Element.Part{id: id} = part, tree ->
      if not has_id?(tree, id) do
        raise ArgumentError,
              "the diagram \"#{label(diagram)}\" has no element with the id \"#{id}\"" <>
                names(diagram)
      end

      mark(tree, id, part_attributes(part), nil)
    end)
    |> Floki.raw_html()
    |> Expresso.SvgCopy.number(Expresso.Copies.next())
  end

  # Put a copy of the element of the source of each copy after that element.
  # Each element of the copy gets a new id: the name of the copy for its root,
  # and the name of the copy, "-" and the old id for each child. A copy repeats
  # a term, so a screen reader does not read it, and the `Tab` key does not go to
  # a link in it. A source that the file does not have stops the render later,
  # with the message for an unknown id.
  defp copies(tree, parts) do
    Enum.reduce(parts, tree, fn
      %Expresso.Element.Part{copy_of: nil}, tree ->
        tree

      %Expresso.Element.Part{id: id, copy_of: source}, tree ->
        insert_copy(tree, source, id)
    end)
  end

  defp insert_copy(nodes, source, id) when is_list(nodes) do
    Enum.flat_map(nodes, fn
      {tag, attrs, children} = node when is_binary(tag) ->
        if List.keyfind(attrs, "id", 0) == {"id", source},
          do: [node, copy_node(node, id)],
          else: [{tag, attrs, insert_copy(children, source, id)}]

      node ->
        [node]
    end)
  end

  defp copy_node({tag, attrs, children}, id) do
    attrs = Enum.reject(attrs, fn {name, _value} -> name in ["id", "aria-hidden"] end)
    attrs = [{"id", id}, {"aria-hidden", "true"} | no_tab(tag, attrs)]
    {tag, attrs, Enum.map(children, &rename(&1, id))}
  end

  defp rename({tag, attrs, children}, prefix) when is_binary(tag) do
    attrs =
      Enum.map(attrs, fn
        {"id", id} -> {"id", "#{prefix}-#{id}"}
        attr -> attr
      end)

    {tag, no_tab(tag, attrs), Enum.map(children, &rename(&1, prefix))}
  end

  defp rename(node, _prefix), do: node

  defp no_tab("a", attrs), do: List.keystore(attrs, "tabindex", 0, {"tabindex", "-1"})
  defp no_tab(_tag, attrs), do: attrs

  # The list takes the place of the SVG for a screen reader, apart from the links
  # of the SVG. A diagram with no list has no name of a list.
  defp hide(tree, nil), do: tree
  defp hide(tree, name), do: Expresso.Element.Diagram.Links.hide(tree, name)

  # An SVG file from Graphviz, Inkscape or Illustrator starts with an XML
  # declaration and a DOCTYPE. Neither one is valid in an HTML document, so
  # the parse removes them.
  defp parse(diagram),
    do: diagram |> text() |> Floki.parse_fragment!() |> Enum.reject(&prolog?/1)

  # The author cannot read the names of a graph in its SVG, so the message
  # lists them.
  defp names(%__MODULE__{names: [_ | _] = names}),
    do: ". The graph has these names: " <> Enum.map_join(names, ", ", &~s("#{&1}"))

  defp names(_diagram), do: ""

  defp prolog?({:pi, "xml", _attrs}), do: true
  defp prolog?({:doctype, _name, _public, _system}), do: true
  defp prolog?(_node), do: false

  # Compare the attribute `id` exactly. A CSS selector such as `#step.1`
  # reads the id `step` and the class `1`.
  defp has_id?(nodes, id) when is_list(nodes), do: Enum.any?(nodes, &has_id?(&1, id))

  # Only an element has attributes. A processing instruction, such as the
  # `xpacket` of Illustrator in its metadata, is also a tuple of 3.
  defp has_id?({tag, attrs, children}, id) when is_binary(tag),
    do: List.keyfind(attrs, "id", 0) == {"id", id} or has_id?(children, id)

  defp has_id?(_node, _id), do: false

  # The overlay attributes of a part. A part with an `on` entity, or with an
  # effect that moves or grows it, goes into a wrapper with the class
  # `diagram-part`, so the theme can move it. The class has a prefix, so it
  # does not match a class of the file.
  defp part_attributes(%Expresso.Element.Part{el: nil, effect: effect} = part)
       when effect in [nil, :fade, :wipe, :blur] do
    {:attributes, Expresso.Overlay.Render.attributes(part)}
  end

  defp part_attributes(%Expresso.Element.Part{copy_of: copy_of} = part) do
    class = if copy_of, do: "diagram-part part-copy", else: "diagram-part"
    {:wrapper, [{"class", class} | Expresso.Overlay.Render.attributes(part)]}
  end

  # Put the attributes of a part on the element with its id. The wrapper is a
  # `g` element, and a `g` element is valid only in a container. Therefore an
  # element in a different parent, such as a `tspan` in a `text` element, gets
  # the attributes itself. It then can fade and dim, and it cannot move.
  defp mark(nodes, id, attributes, parent) when is_list(nodes) do
    Enum.map(nodes, &mark(&1, id, attributes, parent))
  end

  defp mark({tag, attrs, children}, id, attributes, parent) when is_binary(tag) do
    children = mark(children, id, attributes, tag)

    case {List.keyfind(attrs, "id", 0), attributes} do
      {{"id", ^id}, {:wrapper, wrapper}} when parent in ["svg", "g", "a"] ->
        {"g", wrapper, [{tag, attrs, children}]}

      {{"id", ^id}, {_kind, overlay}} ->
        {tag, merge(overlay, attrs), children}

      _other ->
        {tag, attrs, children}
    end
  end

  defp mark(node, _id, _attributes, _parent), do: node

  # Put the overlay attributes on an element. An HTML parser keeps the first
  # of two attributes with the same name, so a `class` and a `style` of the
  # element join the attribute of the overlay.
  defp merge(overlay, attrs) do
    {overlay, attrs} =
      Enum.map_reduce(overlay, attrs, fn {name, value}, attrs ->
        case List.keytake(attrs, name, 0) do
          {{"class", own}, attrs} -> {{"class", "#{value} #{own}"}, attrs}
          {{"style", own}, attrs} -> {{"style", "#{own}; #{value}"}, attrs}
          {_own, attrs} -> {{name, value}, attrs}
          nil -> {{name, value}, attrs}
        end
      end)

    overlay ++ attrs
  end

  @doc """
  Return the SVG of a diagram

  The SVG of a graph comes from `draw/1`, and the SVG of a file comes from the
  file. `Expresso.Morph` reads the SVG with this function too.
  """
  @spec text(t()) :: String.t()
  def text(%__MODULE__{svg: svg}) when is_binary(svg), do: svg

  def text(%__MODULE__{src: src} = diagram),
    do: if(tool(diagram), do: draw_one(diagram).svg, else: read(src))

  defp read(src), do: Expresso.DeckFile.read_text!(src, "diagram")

  @doc """
  Run the tool of each graph of a deck, and keep the SVG and the names

  `Expresso.Renderer` calls this function before `place/1`, so a render runs
  each tool one time. A diagram of an SVG file does not change. With the
  `edges` option `:follow`, the default, the function gives each edge without
  its own part the steps where both of its ends show.
  """
  @spec draw(Expresso.Deck.t()) :: Expresso.Deck.t()
  def draw(%Expresso.Deck{} = deck),
    do: Expresso.Element.Tree.map_deck(deck, &(&1 |> draw_one() |> follow()))

  # With `edges :follow`, an edge without its own part shows from the step
  # where both of its ends show. Each tool writes the ends of an edge into the
  # attributes `data-graph-from` and `data-graph-to`. An end without a part, or
  # with a part without steps, shows at each step. An edge with two such ends
  # shows at each step, so it needs no part.
  defp follow(%__MODULE__{svg: svg, edges: edges, elements: parts} = diagram)
       when is_binary(svg) and edges in [nil, :follow] do
    steps = Map.new(parts, &{&1.id, &1.steps})

    added =
      for {"g", attrs, _children} <-
            svg |> Floki.parse_fragment!() |> Floki.find("g[data-graph-from]"),
          attrs = Map.new(attrs),
          not Map.has_key?(steps, attrs["id"]),
          shown = both(steps[attrs["data-graph-from"]], steps[attrs["data-graph-to"]]),
          shown != nil,
          do: %Expresso.Element.Part{id: attrs["id"], steps: shown}

    %__MODULE__{diagram | elements: parts ++ added}
  end

  defp follow(element), do: element

  defp both(nil, steps), do: steps
  defp both(steps, nil), do: steps
  defp both(from, to), do: Enum.filter(from, &(&1 in to))

  defp draw_one(%__MODULE__{svg: nil, src: src, layout: layout} = diagram) do
    case tool(diagram) do
      nil ->
        diagram

      tool ->
        # The read records the source for the watch mode, and it stops the
        # render for a file that it cannot read.
        source = diagram.source || read(src)
        layout = layout || List.first(tool.layouts())
        font = font(diagram.font)

        # The watch mode keeps the SVG of each graph from one render to the
        # next. A new version of the tool, a different layout, a different
        # font or a change to the source gives a new key.
        key = {tool, Tool.identity(tool.tool(), label(diagram)), layout, font, source}
        {svg, names} = Cache.fetch(key, fn -> run(tool, diagram, source, layout, font) end)
        svg = if diagram.colors == :tool, do: svg, else: tool.theme(svg)
        %__MODULE__{diagram | svg: svg, names: names}
    end
  end

  defp draw_one(element), do: element

  # Pele reads the text of the source, so the source can come from the deck.
  # Graphviz and D2 read the file.
  defp run(Pele, diagram, source, _layout, font), do: Pele.draw!(source, label(diagram), font)
  defp run(tool, %__MODULE__{src: src}, _source, layout, font), do: tool.draw!(src, layout, font)

  # The name of a diagram in a message: the path of its file, or the language
  # of its source in the deck.
  defp label(%__MODULE__{src: src}) when is_binary(src), do: src
  defp label(%__MODULE__{lang: lang}), do: "#{lang} source"

  defp font(nil), do: Expresso.Element.Diagram.Font.builtin()
  defp font(dir), do: Expresso.Element.Diagram.Font.read!(dir)

  # The tool of a diagram: from the `lang` option of a source in the deck, or
  # from the extension of its file. An SVG file has no tool.
  defp tool(%__MODULE__{source: source, lang: :mermaid}) when is_binary(source), do: Pele
  defp tool(%__MODULE__{src: src}) when is_binary(src), do: tool_of(src)
  defp tool(_diagram), do: nil

  defp tool_of(src) do
    case src |> Path.extname() |> String.downcase() do
      ext when ext in [".dot", ".gv"] -> Expresso.Element.Diagram.Graphviz
      ".d2" -> Expresso.Element.Diagram.D2
      ".mmd" -> Pele
      _other -> nil
    end
  end

  @doc """
  Refuse a diagram without one source, the options of a graph for an SVG file,
  and a layout of a different tool

  A diagram takes the `src` argument or the `source` option, and not both. The
  `source` option needs the `lang` option, and a file takes no `lang` option,
  because its extension gives its language. The entity of the DSL and
  `Expresso.Builder` call this function.
  """
  @spec check(t()) :: {:ok, t()} | {:error, String.t()}
  def check(%__MODULE__{} = diagram) do
    with :ok <- one_source(diagram),
         {:ok, _diagram} <- options(diagram),
         :ok <- no_each(diagram),
         {:ok, parts} <- Expresso.Element.Copy.expand(diagram.elements) do
      {:ok, %__MODULE__{diagram | elements: parts}}
    end
  end

  defp no_each(%__MODULE__{elements: parts}) do
    case Enum.find(parts, &(&1.each != nil or &1.within != nil or &1.bare != nil)) do
      nil ->
        :ok

      part ->
        {:error,
         "the part #{inspect(part.id)} of a diagram has each, within or bare, and only a part of a " <>
           "formula takes them"}
    end
  end

  defp one_source(%__MODULE__{src: nil, source: nil}),
    do: {:error, "a diagram takes the path of a file, or the source option with the lang option"}

  defp one_source(%__MODULE__{src: src, source: source})
       when is_binary(src) and is_binary(source),
       do: {:error, "the diagram \"#{src}\" takes a file or the source option, and not both"}

  defp one_source(%__MODULE__{source: source, lang: nil}) when is_binary(source),
    do: {:error, "the source option of a diagram needs the lang option, such as lang: :mermaid"}

  defp one_source(%__MODULE__{src: src, lang: lang}) when is_binary(src) and lang != nil,
    do:
      {:error,
       "the lang option applies to the source option, so the diagram \"#{src}\" takes no " <>
         "lang option. The extension of the file gives its language"}

  defp one_source(_diagram), do: :ok

  defp options(%__MODULE__{layout: layout} = diagram) do
    tool = tool(diagram)
    label = label(diagram)
    given = Enum.find([:layout, :edges, :colors, :font], &(Map.fetch!(diagram, &1) != nil))

    cond do
      tool == nil and given != nil -> {:error, graph_option(given, label)}
      tool != nil and layout != nil -> layout(tool, layout, label, diagram)
      true -> {:ok, diagram}
    end
  end

  defp layout(tool, layout, label, diagram) do
    cond do
      tool.layouts() == [] ->
        {:error,
         "Pele draws the diagram \"#{label}\" with its one layout, so the diagram takes " <>
           "no layout option"}

      layout not in tool.layouts() ->
        {:error,
         "the layout of the diagram \"#{label}\" is one of " <>
           Enum.map_join(tool.layouts(), ", ", &inspect/1) <> ", and not #{inspect(layout)}"}

      true ->
        {:ok, diagram}
    end
  end

  defp graph_option(option, src),
    do:
      "the #{option} option applies to the source of a graph, such as a .dot, a .d2 or a " <>
        ".mmd file, so the diagram \"#{src}\" takes no #{option} option"

  @doc """
  Make the HTML of a diagram
  """
  @spec render(map()) :: Phoenix.HTML.safe()
  # The SVG comes from a file that the deck names, as the text of a text area
  # comes from the deck.
  # sobelow_skip ["XSS.Raw"]
  @impl Expresso.Element
  def render(assigns) do
    temple do
      div class: Expresso.Element.classes(@kind, assigns[:class]), rest!: @overlay do
        Phoenix.HTML.raw(@svg)

        if @outline != [] do
          ul class: "graph-list", aria_label: @outline_name do
            c(&outline/1, items: @outline)
          end
        end
      end
    end
  end

  defp item_text(%{label: label, edges: edges}), do: Enum.join([label | edges], ", ")

  # The items of the list of a graph: each node with the edges that leave it,
  # and each container with a list of its children.
  defp outline(assigns) do
    temple do
      for item <- @items do
        li do
          item_text(item)

          if item.children != [] do
            ul do
              c(&outline/1, items: item.children)
            end
          end
        end
      end
    end
  end
end
