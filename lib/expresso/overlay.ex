defmodule Expresso.Overlay do
  @moduledoc """
  Defines an overlay specification, which tells the compiler which steps show an
  element

  A specification is an Elixir term. `new/1` accepts each form and puts it
  into this struct. The struct holds one pair for each item of the term: the
  first step and the last step. In a pair, `:next` means the counter of the
  slide, and `:max` means the maximum step number of the slide. The
  transformer resolves both with `resolve_next/2` and `steps/2`.

  `docs/overlays.md` gives the forms and the rules.
  """

  alias Shoddy.Result

  @typedoc "The first step of a pair"
  @type first :: pos_integer() | :next

  @typedoc "The last step of a pair"
  @type last :: pos_integer() | :next | :max

  @typedoc "One item of a specification"
  @type pair :: {first(), last()}

  @typedoc "The struct of a specification"
  @type t :: %__MODULE__{pairs: [pair()], implicit: boolean()}

  defstruct pairs: [], implicit: false

  @doc """
  Return the overlay fields of an element struct

  Each element with the `at` option adds these fields to its own fields, as
  in `defstruct [:src] ++ Expresso.Overlay.fields()`. The fields are these:

  - `at`, `effect`, `speed`, `easing` and `morph` hold the overlay options of
    the DSL.
  - `steps` holds the step numbers that the transformer resolves from `at`.
  - `el` holds the identity that `Expresso.Overlay.Render.identify/1` writes.
  - `signature` holds the signature that `Expresso.Morph.sign/1` writes.
  - `on` holds the `on` entities. Its default is an empty list.

  The overlay code reads each field by name. A new overlay option needs its
  field in this list and its schema in `Expresso.Extension`.
  `test/expresso/overlay_fields_test.exs` makes sure that each entity and each
  struct agree on the options and on the fields.
  """
  @spec fields() :: [atom() | {:on, []}]
  def fields, do: [:at, :steps, :el, :effect, :speed, :morph, :easing, :signature, on: []]

  @forms """
  an integer, a range, :next, or a list of those and of from: items, \
  such as 3, 2..4, [2, 5..7], [from: 2], :next, [from: :next] or [2, from: 5]\
  """

  @doc """
  Make a specification from a term

  This function is the custom type of the `at` option and of the `on` entity.
  It accepts a struct, a positive integer, a range with a step of 1, `:next`,
  or a list of those and of `from:` items. A different term gives an error
  tuple. For a step below 1, the message tells that step numbers start at 1.
  For a term of no form, the message lists the forms.
  """
  @spec new(term()) :: {:ok, t()} | {:error, String.t()}
  def new(%__MODULE__{} = overlay), do: {:ok, overlay}
  def new([]), do: {:error, "an overlay specification cannot be an empty list"}

  def new(items) when is_list(items) do
    items
    |> Stream.map(&pair/1)
    |> Result.collect()
    |> Result.map_ok(&%__MODULE__{pairs: &1})
  end

  def new(term) do
    case pair(term) do
      {:ok, pair} -> {:ok, %__MODULE__{pairs: [pair]}}
      {:error, message} -> {:error, message}
    end
  end

  defp pair(step) when is_integer(step) and step >= 1, do: {:ok, {step, step}}
  defp pair(step) when is_integer(step), do: below_one(step)
  defp pair(:next), do: {:ok, {:next, :next}}
  defp pair({:from, step}) when is_integer(step) and step >= 1, do: {:ok, {step, :max}}
  defp pair({:from, step}) when is_integer(step), do: below_one(from: step)
  defp pair({:from, :next}), do: {:ok, {:next, :max}}

  defp pair(first..last//1 = range) when first >= 1 and first <= last do
    _ = range
    {:ok, {first, last}}
  end

  defp pair(first.._//1 = range) when first < 1, do: below_one(range)

  defp pair(first..last//step) do
    {:error,
     "the range #{first}..#{last}//#{step} is not valid in an overlay specification: " <>
       "a range goes up with a step of 1 from a step of 1 or more"}
  end

  defp pair(term) do
    {:error, "#{inspect(term)} is not an overlay specification: expected #{@forms}"}
  end

  # The author of a slide with a step 0 can write 0 for a good reason, so the
  # message tells how to show an element or a note at step 0. An `on` entity
  # also gets this message, and its steps are necessary. Thus the last sentence
  # names the elements and the notes only.
  defp below_one(term) do
    {:error,
     "#{inspect(term)} is not valid in an overlay specification: step numbers start at 1. " <>
       "To show an element or a note from the start, also at step 0, leave out the at option"}
  end

  @doc """
  Give the specification `[from: :next]`

  This specification shows an element from the current value of the counter to
  the maximum step number of the slide. The `auto_reveal` option of a slide
  gives it to each element of the slide that has no `at` option.
  """
  @spec from_next() :: t()
  def from_next, do: %__MODULE__{pairs: [{:next, :max}]}

  @doc """
  Return the specification `[from: :next]` with the mark `implicit`

  The `auto_reveal` option and the `reveal` option write this specification,
  and the author does not. `Expresso.Overlay.Expand.slide/2` reads the mark
  to find the first step of a slide, and it clears the mark afterward.
  """
  @spec implicit_next() :: t()
  def implicit_next, do: %__MODULE__{pairs: [{:next, :max}], implicit: true}

  @doc """
  Remove the mark `implicit` from a specification
  """
  @spec clear(t()) :: t()
  def clear(%__MODULE__{} = overlay), do: %__MODULE__{overlay | implicit: false}

  @doc """
  Tell whether a specification reads the counter

  A specification with a `:next` is relative, and `resolve_next/2` gives it a
  step from the counter. A specification without a `:next` is absolute, and it
  does not move the counter.
  """
  @spec relative?(t()) :: boolean()
  def relative?(%__MODULE__{pairs: pairs}), do: Enum.any?(pairs, &has_next?/1)

  @doc """
  Give the first step of a specification

  The function gives the smallest first step of the pairs. It ignores a pair
  that starts with `:next`, and it gives `nil` when each pair does. The
  `reveal` option of an element reads this step from an absolute
  specification. See `Expresso.Overlay.Expand`.
  """
  @spec first_step(t()) :: pos_integer() | nil
  def first_step(%__MODULE__{pairs: pairs}) do
    pairs
    |> Enum.map(fn {first, _last} -> first end)
    |> Enum.filter(&is_integer/1)
    |> Enum.min(fn -> nil end)
  end

  @doc """
  Replace each `:next` with the value of the counter

  Each `:next` in one specification takes the same value. The function
  increments the counter one time when the specification holds a `:next`, and
  it returns the counter unchanged otherwise. This is the rule of `+` in Beamer.
  """
  @spec resolve_next(t(), pos_integer()) :: {t(), pos_integer()}
  def resolve_next(%__MODULE__{pairs: pairs} = overlay, counter) do
    if relative?(overlay) do
      resolved =
        Enum.map(pairs, fn {first, last} -> {put(first, counter), put(last, counter)} end)

      {%__MODULE__{overlay | pairs: resolved}, counter + 1}
    else
      {overlay, counter}
    end
  end

  defp has_next?({first, last}), do: first == :next or last == :next
  defp put(:next, counter), do: counter
  defp put(bound, _counter), do: bound

  @doc """
  Give the largest explicit step number of a specification

  The function ignores `:max`, and it gives `nil` for a specification with no
  explicit step. Call `resolve_next/2` first, because a `:next` is not an
  explicit step.
  """
  @spec max_step(t()) :: pos_integer() | nil
  def max_step(%__MODULE__{pairs: pairs}) do
    pairs
    |> Enum.flat_map(fn {first, last} -> [first, last] end)
    |> Enum.filter(&is_integer/1)
    |> Enum.max(fn -> nil end)
  end

  @doc """
  Give the step numbers of a specification, with `max` as the maximum step

  The function replaces each `:max` with `max`, and it gives the steps in order
  with no repeat. It gives an error when a step is more than `max`, or when a
  specification holds a `:next`. Call `resolve_next/2` first.
  """
  @spec steps(t(), pos_integer()) :: {:ok, [pos_integer()]} | {:error, String.t()}
  def steps(%__MODULE__{pairs: pairs}, max) when is_integer(max) and max >= 1 do
    Enum.reduce_while(pairs, {:ok, []}, fn
      {first, last}, _acc when first == :next or last == :next ->
        {:halt, {:error, "the specification holds :next, and the counter did not resolve it"}}

      {first, last}, {:ok, acc} ->
        last = if last == :max, do: max, else: last

        cond do
          first > max ->
            {:halt, {:error, "the step #{first} is more than the maximum step #{max}"}}

          last > max ->
            {:halt, {:error, "the step #{last} is more than the maximum step #{max}"}}

          true ->
            {:cont, {:ok, acc ++ Enum.to_list(first..last//1)}}
        end
    end)
    |> case do
      {:ok, steps} -> {:ok, steps |> Enum.uniq() |> Enum.sort()}
      {:error, message} -> {:error, message}
    end
  end
end
