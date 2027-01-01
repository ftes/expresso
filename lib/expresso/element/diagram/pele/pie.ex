defmodule Expresso.Element.Diagram.Pele.Pie do
  @moduledoc """
  Makes the plan for a pie chart of Pele

  | Part | `data-id` | Name |
  | --- | --- | --- |
  | A slice, with its item of the legend | `Slides` | `Slides`, its label |

  A pie has no edges. Each slice is a node, and its item of the legend gets
  the same name. Therefore a part of a slice shows its item of the legend too.
  Pele draws a slice as a `path`, so `Expresso.Element.Diagram.Pele.name/1`
  puts it into a group with its marks.

  The value of a part is its percentage, which Pele writes in a different group.
  With `showData`, the number of the source comes after it, such as `40% (40)`.
  Pele draws no slice for a part below 1%. The item of the legend then has the
  marks, and its value is `less than 1%`.
  """

  @behaviour Expresso.Element.Diagram.Pele.Plan

  alias Expresso.Element.Chart.Plot
  alias Expresso.Element.Diagram.Pele.Plan

  @impl Plan
  def plan(model) do
    sections = model["sections"] || %{}
    total = sections |> Map.values() |> Enum.sum()

    # Each slice is before the legend in the SVG, and only the first element of
    # a name keeps the marks.
    fn data_id, _classes ->
      value = value(sections[data_id], total, model["showData"])
      {data_id, Plan.node() |> Plan.label(data_id) |> Plan.value(value)}
    end
  end

  defp value(nil, _total, _data?), do: nil
  defp value(number, total, true), do: "#{percent(number, total)} (#{Plot.label(number)})"
  defp value(number, total, _data?), do: percent(number, total)

  defp percent(number, _total) when number == 0, do: "0%"
  defp percent(number, total) when number / total * 100 < 1, do: "less than 1%"
  defp percent(number, total), do: "#{round(number / total * 100)}%"
end
