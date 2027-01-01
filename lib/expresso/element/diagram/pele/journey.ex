defmodule Expresso.Element.Diagram.Pele.Journey do
  @moduledoc """
  Makes the plan for a user journey of Pele

  | Part | `data-id` | Name |
  | --- | --- | --- |
  | A section | `Before` | `Before` |
  | A task | `Write the deck` | `Write the deck`, its text |
  | An item of the legend of the actors | `Presenter` | `Presenter` |

  A user journey has no edges. A section is a container, and each task has
  its section as its parent. Pele draws the line of the scores as one path,
  and the face of each score with no `data-id`, so they show at each step.
  The values of a task are its score and its actors, such as
  `score 4, Presenter, Reviewer`.
  """

  @behaviour Expresso.Element.Diagram.Pele.Plan

  alias Expresso.Element.Chart.Plot
  alias Expresso.Element.Diagram.Pele.Plan

  @impl Plan
  def plan(model) do
    # The first of two tasks with one text keeps the marks.
    tasks =
      for task <- Enum.reverse(model["tasks"] || []), into: %{} do
        {task["task"], Plan.node(task["section"]) |> Plan.value(value(task))}
      end

    fn data_id, classes ->
      cond do
        "pele-section" in classes -> {data_id, Plan.container()}
        "pele-task" in classes -> {data_id, Map.get(tasks, data_id, Plan.node())}
        true -> {data_id, []}
      end
    end
  end

  # A score that is not a number is `null` in the model.
  defp value(task) do
    score = if task["score"], do: ["score #{Plot.label(task["score"])}"], else: []
    Enum.join(score ++ (task["people"] || []), ", ")
  end
end
