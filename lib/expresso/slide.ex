defmodule Expresso.Slide do
  @moduledoc """
  Holds one slide of a deck as a struct
  """

  @type t :: %__MODULE__{
          :name => String.t() | nil,
          :class => String.t() | nil,
          :heading => String.t() | nil,
          :sr_heading => boolean() | nil,
          :section => String.t() | nil,
          :template => module() | {:builtins, atom()} | nil,
          :notes => String.t() | nil,
          :meta => keyword() | nil,
          :steps => pos_integer() | nil,
          :labels => [String.t() | nil] | nil,
          :handout => Expresso.Handout.t() | nil,
          :auto_reveal => boolean() | nil,
          :reveal_with_slide => boolean() | nil,
          :hidden => boolean() | nil,
          :background => Expresso.Background.t() | :none | nil,
          :advance => pos_integer() | [pos_integer()] | false | nil,
          :time => pos_integer() | [pos_integer()] | nil,
          :transition => atom() | nil,
          :morph => :auto | :named | :off | nil,
          :effect => atom() | nil,
          :speed => atom() | pos_integer() | nil,
          :easing => atom() | nil,
          :metadata => map() | nil,
          :elements => list()
        }

  defstruct [
    :name,
    :class,
    :heading,
    :sr_heading,
    :section,
    :template,
    :notes,
    :meta,
    :steps,
    :labels,
    :handout,
    :auto_reveal,
    :reveal_with_slide,
    :hidden,
    :background,
    :advance,
    :time,
    :transition,
    :morph,
    :effect,
    :speed,
    :easing,
    :metadata,
    :elements,
    __spark_metadata__: nil
  ]

  @doc """
  Make the assigns of a slide template from a slide
  """
  @spec get_assigns(t()) :: %{name: String.t() | nil, metadata: map() | nil, elements: list()}
  def get_assigns(slide) do
    %__MODULE__{name: name, metadata: metadata, elements: elements} = slide
    %{name: name, metadata: metadata, elements: elements}
  end

  # The options of a slide that the metadata holds, for the templates, the
  # handout view and the renderer.
  @metadata_options [
    :class,
    :heading,
    :sr_heading,
    :template,
    :notes,
    :meta,
    :handout,
    :hidden,
    :background,
    :advance,
    :time,
    :transition,
    :morph,
    :effect,
    :speed,
    :easing
  ]

  @doc """
  Tell if a slide is hidden

  A hidden slide is not a part of the talk. `docs/hidden-slides.md` gives the
  rules.

      iex> Expresso.Slide.hidden?(%Expresso.Slide{metadata: %{hidden: true}})
      true
      iex> Expresso.Slide.hidden?(%Expresso.Slide{hidden: true})
      true
      iex> Expresso.Slide.hidden?(%Expresso.Slide{metadata: %{}})
      false
  """
  @spec hidden?(t()) :: boolean()
  def hidden?(%__MODULE__{hidden: true}), do: true
  def hidden?(%__MODULE__{metadata: %{hidden: true}}), do: true
  def hidden?(%__MODULE__{}), do: false

  @doc """
  Write the options of the DSL into the metadata of the slide

  The `slide` entity puts the `heading` option into the `heading` field, and
  the `notes` option into the `notes` field. The templates and the renderer
  read each from the metadata. The `meta` option holds the values of the
  user, and they stay under the key `:meta`, so a value cannot replace a key
  of Expresso. This function puts each option that is not `nil` into the
  metadata, and it gives the metadata an empty map when the field is `nil`.
  """
  @spec put_options_in_metadata(t()) :: t()
  def put_options_in_metadata(%__MODULE__{} = slide) do
    metadata =
      Enum.reduce(@metadata_options, slide.metadata || %{}, fn key, metadata ->
        Shoddy.Maps.put_present(metadata, key, Map.fetch!(slide, key))
      end)

    %__MODULE__{slide | metadata: metadata}
  end
end
