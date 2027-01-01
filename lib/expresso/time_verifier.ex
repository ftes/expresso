defmodule Expresso.TimeVerifier do
  @moduledoc """
  Gives a warning for a deck with planned times that are longer than the talk

  This Spark verifier runs one time for each deck module at compile time, after
  the transformers. The option `time` of a slide gives the planned time of each
  step, and the option `duration` of the deck gives the length of the talk. When
  the sum of the times is longer, `Expresso.Steps` makes each time shorter in
  proportion. The pace in the speaker view then does not use the times that the
  author wrote. A mistake in a time, such as `time 350_000` for
  `time 35_000`, gives no other sign. The deck still compiles.

  A deck with no `duration` gets no warning, because its times have no effect.
  """

  use Spark.Dsl.Verifier

  alias Expresso.Steps
  alias Spark.Dsl.Verifier

  @doc """
  Give a warning when the planned times are longer than the `duration` of the deck
  """
  @impl Verifier
  @spec verify(map()) :: :ok | {:warn, String.t()}
  def verify(dsl_state) do
    deck = Expresso.from_dsl_state(dsl_state)
    duration = Steps.duration(deck)
    planned = Steps.planned(deck)

    if duration != nil and planned > duration,
      do: {:warn, message(planned, duration)},
      else: :ok
  end

  defp message(planned, duration) do
    "the time options of the slides give #{planned} ms in total, and the duration option " <>
      "gives #{duration} ms. The pace in the speaker view makes each time shorter in " <>
      "proportion. Give shorter times or a longer duration. See docs/reference/time-option.md"
  end
end
