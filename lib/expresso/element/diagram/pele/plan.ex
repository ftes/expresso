defmodule Expresso.Element.Diagram.Pele.Plan do
  @moduledoc """
  Defines the plan for a diagram type of Pele, and holds the functions that each plan uses

  A plan takes the model of `parse()` and returns a function. That function
  takes the `data-id` and the classes of an element in the SVG, and it returns
  the name of the element and its marks for `Expresso.Element.Diagram.Outline`.
  `Expresso.Element.Diagram.Pele.name/1` puts the marks on the first element
  with each name. It puts only the `id` on each later element with that name.

  In some types, more than one part has the same `data-id`, such as two edges
  of an architecture diagram between the same services. The plan of such a
  type returns a function with three arguments, which `t:t/0` describes.

  A plan with three arguments also gets each node, edge, series and label
  that has no `data-id`, such as a line of a mindmap. The plan gets `nil` as
  the `data-id` of such an element. The classes `pele-node`, `pele-edge`,
  `pele-series` and `pele-label` identify these four kinds. The count of such
  an element is the number of earlier elements that have its kind and no
  `data-id`, whatever other classes they have.

  A label is different: its count is the number of earlier labels in a group
  with the same classes. The plan also gets the classes of that group after
  the classes of the label, such as `pele-point-labels`. The plan returns the
  name `nil` for an element that keeps no name.

  `node/1`, `container/1` and `edges/1` make the marks. `label/2` and `value/2`
  add a text to the marks of a node for the list for a screen reader.
  """

  alias Expresso.Element.Chart.Plot

  @typedoc "The name of an element and its marks"
  @type part :: {String.t() | nil, [{String.t(), String.t()}]}

  @typedoc """
  The function of a plan: the `data-id` and the classes of an element give its
  part. A function with three arguments takes the number of earlier elements
  with the same `data-id` and the same classes too.
  """
  @type t ::
          (String.t(), [String.t()] -> part())
          | (String.t() | nil, [String.t()], non_neg_integer() -> part())

  @typedoc """
  An edge of a model: its key, which is its `data-id` in the SVG, its two ends,
  its arrow, its label, and the name that the source gives it, or `nil`
  """
  @type edge :: %{
          key: String.t(),
          from: String.t(),
          to: String.t(),
          arrow: String.t(),
          label: String.t() | nil,
          name: String.t() | nil
        }

  @doc "Make the function of a plan from the model of a diagram"
  @callback plan(model :: map()) :: t()

  @doc """
  The marks of a node, with its parent or `nil`

  The marks are `data-graph-kind="node"` and `data-graph-parent`.
  """
  @spec node(String.t() | nil) :: [{String.t(), String.t()}]
  def node(parent \\ nil), do: [{"data-graph-kind", "node"} | parent(parent)]

  @doc """
  The marks of a container, with its parent or `nil`

  The marks are `data-graph-kind="container"` and `data-graph-parent`.
  """
  @spec container(String.t() | nil) :: [{String.t(), String.t()}]
  def container(parent \\ nil), do: [{"data-graph-kind", "container"} | parent(parent)]

  defp parent(nil), do: []
  defp parent(parent), do: [{"data-graph-parent", parent}]

  @doc """
  Add the label of a node or an edge to its marks

  A mark is necessary for a label that is not inside the group of the element.
  A `nil` or an empty label adds no mark.

      iex> Expresso.Element.Diagram.Pele.Plan.label([], "reads")
      [{"data-graph-label", "reads"}]
  """
  @spec label([{String.t(), String.t()}], String.t() | nil) :: [{String.t(), String.t()}]
  def label(marks, text), do: marks ++ mark("data-graph-label", text)

  @doc """
  Add the values of a node to its marks, as one text

  The list for a screen reader gives the values after the label of the node. A
  `nil` or an empty text adds no mark.

      iex> Expresso.Element.Diagram.Pele.Plan.value([], "40%")
      [{"data-graph-value", "40%"}]
  """
  @spec value([{String.t(), String.t()}], String.t() | nil) :: [{String.t(), String.t()}]
  def value(marks, text), do: marks ++ mark("data-graph-value", text)

  defp mark(name, text) when is_binary(text) and text != "", do: [{name, text}]
  defp mark(_name, _text), do: []

  @doc """
  The text of one value with its name, such as a category of an XY chart

      iex> Expresso.Element.Diagram.Pele.Plan.entry("feb", 50.5)
      "feb: 50.5"
  """
  @spec entry(String.t(), number()) :: String.t()
  def entry(name, value), do: "#{name}: #{Plot.label(value)}"

  @doc """
  The name and the marks of each edge, by its key

  An edge without a name gets its two ends and its arrow, such as `web->api`.
  A second edge between the same ends gets `:2` after its name, as for
  Graphviz and D2.

      iex> edges = [
      ...>   %{key: "e0", from: "a", to: "b", arrow: "->", label: nil, name: nil},
      ...>   %{key: "e1", from: "a", to: "b", arrow: "->", label: "again", name: nil}
      ...> ]
      iex> Expresso.Element.Diagram.Pele.Plan.edges(edges)["e1"]
      {"a->b:2", [{"data-graph-kind", "edge"}, {"data-graph-from", "a"}, {"data-graph-to", "b"}, {"data-graph-arrow", "->"}, {"data-graph-label", "again"}]}
  """
  @spec edges([edge()]) :: %{String.t() => part()}
  def edges(edges) do
    {named, _counts} =
      Enum.map_reduce(edges, %{}, fn edge, counts ->
        {name, counts} = name(edge, counts)

        marks = [
          {"data-graph-kind", "edge"},
          {"data-graph-from", edge.from},
          {"data-graph-to", edge.to},
          {"data-graph-arrow", edge.arrow}
        ]

        {{edge.key, {name, label(marks, edge.label)}}, counts}
      end)

    Map.new(named)
  end

  defp name(%{name: name}, counts) when is_binary(name), do: {name, counts}

  defp name(edge, counts) do
    base = edge.from <> edge.arrow <> edge.to
    count = Map.get(counts, base, 0) + 1
    {if(count == 1, do: base, else: "#{base}:#{count}"), Map.put(counts, base, count)}
  end

  @doc """
  The name of each element of a list in order, with a prefix and a number from 1

      iex> Expresso.Element.Diagram.Pele.Plan.numbered(["i6", "i9"], "note")
      %{"i6" => "note1", "i9" => "note2"}
  """
  @spec numbered([String.t()], String.t()) :: %{String.t() => String.t()}
  def numbered(keys, prefix) do
    keys |> Enum.with_index(1) |> Map.new(fn {key, index} -> {key, "#{prefix}#{index}"} end)
  end

  @doc "The plan of a type with no plan: each element keeps its `data-id`, with no marks"
  @spec plain() :: t()
  def plain, do: fn data_id, _classes -> {data_id, []} end
end
