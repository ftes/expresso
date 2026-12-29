defmodule Expresso.Check.Document do
  @moduledoc """
  Holds the checks of `--check` that need no tool: they read the deck and its HTML

  `Expresso.Check` runs these checks at each level. A problem makes the exit
  status 1. A note tells of a choice that can be correct, such as an image with
  no `alt` text.
  """

  @typedoc "The problems and the notes of a check"
  @type result :: %{problems: [String.t()], notes: [String.t()]}

  # The number of the largest files that the note of the size names.
  @largest 3

  # A data URI of 1 KB or more in an attribute, and in a `url()` of a style
  # sheet. The first group is the media type, and the second is the data.
  @attribute ~r/ (?:src|href|xlink:href)="data:([^;,"]+)[^,"]*,([^"]{1024,})"/
  @url ~r/url\(\s*["']?data:([^;,"')]+)[^,"')]*,([^"')]{1024,})/

  @doc """
  Return a problem for each role of the theme of the deck under its minimum of contrast

  The problems are the warnings of `Expresso.ThemeVerifier.messages/1`. A
  built-in theme has no problem. Only a theme of 16 colors can have a problem.
  The notes are the warnings of `Expresso.ThemeVerifier.dim_messages/3`: a
  deck that does not dim can be correct, so they do not change the exit
  status.
  """
  @spec theme(Expresso.Deck.t()) :: result()
  def theme(deck) do
    metadata = deck.metadata || %{}
    theme = Map.get(metadata, :theme, :default)
    problems = theme |> Expresso.ThemeVerifier.messages() |> Enum.map(&("Theme: " <> &1))

    notes =
      theme
      |> Expresso.ThemeVerifier.dim_messages(
        metadata[:dim_contrast],
        metadata[:dim_graphic_opacity]
      )
      |> Enum.map(&("Theme: " <> &1))

    %{problems: problems, notes: notes}
  end

  @doc """
  Return a note for a deck whose notes of the speaker show with no Markdown

  The notes of a slide are Markdown, and MDEx makes their HTML.
  `Expresso.Notes.markdown?/0` tells if MDEx is available. A release with no
  MDEx shows the notes as plain text. A deck with no notes gets no note.
  """
  @spec notes(Expresso.Deck.t()) :: result()
  def notes(deck) do
    noted? = Enum.any?(deck.slides, &(Expresso.Notes.of_slide(&1) != []))

    notes =
      if noted? and not Expresso.Notes.markdown?() do
        [
          "The notes of the speaker show as plain text, because MDEx is not available. " <>
            "See docs/reference/note-element.md."
        ]
      else
        []
      end

    %{problems: [], notes: notes}
  end

  @doc """
  Return a note with the size of the document, and with the size and the type of its largest files

  A file is a data URI in a `src`, an `href` or an `xlink:href` attribute, or
  in a `url()` of a style sheet, such as a font of the theme.
  `Expresso.Assets` keeps one copy of each large file, so the note names each
  file one time.

      iex> Expresso.Check.Document.size(String.duplicate("a", 2_500_000))
      %{problems: [], notes: ["The document is 2.4 MB."]}
  """
  @spec size(String.t()) :: result()
  def size(html) do
    files =
      [@attribute, @url]
      |> Enum.flat_map(&Regex.scan(&1, html, capture: :all_but_first))
      |> Enum.map(fn [type, data] -> {type, div(byte_size(data) * 3, 4)} end)
      |> Enum.sort_by(&elem(&1, 1), :desc)
      |> Enum.take(@largest)

    note =
      case files do
        [] ->
          "The document is #{amount(byte_size(html))}."

        files ->
          names = Enum.map_join(files, ", ", fn {type, bytes} -> "#{type} #{amount(bytes)}" end)
          "The document is #{amount(byte_size(html))}. The largest files: #{names}."
      end

    %{problems: [], notes: [note]}
  end

  defp amount(bytes) when bytes >= 1_048_576,
    do: "#{:erlang.float_to_binary(bytes / 1_048_576, decimals: 1)} MB"

  defp amount(bytes), do: "#{div(bytes + 1023, 1024)} KB"

  @doc """
  Return a note for each slide with a part that a screen reader reads differently

  The function reads the present view of each slide in the HTML, and it gives
  a note for:

    * an image with an empty `alt`. A screen reader skips such an image. The
      image of the `background` option of a slide is decoration, so it gives
      no note. The poster of a video and the fallback image of an embed take
      their `alt` from the `title` option, so they give no note either.
    * a video, a sound or an embed with an empty `title` option. A screen
      reader finds no name for it.
    * a diagram with no `alt` option and no list for a screen reader. A screen
      reader reads the text of its SVG. A graph with a list gives no note,
      because a screen reader reads the list and not the SVG.
    * a diagram with an empty `alt` option. A screen reader skips such a
      diagram.
    * a slide with only a hidden heading. A screen reader reads the heading,
      but the slide shows no title.
    * a slide with no `h1`, from the option `sr_heading false`.
  """
  @spec slides(String.t()) :: result()
  def slides(html) do
    notes =
      html
      |> Floki.parse_document!()
      |> Floki.find("section[id^=slide-]")
      |> Enum.flat_map(&slide_notes/1)

    %{problems: [], notes: notes}
  end

  defp slide_notes({"section", attributes, _children} = section) do
    "slide-" <> number = attributes |> List.keyfind("id", 0) |> elem(1)

    [
      count(
        Floki.find(section, ~s{img[alt=""]:not(.slide-background-image):not(.embed-fallback)}),
        "an image with no alt text, so a screen reader skips it"
      ),
      untitled(section, ~s{video[aria-label=""]}, "a video"),
      untitled(section, ~s{audio[aria-label=""]}, "a sound"),
      untitled(section, ~s{iframe[title=""]}, "an embed"),
      count(
        unnamed_diagrams(section),
        "a diagram with no alt text, so a screen reader reads the text of its SVG"
      ),
      count(
        Floki.find(section, ~s{.diagram[aria-hidden="true"]}),
        "a diagram with an empty alt text, so a screen reader skips it"
      ),
      heading(section)
    ]
    |> Enum.reject(&is_nil/1)
    |> Enum.map(&"Slide #{number}: #{&1}.")
  end

  # The videos, the sounds or the embeds with an empty `title` option.
  defp untitled(section, selector, name) do
    section
    |> Floki.find(selector)
    |> count("#{name} with an empty title option, so a screen reader finds no name for it")
  end

  # The diagrams with no `alt` option and no list of a graph. The SVG of a graph
  # with a list is hidden from a screen reader. Floki does not support a `:has`
  # inside a `:not`, so the function looks for the list itself.
  defp unnamed_diagrams(section) do
    section
    |> Floki.find(".diagram:not([aria-label]):not([aria-hidden])")
    |> Enum.reject(&(Floki.find(&1, ".graph-list") != []))
  end

  defp count(elements, text) do
    case length(elements) do
      0 -> nil
      1 -> "1 × " <> text
      n -> "#{n} × " <> text
    end
  end

  defp heading(section) do
    cond do
      Floki.find(section, "h1") == [] ->
        "no h1, so a screen reader finds no name for the slide"

      Floki.find(section, "h1:not(.slide-hidden-heading)") == [] ->
        "only a hidden heading, so the slide shows no title"

      true ->
        nil
    end
  end
end
