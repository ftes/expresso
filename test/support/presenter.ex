defmodule Expresso.Test.Presenter do
  @moduledoc """
  Makes programs and states for the tests of the presenter model
  """

  import ExUnit.Assertions

  alias Expresso.Builder
  alias Expresso.Presenter.{Definition, Interpreter, Program}

  @doc """
  Return the program of a deck from the number of steps and the kind of each slide

  The function makes the program from `Expresso.Presenter.Definition.presenter/0`.
  `options` holds more options of the deck, such as `loop: true`. A count
  `{0, last}` makes a slide with the steps 0 to `last`: a list with the option
  `reveal`.
  """
  @spec program([pos_integer() | {0, pos_integer()}], [atom()], keyword()) :: Program.t()
  def program(counts, kinds \\ [], options \\ []) do
    counts
    |> Enum.with_index(1)
    |> Enum.map(fn {steps, number} ->
      transition = for kind <- [Enum.at(kinds, number - 1)], kind, do: {:transition, kind}
      Builder.slide("slide #{number}", slide_steps(steps) ++ transition)
    end)
    |> Builder.deck([name: "deck"] ++ options)
    |> then(&Program.compile(Definition.presenter(), &1))
  end

  defp slide_steps({0, last}) do
    items = for n <- 1..last, do: Builder.item("Item #{n}")
    [elements: [Builder.list(reveal: true, elements: items)]]
  end

  defp slide_steps(steps), do: [steps: steps]

  @doc "Return the state at a slide and a step, with no black screen and no digits"
  @spec at(Program.t(), pos_integer(), non_neg_integer(), atom()) :: Interpreter.state()
  def at(program, slide, step, view \\ :present) do
    index =
      Enum.find_index(Tuple.to_list(program.steps), &(&1 == {slide, step})) ||
        flunk("the deck has no step #{slide}.#{step}")

    Interpreter.initial(program, %{index: index, view: view})
  end

  @doc "Return the state after one event"
  @spec run(Program.t(), Interpreter.state(), Interpreter.event()) :: Interpreter.state()
  def run(program, state, event) do
    {state, _effects} = Interpreter.run(program, state, event)
    state
  end

  @doc "Return the state after each key, in sequence"
  @spec keys(Program.t(), Interpreter.state(), [String.t()]) :: Interpreter.state()
  def keys(program, state, keys), do: Enum.reduce(keys, state, &run(program, &2, {:key, &1}))

  @doc "Return the slide and the step of a state"
  @spec where(Program.t(), Interpreter.state()) :: {pos_integer(), non_neg_integer()}
  def where(program, state), do: Interpreter.entry(program, state) || flunk("no entry")
end
