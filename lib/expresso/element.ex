defmodule Expresso.Element do
  @moduledoc """
  Defines the behaviour of an element of a slide

  `use Expresso.Element` declares this behaviour, so the compiler gives a
  warning for an element module without `get_assigns/1` or `render/1`. It
  also imports Temple and `Expresso.Component` for the render function of the
  element. The module also holds the functions of the `class` option, which
  each element and each slide takes.
  """

  @doc """
  Make the assigns of the render function from the struct of an element

  The key `overlay` holds the attributes from
  `Expresso.Overlay.Render.attributes/1`. `assigns/1` adds the key `class`.
  """
  @callback get_assigns(element :: struct()) :: map()

  @doc """
  Make the HTML of an element from its assigns

  The root tag gets the attributes of `@overlay` with `rest!: @overlay`, and
  the classes of the element with `classes/2`.
  """
  @callback render(assigns :: map()) :: Phoenix.HTML.safe()

  @typedoc """
  The content that the auto morph compares for two elements of one kind.
  `Expresso.Morph` tells what each one is.
  """
  @type morph_content ::
          :text | :source | :file | :drawing | :svg | :shape | :language | :label

  @typedoc """
  A kind of element: its module, the class of its root tag, its name, and the
  content that the auto morph compares, or `nil` for a kind that the morph
  does not use. The heading of a slide comes from the template, so it has no
  module.
  """
  @type kind :: {module() | nil, String.t(), String.t(), morph_content() | nil}

  # A video has the class `embed` too, so it comes before the embed.
  @kinds [
    {nil, "slide-heading-container", "heading", :text},
    {Expresso.Element.TextBox, "text-box", "text-box", nil},
    {Expresso.Element.TextArea, "text-area", "text-area", :text},
    {Expresso.Element.Image, "image", "image", :source},
    {Expresso.Element.List, "list", "list", :text},
    {Expresso.Element.Table, "table", "table", :text},
    {Expresso.Element.Quotation, "quotation", "quotation", :text},
    {Expresso.Element.Code, "code", "code", :language},
    {Expresso.Element.Math, "math", "math", :text},
    {Expresso.Element.Diagram, "diagram", "diagram", :svg},
    {Expresso.Element.Video, "video", "video", :file},
    {Expresso.Element.Embed, "embed", "embed", :source},
    {Expresso.Element.Audio, "audio", "audio", :file},
    {Expresso.Element.QrCode, "qr-code", "qr-code", :drawing},
    {Expresso.Element.Shape, "shape", "shape", :shape},
    {Expresso.Element.Chart, "chart", "chart", :text},
    {Expresso.Element.Hierarchy, "tree", "tree", :text},
    {Expresso.Element.Callout, "callout", "callout", :text},
    {Expresso.Element.Toc, "toc", "toc", :text},
    {Expresso.Element.Stat, "stat", "stat", :label},
    {Expresso.Element.Icon, "icon", "icon", :drawing},
    {Expresso.Element.Columns, "columns", "columns", nil},
    {Expresso.Element.Column, "column", "column", nil},
    {Expresso.Element.Footnote, "footnote", "footnote", nil}
  ]

  @doc """
  Return each kind of element that the presenter script finds by the class
  of its root tag

  The script finds the kind of an element from the first kind in the list
  whose class the element has, and the layout check measures each kind.
  `Expresso.Presenter.Schema` writes the class and the name of each kind into
  `assets/src/schema.ts`. `Expresso.Morph` gives a signature to each element
  of a kind with a content. The list has no item of a list, no row of a table
  and no spacer, because each is a part of an element or shows nothing.
  """
  @spec kinds() :: [kind()]
  def kinds, do: @kinds

  defmacro __using__(_opts) do
    quote do
      import Temple
      import Expresso.Component

      @behaviour Expresso.Element
    end
  end

  @doc """
  Return the assigns of an element for its render function

  The function calls `get_assigns/1` of the module of the element, and it
  adds the `class` field of the element under the key `class`.
  """
  @spec assigns(struct()) :: map()
  def assigns(%module{} = element),
    do: element |> module.get_assigns() |> Map.put(:class, Map.get(element, :class))

  # A CSS class name: a letter, an underscore or a hyphen and a letter at the
  # start, then letters, digits, underscores and hyphens.
  @class_name ~r/\A-?[_a-zA-Z][_a-zA-Z0-9-]*\z/

  @class_error "a class option takes CSS class names with a space between them, such as \"dense wide\""

  @doc """
  Make sure that a `class` option holds CSS class names

  This function is the custom type of the option. The value is one name or
  more, with one space or more between two names, such as `"dense wide"`.
  The function returns the names with one space between two names.

      iex> Expresso.Element.class("dense  wide")
      {:ok, "dense wide"}

      iex> {:error, _message} = Expresso.Element.class("2col")
  """
  @spec class(term()) :: {:ok, String.t()} | {:error, String.t()}
  def class(value) when is_binary(value) do
    case String.split(value) do
      [] ->
        {:error, @class_error}

      names ->
        if Enum.all?(names, &Regex.match?(@class_name, &1)),
          do: {:ok, Enum.join(names, " ")},
          else: {:error, @class_error}
    end
  end

  def class(_value), do: {:error, @class_error}

  @doc """
  Join the class of the theme and the classes of the `class` option

      iex> Expresso.Element.classes("code", "dense")
      "code dense"

      iex> Expresso.Element.classes("code", nil)
      "code"
  """
  @spec classes(String.t(), String.t() | nil) :: String.t()
  def classes(base, nil), do: base
  def classes(base, extra), do: base <> " " <> extra

  @doc """
  Return the name of the entity of a module of an element, for an error

  The name is the last part of the module, with underscores. The module of
  the `tree` entity is `Expresso.Element.Hierarchy`, because
  `Expresso.Element.Tree` holds the walks over the elements.

      iex> Expresso.Element.name(Expresso.Element.TextBox)
      "text_box"

      iex> Expresso.Element.name(Expresso.Element.Hierarchy)
      "tree"
  """
  @spec name(module()) :: String.t()
  def name(Expresso.Element.Hierarchy), do: "tree"
  def name(module), do: module |> Module.split() |> List.last() |> Macro.underscore()

  # A percentage of the slide, and not of the container of the element. The pattern
  # takes each form of a CSS number: a sign, a decimal part and an exponent are
  # each optional, and a number such as `.5` has no whole part.
  @percentage ~r/\A\s*([+-]?(?:\d+(?:\.\d+)?|\.\d+)(?:[eE][+-]?\d+)?)\s*%\s*\z/

  @doc """
  Write a width in percent as a viewport unit

  A value that is one number and a percent sign becomes the same number in
  `vw`, and each other value comes back as it is. A slide takes the full width
  of the screen and of the page, so a percentage of the slide is a viewport
  unit. `Expresso.Element.Image` gives the reasons.

      iex> Expresso.Element.viewport_unit("60%")
      "60vw"
      iex> Expresso.Element.viewport_unit(".5%")
      ".5vw"
      iex> Expresso.Element.viewport_unit("calc(50% + 10px)")
      "calc(50% + 10px)"
  """
  @spec viewport_unit(String.t()) :: String.t()
  def viewport_unit(width) do
    case Regex.run(@percentage, width, capture: :all_but_first) do
      [number] -> number <> "vw"
      nil -> width
    end
  end

  # One number and the unit `px`, in each form of a CSS number.
  @pixels ~r/\A\s*([+-]?(?:\d+(?:\.\d+)?|\.\d+)(?:[eE][+-]?\d+)?)px\s*\z/

  @doc """
  Write a length in pixels as a length that follows the scale of the slide

  A value that is one number and `px` becomes that number of `--px`, and each
  other value comes back as it is. The style sheet sets `--px` to one pixel
  in a window of 1280 by 720 pixels or larger. In a smaller window, the text
  of a slide becomes smaller, and `--px` becomes smaller with it. With the
  deck option `scale :fit`, the two become larger in a larger window. A length
  of the deck in pixels thus keeps its size against the text of the slide.
  `docs/small-windows.md` gives the design.

      iex> Expresso.Element.slide_pixels("300px")
      "calc(300 * var(--px))"
      iex> Expresso.Element.slide_pixels("-.5px")
      "calc(-.5 * var(--px))"
      iex> Expresso.Element.slide_pixels("4rem")
      "4rem"
      iex> Expresso.Element.slide_pixels("calc(50% + 10px)")
      "calc(50% + 10px)"
  """
  @spec slide_pixels(String.t()) :: String.t()
  def slide_pixels(value) do
    case Regex.run(@pixels, value, capture: :all_but_first) do
      [number] -> "calc(#{number} * var(--px))"
      nil -> value
    end
  end

  # One number and a viewport unit that has a custom property in the style sheet.
  @viewport ~r/\A\s*([+-]?(?:\d+(?:\.\d+)?|\.\d+)(?:[eE][+-]?\d+)?)(vw|vh|svh)\s*\z/

  @doc """
  Write a length in a viewport unit as a part of the window of the slide

  A value that is one number and `vw`, `vh` or `svh` becomes that number of
  `--vw`, `--vh` or `--svh`, and each other value comes back as it is. The
  style sheet sets each property to one unit of its name. The speaker view
  shows the slide at the size of the present window, and there it sets each
  property to one percent of that size. A length of the deck is thus the same
  part of the slide in the two windows.

      iex> Expresso.Element.slide_viewport("60vw")
      "calc(60 * var(--vw))"
      iex> Expresso.Element.slide_viewport("-.5vh")
      "calc(-.5 * var(--vh))"
      iex> Expresso.Element.slide_viewport("4rem")
      "4rem"
      iex> Expresso.Element.slide_viewport("calc(50vw + 10px)")
      "calc(50vw + 10px)"
  """
  @spec slide_viewport(String.t()) :: String.t()
  def slide_viewport(value) do
    case Regex.run(@viewport, value, capture: :all_but_first) do
      [number, unit] -> "calc(#{number} * var(--#{unit}))"
      nil -> value
    end
  end

  @doc """
  Write a width of the deck as a width of the slide

  A percentage becomes a viewport unit, as `viewport_unit/1` tells. A length
  in a viewport unit is a part of the window of the slide, as
  `slide_viewport/1` tells. A length in pixels follows the scale of the slide,
  as `slide_pixels/1` tells.

      iex> Expresso.Element.slide_length("60%")
      "calc(60 * var(--vw))"
      iex> Expresso.Element.slide_length("900px")
      "calc(900 * var(--px))"
  """
  @spec slide_length(String.t()) :: String.t()
  def slide_length(width), do: width |> viewport_unit() |> slide_viewport() |> slide_pixels()

  @doc """
  Return the style attribute of the box of an embed or of a video

  The box takes the `width` option and the `aspect` option. An element
  without both gets no attribute.

      iex> Expresso.Element.box_style("60%", "4/3")
      [{"style", "--embed-width: calc(60 * var(--vw)); --embed-aspect: 4/3"}]
      iex> Expresso.Element.box_style(nil, nil)
      []
  """
  @spec box_style(String.t() | nil, String.t() | nil) :: [{String.t(), String.t()}]
  def box_style(width, aspect) do
    case [
           width && "--embed-width: #{slide_length(width)}",
           aspect && "--embed-aspect: #{aspect}"
         ]
         |> Enum.reject(&is_nil/1) do
      [] -> []
      style -> [{"style", Enum.join(style, "; ")}]
    end
  end
end
