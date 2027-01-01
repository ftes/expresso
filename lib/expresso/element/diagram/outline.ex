defmodule Expresso.Element.Diagram.Outline do
  @moduledoc """
  Makes the list of a graph for a screen reader

  A screen reader reads the text of an SVG in the order of the file, and that
  order is not the order of the graph. Therefore the renderer writes a nested
  list of the graph next to the SVG. The style sheet makes the list invisible,
  as it makes the list of a `tree` invisible. The list holds each container
  with its nodes, and each node with the edges that leave it, such as "web,
  to api". The title of the graph is the name of the list.

  The tools mark each element of the graph for this module:

  | Attribute | Value |
  | --- | --- |
  | `data-graph-kind` | `node`, `container`, `edge` or `title` |
  | `data-graph-parent` | The `id` of the container that holds a node or a container |
  | `data-graph-from`, `data-graph-to` | The ends of an edge |
  | `data-graph-arrow` | The arrow of an edge: `->`, `<-`, `<->` or `--` |
  | `data-graph-label` | The label of a node or an edge, when the label is not inside its group |
  | `data-graph-value` | The values of a node, such as `40%` for a part of a pie. The list gives them after the label. |
  | `data-graph-text` | `all` for a container whose label also holds the text of the parts in it, such as a rule of a railroad diagram |

  The label of an element is the text that it shows, or its name when it
  shows no text. The label of a container does not hold the text of the parts
  in it, because each part has its own item.
  """

  @typedoc """
  An item of the list: its label with its values, the edges that leave it, and
  its children
  """
  @type item :: %{label: String.t(), edges: [String.t()], children: [item()]}

  @doc """
  Return the items of the list of a graph, from its SVG

  The items are in the order of the file. An SVG without a marked element
  returns an empty list.
  """
  @spec items(String.t()) :: [item()]
  def items(svg) do
    tree = Floki.parse_fragment!(svg)
    shapes = shapes(tree)
    edges = edges(tree, labels(shapes))

    ids = MapSet.new(shapes, & &1.id)
    tops = Enum.filter(shapes, &(&1.parent == nil or not MapSet.member?(ids, &1.parent)))
    Enum.map(tops, &item(&1, shapes, edges))
  end

  @doc """
  Return the name of each node, container and edge of a graph, by its `id`

  The name of a node or a container is its label, and the name of an edge has
  the labels of its two ends, such as "web to api".
  `Expresso.Element.Diagram.Links` gives the name to a link with no text.

      iex> svg = ~s(<svg><g id="a" data-graph-kind="node"><text>Web</text></g></svg>)
      iex> svg |> Floki.parse_fragment!() |> Expresso.Element.Diagram.Outline.names()
      %{"a" => "Web"}
  """
  @spec names([Floki.html_node()]) :: %{String.t() => String.t()}
  def names(tree) do
    labels = tree |> shapes() |> labels()

    for %{id: id, source: source, text: text} <- edges(tree, labels),
        into: labels,
        do: {id, "#{Map.get(labels, source, source)} #{text}"}
  end

  @doc """
  Return the text that an element of the SVG of a graph shows, on one line

  The text does not hold a `title`, or the text of a node, an edge or a
  container in the element.
  """
  @spec text(Floki.html_node()) :: String.t()
  def text(element), do: element |> own() |> shown()

  defp shapes(tree) do
    for {"g", attrs, _} = group <-
          Floki.find(tree, ~s(g[data-graph-kind="node"], g[data-graph-kind="container"])),
        attrs = Map.new(attrs),
        do: %{
          id: attrs["id"],
          parent: attrs["data-graph-parent"],
          label: attrs["data-graph-label"] || label(group, attrs["id"]),
          value: attrs["data-graph-value"]
        }
  end

  defp labels(shapes), do: Map.new(shapes, &{&1.id, &1.label})

  defp edges(tree, labels) do
    for {"g", attrs, _} = group <- Floki.find(tree, ~s(g[data-graph-kind="edge"])),
        attrs = Map.new(attrs),
        do: edge(attrs, attrs["data-graph-label"] || shown(group), labels)
  end

  @doc """
  Return the title of a graph, from its SVG, or `nil` for a graph with no title

  The title is the text of the first element with the kind `title`.

      iex> svg = ~s(<svg><text data-graph-kind="title">Orders</text></svg>)
      iex> Expresso.Element.Diagram.Outline.title(svg)
      "Orders"
  """
  @spec title(String.t()) :: String.t() | nil
  def title(svg) do
    svg
    |> Floki.parse_fragment!()
    |> Floki.find(~s([data-graph-kind="title"]))
    |> Enum.map(&(&1 |> lines() |> one_line()))
    |> Enum.find(&(&1 != ""))
  end

  defp item(shape, shapes, edges) do
    %{
      label: [shape.label, shape.value] |> Enum.reject(&is_nil/1) |> Enum.join(", "),
      edges: for(edge <- edges, edge.source == shape.id, do: edge.text),
      children: for(child <- shapes, child.parent == shape.id, do: item(child, shapes, edges))
    }
  end

  # The text of an edge, under the node that it leaves. An edge with `<-`
  # leaves its second end, and an edge with no direction goes with its first.
  defp edge(attrs, label, labels) do
    {from, to} = {attrs["data-graph-from"], attrs["data-graph-to"]}

    {source, word, target} =
      case attrs["data-graph-arrow"] do
        "->" -> {from, "to", to}
        "<-" -> {to, "to", from}
        _both -> {from, "with", to}
      end

    text = "#{word} #{Map.get(labels, target, target)}"
    text = if label == "", do: text, else: "#{text} (#{label})"
    %{id: attrs["id"], source: source, text: text}
  end

  # A group without the groups of the parts in it. Pele puts the tasks of a user
  # journey into the group of their section. A second part with the same name
  # has a `data-id` and no marks.
  defp own({tag, attrs, children} = group) do
    if {"data-graph-text", "all"} in attrs,
      do: group,
      else: {tag, attrs, Floki.filter_out(children, "g[data-graph-kind], g[data-id]")}
  end

  defp label(group, id) do
    case text(group) do
      "" -> id
      text -> text
    end
  end

  # The text of the `text` elements of a group, with no `title`. A `tspan`
  # with an `x` starts a new line, such as a long label that Pele wraps, so a
  # space goes before it.
  defp shown(group) do
    group
    |> Floki.find("text")
    |> Enum.map_join(" ", &lines/1)
    |> one_line()
  end

  defp one_line(text), do: text |> String.split() |> Enum.join(" ")

  defp lines({_tag, _attrs, children}), do: Enum.map_join(children, &line/1)

  defp line({"tspan", attrs, _children} = tspan) do
    if List.keymember?(attrs, "x", 0), do: " " <> Floki.text(tspan), else: Floki.text(tspan)
  end

  defp line(node), do: Floki.text([node])
end
