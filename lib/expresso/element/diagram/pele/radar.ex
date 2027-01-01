defmodule Expresso.Element.Diagram.Pele.Radar do
  @moduledoc """
  Makes the plan for a radar chart of Pele

  | Part | `data-id` | Name |
  | --- | --- | --- |
  | A curve, with its item of the legend | `x` | `x`, its name in the source |
  | The label of an axis | `a` | `axis-a`, `axis-` and the name of the axis |

  A radar chart has no edges. A curve and the label of an axis are nodes. The
  name of an axis has a prefix, because the source can give an axis and a
  curve the same name. Pele draws a curve as a `path`, so
  `Expresso.Element.Diagram.Pele.name/1` puts it into a group with its marks.
  The values of a curve are each axis with its value, such as `Speed: 4`.
  """

  @behaviour Expresso.Element.Diagram.Pele.Plan

  alias Expresso.Element.Diagram.Pele.Plan

  @impl Plan
  def plan(model) do
    axes = for axis <- model["axes"] || [], do: axis["label"]

    # The first of two curves with one name keeps the marks.
    curves =
      for curve <- Enum.reverse(model["curves"] || []), into: %{} do
        values =
          axes
          |> Enum.zip(curve["entries"])
          |> Enum.map(fn {axis, value} -> Plan.entry(axis, value) end)

        {curve["name"],
         Plan.node() |> Plan.label(curve["label"]) |> Plan.value(Enum.join(values, ", "))}
      end

    fn data_id, classes ->
      cond do
        "pele-curve" in classes -> {data_id, Map.get(curves, data_id, Plan.node())}
        "pele-axis-label" in classes -> {"axis-" <> data_id, Plan.node()}
        true -> {data_id, []}
      end
    end
  end
end
