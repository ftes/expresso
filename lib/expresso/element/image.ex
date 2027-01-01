defmodule Expresso.Element.Image do
  @moduledoc """
  Defines the element that shows an image

  The `src` option gives the path of the image file. The path is relative to
  the working directory of the command, or to the `root` option of the deck
  through `Expresso.PathTransformer`. `Expresso.Image` reads the file at
  render time and makes a data URI, so the document of the deck stays one file.

  With `external true`, the render keeps a copy of the file next to the
  document, and the `img` element holds the relative address of the copy.
  `Expresso.MediaFiles` gives the rules, and the `external` option of the
  deck gives the default. Such an `img` element also gets `loading="lazy"`,
  so the browser does not ask for each file when it loads the document. The
  presenter script asks for the files later: `assets/src/images.ts` gives the
  rules. The attribute comes first in the tag, because
  `Expresso.Export.eager/1` finds it there.

  The `alt` option gives the text of the image for a screen reader. An image
  with no `alt` option is decorative, and the render function then writes an
  empty `alt` attribute.

  The `width` option gives the width of the image as a CSS width. The render
  function writes the value into the custom property `--image-width` on the
  root tag, and the theme reads that property. An image with no `width` option
  takes its natural size, and the theme makes it smaller for a slide that is
  too small.

  Use a length, such as `"900px"`, or a percentage, such as `"60%"`. A
  percentage is a part of the slide's width.

  The render function writes a percentage as a part of the window, so `"60%"`
  becomes `calc(60 * var(--vw))`. CSS resolves a percentage against the
  container of the image, and that container takes the natural width of the
  image. Therefore a percentage in CSS makes an image smaller only, and `100%`
  changes nothing. A slide takes the full width of the screen and of the page,
  so a part of the window has the meaning that the user expects. The property
  `--vw` is `1vw`. In the speaker view, it is one percent of the width of the
  present window, so the image has the same part of the slide in the two
  windows.

  `Expresso.Element.viewport_unit/1` changes a value that is one number and a
  percent sign only. The number takes each form that CSS permits, so `"60%"`,
  `"33.5%"`, `".5%"`, `"+60%"` and `"6e1%"` each become a part of the window. A
  value such as `"calc(50% + 10px)"` holds a percentage inside a function, and
  it goes into the document as it is.
  """

  use Expresso.Element

  @typedoc "The struct of an image"
  @type t :: %__MODULE__{}

  defstruct [
              :class,
              :src,
              :alt,
              :width,
              :goto,
              :window,
              :window_title,
              :external,
              __spark_metadata__: nil
            ] ++ Expresso.Overlay.fields()

  @doc """
  Make the assigns of the render function from the struct

  The key `overlay` holds the attributes of the overlay contract, from
  `Expresso.Overlay.Render.attributes/1`, and the `style` attribute of the
  `width` option. The key `src` holds the data URI of the file, or the
  address of a copy of the file for an image with `external true`.
  `Expresso.Image.source!/2` raises for a file that it cannot read. The key
  `loading` holds `"lazy"` for an image with `external true`, and `nil` for a
  data URI, which writes no attribute. The key `goto` holds the link of the
  `goto` option, or `nil`.
  """
  @spec get_assigns(t()) :: map()
  @impl Expresso.Element
  def get_assigns(image) do
    %__MODULE__{src: src, alt: alt, width: width, goto: goto} = image

    external = image.external == true

    %{
      src: Expresso.Image.source!(src, external),
      loading: if(external, do: "lazy"),
      alt: alt || "",
      goto: goto,
      window: image.window,
      window_title: image.window_title,
      overlay: Expresso.Overlay.Render.attributes(image) ++ width(width)
    }
  end

  # A custom property inherits, so the property goes on the root tag and the
  # `img` element reads it. An `on` entity can then also set the property.
  defp width(nil), do: []
  defp width(width), do: [{"style", "--image-width: #{Expresso.Element.slide_length(width)}"}]

  @doc """
  Make the HTML of an image

  With the `goto` option, the image goes into a link. A screen reader then
  reads the `alt` text as the name of the link, so give such an image an `alt`
  option.
  """
  @spec render(map()) :: Phoenix.HTML.safe()
  @impl Expresso.Element
  def render(assigns) do
    temple do
      div class: Expresso.Element.classes("image", assigns[:class]), rest!: @overlay do
        Expresso.Element.Window.wrap(assigns[:window], assigns[:window_title], picture(assigns))
      end
    end
  end

  defp picture(assigns) do
    temple do
      if @goto do
        a class: "goto", href: Expresso.Goto.href(@goto), data_link: @goto.index do
          img loading: assigns[:loading], src: @src, alt: @alt
        end
      else
        img loading: assigns[:loading], src: @src, alt: @alt
      end
    end
  end
end
