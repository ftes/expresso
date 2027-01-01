defmodule Expresso.Element.Diagram.Pele.Quadrant do
  @moduledoc """
  Makes the plan for a quadrant chart of Pele

  | Part | `data-id` | Name |
  | --- | --- | --- |
  | A quadrant | `1` | `quadrant-1`, as the source names it |
  | A point, with its label | `Charts` | `Charts`, its text |

  A quadrant chart has no edges. A quadrant and a point are nodes. Pele draws
  a point as a `circle`, so `Expresso.Element.Diagram.Pele.name/1` puts it
  into a group with its marks. Pele draws the label of each point with no
  `data-id` in the group `pele-point-labels`, in the order of the source.
  Therefore the label at the index `n` from 0 in that group gets the name of
  the point at that index of the model.

  The values of a point are its place on each axis, from 0 to 1, such as
  `Low effort to High effort: 0.3`.
  """

  @behaviour Expresso.Element.Diagram.Pele.Plan

  alias Expresso.Element.Diagram.Pele.Plan

  @impl Plan
  def plan(model) do
    points = model["points"] || []
    names = for point <- points, do: get_in(point, ["text", "text"])

    # Pele draws the last point first, and the first element of a name keeps
    # the marks. Therefore the last of two points with one text gives the value.
    x = axis(model["xAxisLeft"], model["xAxisRight"], "x")
    y = axis(model["yAxisBottom"], model["yAxisTop"], "y")

    values =
      for {name, point} <- Enum.zip(names, points), into: %{} do
        {name, "#{Plan.entry(x, point["x"])}, #{Plan.entry(y, point["y"])}"}
      end

    fn
      nil, classes, count ->
        if "pele-point-labels" in classes, do: {Enum.at(names, count), []}, else: {nil, []}

      data_id, classes, _count ->
        cond do
          "pele-quadrant" in classes -> {"quadrant-" <> data_id, Plan.node()}
          "pele-point" in classes -> {data_id, Plan.value(Plan.node(), values[data_id])}
          true -> {data_id, []}
        end
    end
  end

  # The name of an axis from the names of its two ends, or `default` for an
  # axis with no name.
  defp axis(from, to, default) do
    case for %{"text" => text} when text != "" <- [from, to], do: text do
      [] -> default
      ends -> Enum.join(ends, " to ")
    end
  end
end
