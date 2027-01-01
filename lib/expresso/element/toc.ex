defmodule Expresso.Element.Toc do
  @moduledoc """
  An element that shows a table of contents: one entry for each section of the deck

  A slide with the `section` option starts a section, and the section ends
  before the next slide with a `section` option. `Expresso.SectionTransformer`
  puts one `Expresso.Element.TocEntry` into the toc for each section, with a
  link to the first slide of the section. The entries are the children of the
  toc, so the `reveal` option gives each entry its own step. For the same
  reason, the `dim` option dims each entry when a later entry shows, as for
  the series of a chart.

  The section that holds the toc is the current section. Its entry takes the
  accent color. The `progress` option tells how the other entries look:

  | Value | The other entries |
  | --- | --- |
  | `:dim_rest` | Each other entry dims. This is the default. |
  | `:dim_earlier` | Each earlier entry dims. |
  | `:check_earlier` | Each earlier entry gets a check mark. |
  | `:strike_earlier` | A line goes through each earlier entry. |

  A toc on a slide before the first section has no current section, and each
  entry looks the same.
  """

  use Expresso.Element

  @typedoc "The struct of a table of contents"
  @type t :: %__MODULE__{}

  @progress [:dim_rest, :dim_earlier, :check_earlier, :strike_earlier]

  defstruct [
              :class,
              reveal: false,
              dim: false,
              progress: :dim_rest,
              landmark: true,
              elements: [],
              __spark_metadata__: nil
            ] ++ Expresso.Overlay.fields()

  @doc """
  Return the values of the `progress` option

      iex> Expresso.Element.Toc.progress_values()
      [:dim_rest, :dim_earlier, :check_earlier, :strike_earlier]
  """
  @spec progress_values() :: [atom()]
  def progress_values, do: @progress

  @doc """
  Make each toc of a slide a group, and not a landmark, for a copy of the slide

  The overview and the handout view show copies of more than one slide, or of
  more than one step of a slide. Each toc has the same name, and two landmarks
  of one view must not have the same role and the same name. The renderer calls
  the function for each page of the handout view and for the picture of a slide
  in the menu. The present view shows one slide, so its toc stays a landmark.

      iex> slide = %Expresso.Slide{elements: [%Expresso.Element.Toc{}]}
      iex> [toc] = Expresso.Element.Toc.copy(slide).elements
      iex> toc.landmark
      false
  """
  @spec copy(Expresso.Slide.t()) :: Expresso.Slide.t()
  def copy(%Expresso.Slide{} = slide) do
    elements =
      Expresso.Element.Tree.map(slide.elements, fn
        %__MODULE__{} = toc -> %{toc | landmark: false}
        element -> element
      end)

    %{slide | elements: elements}
  end

  @doc """
  Make the assigns of the render function from the struct

  The key `overlay` holds the attributes of the overlay contract, from
  `Expresso.Overlay.Render.attributes/1`. The key `entries` holds the
  entries, each with its own attributes. The key `landmark` tells if the toc
  is a landmark.
  """
  @spec get_assigns(t()) :: map()
  @impl Expresso.Element
  def get_assigns(%__MODULE__{} = toc) do
    %{
      progress: toc.progress |> Atom.to_string() |> String.replace("_", "-"),
      landmark: toc.landmark,
      entries: toc.elements || [],
      overlay: Expresso.Overlay.Render.attributes(toc)
    }
  end

  @doc """
  Make the HTML of a table of contents

  The toc is a `nav` with an ordered list. In a copy of a slide, it is a `div`
  with the role `group` and the same name, as `copy/1` tells. The entry of the
  current section has `aria-current="location"`, so a screen reader names it.
  Each entry is a link of the `goto` option to the first slide of its section.
  """
  @spec render(map()) :: Phoenix.HTML.safe()
  @impl Expresso.Element
  def render(assigns) do
    temple do
      if @landmark do
        nav class: Expresso.Element.classes("toc toc-#{@progress}", assigns[:class]),
            "aria-label": "Contents",
            rest!: @overlay do
          c(&list/1, entries: @entries)
        end
      else
        div class: Expresso.Element.classes("toc toc-#{@progress}", assigns[:class]),
            role: "group",
            "aria-label": "Contents",
            rest!: @overlay do
          c(&list/1, entries: @entries)
        end
      end
    end
  end

  defp list(assigns) do
    temple do
      ol class: "toc-list" do
        for entry <- @entries do
          li class: Expresso.Element.classes("toc-entry toc-#{entry.place}", entry.class),
             "aria-current": entry.place == :current && "location",
             rest!: Expresso.Overlay.Render.attributes(entry) do
            a class: "goto toc-link",
              href: Expresso.Goto.href(entry.goto),
              data_link: entry.goto.index do
              entry.text
            end
          end
        end
      end
    end
  end
end
