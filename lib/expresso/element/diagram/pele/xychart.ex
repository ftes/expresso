defmodule Expresso.Element.Diagram.Pele.Xychart do
  @moduledoc """
  Makes the plan for an XY chart of Pele

  | Part | `data-id` | Name |
  | --- | --- | --- |
  | A series with a title | `Shop` | Its title, such as `Shop` for `bar "Shop" [30, 60, 80]` |
  | A series without a title | none | Its type and its number among the series of that type, from 1, such as `line1` |

  An XY chart has no edges. Each series is a node. Pele gives a series with a
  title its title as its `data-id`, and it gives a series without a title no
  `data-id`. Pele draws each bar series, then each line series, each in the
  order of the source. The plan puts the series of the model without a title in
  the same order. The element without a `data-id` at the index `n`, from 0,
  then takes the name of the series at the index `n` in that order. The bars
  and the points of a series show with their series.

  The values of a series are the names of the axes, and then each category with
  its value, such as `Orders by Month, jan: 30, feb: 60`. The label of a series
  without a title is `Bars` or `Line`. The number of the series comes after it
  when the chart has more than one series of that type.
  """

  @behaviour Expresso.Element.Diagram.Pele.Plan

  alias Expresso.Element.Chart.Plot
  alias Expresso.Element.Diagram.Pele.Plan

  @impl Plan
  def plan(model) do
    plots = model["plots"] || []
    totals = Enum.frequencies_by(plots, & &1["type"])

    # Pele draws each bar series before each line series. The number of a
    # series counts only the series of its type, so the sort does not change it.
    {series, _counts} =
      plots
      |> Enum.sort_by(&(&1["type"] != "bar"))
      |> Enum.map_reduce(%{}, fn %{"type" => type} = plot, counts ->
        counts = Map.update(counts, type, 1, &(&1 + 1))
        {series(plot, counts[type], totals[type], model), counts}
      end)

    # Only the series without a title have no `data-id`. The first of two
    # series with one title keeps the marks.
    {untitled, titled} = Enum.split_with(series, & &1.untitled?)
    titled = titled |> Enum.reverse() |> Map.new(&{&1.name, &1.marks})

    fn
      nil, classes, count ->
        case Enum.at(untitled, count) do
          nil -> {nil, []}
          %{name: name, marks: marks} -> part(classes, name, marks)
        end

      data_id, classes, _count ->
        part(classes, data_id, Map.get(titled, data_id, Plan.node()))
    end
  end

  defp part(classes, name, marks),
    do: if("pele-series" in classes, do: {name, marks}, else: {name, []})

  defp series(%{"type" => type, "title" => title} = plot, number, total, model) do
    untitled? = title in [nil, ""]
    word = if type == "bar", do: "Bars", else: "Line"

    label =
      cond do
        not untitled? -> title
        total == 1 -> word
        true -> "#{word} #{number}"
      end

    %{
      name: if(untitled?, do: "#{type}#{number}", else: title),
      untitled?: untitled?,
      marks: Plan.node() |> Plan.label(label) |> Plan.value(values(plot, model))
    }
  end

  # The names of the axes, and then each category with its value. A series can
  # have fewer values than the axis has categories.
  defp values(plot, model) do
    labels = plot["pointLabels"] || []

    points =
      for {[category, value], index} <- Enum.with_index(plot["data"] || []), value != nil do
        entry = category |> category(model["xAxis"]) |> Plan.entry(value)
        label = Enum.at(labels, index)
        if label in [nil, ""], do: entry, else: "#{entry} (#{label})"
      end

    Enum.join(axes(model["xAxis"]["title"], model["yAxis"]["title"]) ++ points, ", ")
  end

  defp axes(x, y) when x in [nil, ""] and y in [nil, ""], do: []
  defp axes(x, y) when x in [nil, ""], do: [y]
  defp axes(x, y) when y in [nil, ""], do: ["by #{x}"]
  defp axes(x, y), do: ["#{y} by #{x}"]

  # Pele calculates each category of an axis with a range, such as
  # `4.666666666666666`. Six digits are enough for a listener.
  defp category(category, %{"type" => "linear"}) do
    case Float.parse(category) do
      {number, ""} when number != trunc(number) ->
        number |> :erlang.float_to_binary(scientific: 5) |> String.to_float() |> Plot.label()

      _other ->
        category
    end
  end

  defp category(category, _axis), do: category
end
