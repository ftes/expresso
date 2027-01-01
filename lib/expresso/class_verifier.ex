defmodule Expresso.ClassVerifier do
  @moduledoc """
  Gives a warning for each `class` option with a name that the theme uses

  This Spark verifier runs one time for each deck module at compile time. A
  slide or an element with a class of the theme, such as `"sources"`, gets
  the rules that the theme has for a different part of the document. Its
  style then changes before the author writes a rule. The warning names the
  slide, the class and a free name. The deck still compiles.

  `Expresso.Theme.classes/0` returns the names of the theme. The verifier reads
  the `class` option only. The `class` attribute of a tag in a template is not
  this option, so a template can use a class of the theme.
  """

  use Spark.Dsl.Verifier

  alias Expresso.Element
  alias Expresso.Slide
  alias Expresso.Theme
  alias Spark.Dsl.{Entity, Verifier}

  @typedoc "A warning of the verifier, with the location of the option"
  @type warning :: {String.t(), :erl_anno.anno()} | String.t()

  @doc """
  Give a warning for each name of the theme in a `class` option of the deck
  """
  @impl Verifier
  @spec verify(map()) :: :ok | {:warn, [warning()]}
  def verify(dsl_state) do
    warnings = dsl_state |> Verifier.get_entities([:deck]) |> messages()

    if warnings == [], do: :ok, else: {:warn, warnings}
  end

  @doc """
  Return the warning of each name of the theme in a `class` option of the slides

  An option with more than one name of the theme gets a warning for each name.

      iex> slide = Expresso.Builder.slide("end", class: "dense sources")
      iex> Expresso.ClassVerifier.messages([slide])
      [~s(deck -> slide -> end: the slide has the class "sources", and the theme has ) <>
         ~s(rules for that class. Use a different name, such as "my-sources")]
  """
  @spec messages([Slide.t()]) :: [warning()]
  def messages(slides) do
    # The transform of a chart can make many series from one series, and each
    # one has the class. `Enum.uniq/1` then keeps one warning.
    slides |> Enum.flat_map(&slide(&1, Theme.classes())) |> Enum.uniq()
  end

  defp slide(slide, classes) do
    path = slide |> Expresso.Dsl.slide_path() |> Enum.join(" -> ")

    for {name, class, location} <- uses(slide, nil), class in classes do
      warning(
        "#{path}: the #{name} has the class #{inspect(class)}, and the theme has rules for " <>
          "that class. Use a different name, such as #{inspect("my-" <> class)}",
        location
      )
    end
  end

  defp warning(text, nil), do: text
  defp warning(text, location), do: {text, location}

  # Each class name of an element and of the elements under it, with the name
  # of the element and the location of the option. An element that a transform
  # makes, such as the series of a chart for its steps, has no location, so it
  # takes the location of its parent.
  defp uses(%module{} = element, parent) do
    location = location(element, &Entity.anno/1) || parent
    option = location(element, &Entity.property_anno(&1, :class)) || location
    names = element |> Map.get(:class) |> Kernel.||("") |> String.split()

    Enum.map(names, &{name(module), &1, option}) ++
      Enum.flat_map(children(element), &uses(&1, location))
  end

  # Spark writes a warning for a struct with no metadata, such as the groups of
  # lines of a code element, which no entity makes.
  defp location(%{__spark_metadata__: _metadata} = element, fun), do: fun.(element)
  defp location(_element, _fun), do: nil

  defp name(Slide), do: "slide"
  defp name(module), do: Element.name(module)

  # A chart with frames holds a copy of its first frame in `elements`, so the
  # walk reads the frames only. The nodes of a chart of flows are in `flows`.
  defp children(%{timeline: [_ | _] = frames} = chart), do: frames ++ flows(chart)
  defp children(element), do: Element.Tree.children(element) ++ flows(element)

  defp flows(element), do: Map.get(element, :flows) || []
end
