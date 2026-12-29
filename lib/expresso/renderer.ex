defmodule Expresso.Renderer do
  @moduledoc """
  Makes one HTML document from a deck

  The document holds the present view, the handout view, the styles, the
  generated rules of the overlays and the script of the presenter.

  The present view holds one `section` for each slide. The handout view holds one
  `section` for each step of each slide, with the notes of the speaker under each
  page. `docs/overlays.md` gives the reason for the second view.
  """

  import Temple

  use Temple.Component

  alias Expresso.Element.{Footnote, Shape}
  alias Expresso.Presenter.{Definition, Help, Program}

  @external_resource "./assets/style.css"

  # `Mix.Tasks.Compile.Presenter` makes the bundle from these sources before
  # this module compiles. A change to a source starts a new compile here.
  for source <- Path.wildcard("./assets/src/**/*.ts") do
    @external_resource source
  end

  # The document holds the style sheet with no comment and with no white space
  # that CSS does not need. The comments are 40% of the file.
  @style "./assets/style.css" |> File.read!() |> Expresso.Css.minify()
  @presenter File.read!("./priv/static/presenter.js")

  defp fonts do
    Expresso.Font.css()
  end

  defp style do
    @style
  end

  # The custom properties of the theme of the deck. Paper gets the default
  # theme, because a printer gives a white sheet and a dark theme on it wastes
  # ink. `docs/reference/theme-option.md` gives the reasons.
  #
  # A theme with a light and a dark variant gives the light roles to `:root`,
  # and the dark roles to a screen that asks for a dark scheme. The key `t`
  # writes `data-scheme` on the `html` element, and that attribute wins over
  # the scheme of the screen. The rule of paper names the attribute too, so it
  # wins over each variant.
  #
  # The export of `--pdf` with one page for each slide writes
  # `data-print="slides"` on the `html` element, and such a document keeps
  # the theme of the deck on paper. `:where` gives the condition no weight,
  # so the rule of paper has the weight that it had before.
  @paper ~s|:root:where(:not([data-print="slides"]))|

  defp theme(deck) do
    print =
      :default
      |> Expresso.Palette.Builtin.fetch!()
      |> Expresso.Palette.with_dim_contrast((deck.metadata || %{})[:dim_contrast])

    roles =
      case variants(deck) do
        [{nil, palette}] ->
          ":root { #{declarations(palette)} }"

        [light: light, dark: dark] ->
          ":root { #{declarations(light)} }\n" <>
            "@media (prefers-color-scheme: dark) { :root { #{declarations(dark)} } }\n" <>
            ":root[data-scheme=\"light\"] { #{declarations(light)} }\n" <>
            ":root[data-scheme=\"dark\"] { #{declarations(dark)} }"
      end

    roles <>
      more_contrast(deck) <>
      "\n@media print { #{@paper}, #{@paper}[data-scheme] { #{declarations(print)} } }" <>
      scheme_rules(deck) <>
      graphic_opacity(deck)
  end

  # The roles for a user who asks the system for more contrast. Each role of
  # text then has 7:1 on its background, and each dimmed role keeps 7:1, also
  # in a deck with a lower `dim_contrast` option. A rule holds only the
  # properties that change. Each rule has the selector of the rule that it
  # replaces and comes after it, so it wins. The rule of paper comes after
  # these rules, so paper does not change.
  #
  # With two variants, the rule of the light variant names the light scheme
  # of the screen. Without that condition, it applies to a dark screen too,
  # and it replaces a property of the dark variant that needs no change.
  defp more_contrast(deck) do
    more = &Expresso.Palette.more_contrast_declarations/1

    rules =
      case variants(deck) do
        [{nil, palette}] ->
          [{"", ":root", more.(palette)}]

        [light: light, dark: dark] ->
          [
            {" and (prefers-color-scheme: light)", ":root", more.(light)},
            {" and (prefers-color-scheme: dark)", ":root", more.(dark)},
            {"", ":root[data-scheme=\"light\"]", more.(light)},
            {"", ":root[data-scheme=\"dark\"]", more.(dark)}
          ]
      end

    for {condition, selector, declarations} <- rules, declarations != "", into: "" do
      "\n@media (prefers-contrast: more)#{condition} { #{selector} { #{declarations} } }"
    end
  end

  # The `dim_graphic_opacity` option of the deck, as a rule for each variant
  # and for paper. The style sheet reads `--dim-graphic-opacity` before
  # `--dim-opacity`, so a deck without the option has no rule.
  defp graphic_opacity(deck) do
    case (deck.metadata || %{})[:dim_graphic_opacity] do
      nil -> ""
      opacity -> "\n:root { --dim-graphic-opacity: #{opacity}; }"
    end
  end

  # Each variant dims to the minimum of the `dim_contrast` option of the deck.
  defp variants(deck) do
    metadata = deck.metadata || %{}

    for {name, palette} <- Expresso.Palette.variants(metadata[:theme]),
        do: {name, Expresso.Palette.with_dim_contrast(palette, metadata[:dim_contrast])}
  end

  defp declarations(palette), do: Expresso.Palette.declarations(palette)

  # The presenter changes the variant with the key `t` only in a document with two variants.
  defp two_variants?(deck), do: length(variants(deck)) == 2

  defp deck_css(deck) do
    metadata = deck.metadata || %{}

    case Expresso.Css.render(metadata[:css], metadata[:root]) do
      {:ok, ""} -> nil
      {:ok, css} -> Expresso.Css.escape(css)
      {:error, message} -> raise ArgumentError, message
    end
  end

  defp presenter do
    @presenter
  end

  # The commands of the page of the last step of a slide. In the overview, a
  # click on the page goes to step 1 of the slide.
  defp page_commands(slide),
    do: slide.metadata.slide_number |> Program.element() |> Program.json_commands()

  # The button of the menu, for a touch screen with no keyboard. The style
  # sheet shows it only in the present view of a screen whose main pointer is
  # coarse, such as a finger. A click on it does what the key `m` does, so it
  # opens the menu and closes it. The script writes `aria-expanded`. The icon
  # is three lines, and the label gives the name for a screen reader.
  defp menu_button(_assigns) do
    Phoenix.HTML.raw(
      ~s(<button type="button" id="menu-button" aria-label="Menu of the slides and their steps" ) <>
        ~s(aria-controls="menu" aria-expanded="false">) <>
        ~s(<svg aria-hidden="true" viewBox="0 0 24 24" width="24" height="24">) <>
        ~s(<path d="M4 6h16M4 12h16M4 18h16"/></svg></button>)
    )
  end

  # The menu of the slides and their steps. `m` shows it. A row of a slide
  # holds a small copy of the last step of the slide, and the overlay rules
  # show that step because the copy is a `section` with `data-step`. The
  # accessibility check reads the number of its slide in `data-slide`. A row of
  # a step holds its number and its label. A slide with one step and no label
  # gets `data-single` on the row of its step, and the style sheet puts that
  # row over the row of the slide. A click on a row runs its
  # `data-commands`, which go to the step and close the menu. The marks of the
  # program write `data-cursor` and `data-current` on the rows of the steps.
  defp menu(assigns) do
    temple do
      nav id: "menu", aria_label: "Slides and steps" do
        ol role: "listbox", aria_label: "Slides and steps", tabindex: "0" do
          for {slide, %{first: first, steps: steps}} <-
                Enum.zip(@deck.slides, Expresso.Steps.slides(@deck)),
              first_step = Expresso.Overlay.Render.first_step(slide),
              labels = slide.metadata[:labels] || %{} do
            li class: "menu-group", role: "none", data_hidden: Expresso.Slide.hidden?(slide) do
              div class: "menu-slide", data_commands: menu_commands(first) do
                section class: Expresso.Element.classes("menu-thumb", slide.metadata[:class]),
                        data_slide: slide.metadata.slide_number,
                        data_step: Expresso.Overlay.Render.max_step(slide),
                        aria_hidden: "true",
                        inert: true do
                  c(&slide_parts/1, deck: @deck, slide: slide)
                end

                # The number of the slide in the talk. A hidden slide has no
                # number, so it shows a dash, and a screen reader reads
                # "Hidden slide".
                span class: "menu-number" do
                  if number = slide.metadata[:talk_number] do
                    number
                  else
                    span class: "menu-hidden" do
                      "Hidden slide"
                    end

                    span aria_hidden: "true" do
                      "–"
                    end
                  end
                end

                span class: "menu-name", id: "menu-name-#{slide.metadata.slide_number}" do
                  menu_name(slide)
                end
              end

              ol class: "menu-steps",
                 role: "group",
                 aria_labelledby: "menu-name-#{slide.metadata.slide_number}" do
                for step <- Expresso.Overlay.Render.steps(slide) do
                  li class: "menu-step",
                     id: "menu-step-#{first + step - first_step}",
                     role: "option",
                     aria_selected: "false",
                     aria_labelledby:
                       (steps == 1 and labels[step] == nil) &&
                         "menu-name-#{slide.metadata.slide_number}",
                     data_index: first + step - first_step,
                     data_single: steps == 1 and labels[step] == nil,
                     data_commands: menu_commands(first + step - first_step) do
                    span class: "menu-number" do
                      span class: "menu-hidden" do
                        "Step "
                      end

                      step
                    end

                    span class: "menu-label" do
                      labels[step] || ""
                    end
                  end
                end
              end
            end
          end
        end
      end
    end
  end

  defp menu_commands(index), do: index |> Program.menu() |> Program.json_commands()

  # The name of a slide in the menu: its heading, its name, or its number.
  # The language of the deck. A deck struct from data can have no key.
  defp lang(deck), do: deck.metadata[:lang] || "en"

  # The math font and the style sheet of Temml come only into a document with a
  # formula.
  defp math_css(deck) do
    math? =
      deck.slides
      |> Enum.flat_map(&Expresso.Element.Tree.descendants(&1.elements))
      |> Enum.any?(&is_struct(&1, Expresso.Element.Math))

    font = (deck.metadata || %{})[:math_font] || Expresso.Element.Math.Font.default()
    if math?, do: "\n" <> Expresso.Element.Math.Font.css(font), else: ""
  end

  defp menu_name(slide), do: slide.metadata[:heading] || slide.name || number_name(slide)

  # The name of a slide with no heading and no name: its number in the talk.
  # A hidden slide has no number.
  defp number_name(slide) do
    case slide.metadata[:talk_number] do
      nil -> "Hidden slide"
      number -> "Slide #{number}"
    end
  end

  # The place of a slide for a screen reader, such as "Slide 3 of 12". The
  # numbers count only the slides of the talk.
  defp place(deck, slide) do
    case slide.metadata[:talk_number] do
      nil -> "Hidden slide"
      number -> "Slide #{number} of #{Expresso.Deck.talk_length(deck)}"
    end
  end

  # The name of a slide for a screen reader, such as "Slide 3 of 12: Supervisors"
  # or, on a page of the handout view, "Slide 3 of 12, step 2 of 4: Supervisors".
  # The text of the hidden h1 of a slide: nil when the body of the slide has an
  # h1, or when the slide gives `sr_heading false`. The text is the heading,
  # the name or the number of the slide.
  defp hidden_heading(deck, slide, body) do
    cond do
      slide.metadata[:sr_heading] == false ->
        nil

      body |> Phoenix.HTML.safe_to_string() |> String.match?(~r/<h1[\s>]/) ->
        nil

      true ->
        slide.metadata[:heading] || slide.name || place(deck, slide)
    end
  end

  # The title of the document: the name of the deck, or else the heading of
  # its first slide. A screen reader reads the title first, so it is never
  # empty.
  # The `meta` elements of the head, as a name, a content and a media query
  # or `nil`. `docs/document-tags.md` gives the decision for each tag. No tag
  # here holds an address. `Expresso.LinkPreview` writes the tags with the
  # address of the deck, which only the `url` option gives.
  #
  #   * `description` and `author` come from the options of the deck. A deck
  #     without an option has no such tag, so the document shows no text
  #     that the user did not write.
  #   * `generator` names Expresso and its version.
  #   * `color-scheme` tells the browser the variants of the theme, so the
  #     scroll bars and the colors of the system agree with the slides.
  #   * `theme-color` is the background color of the theme. A browser on a
  #     phone can give its bar that color. A theme with two variants gets a
  #     tag for each scheme of the screen.
  defp head_tags(deck) do
    metadata = deck.metadata || %{}
    variants = variants(deck)

    text =
      for {name, key} <- [{"description", :description}, {"author", :author}],
          content = one_line(metadata[key]),
          content != "",
          do: {name, content, nil}

    scheme = Enum.map_join(variants, " ", fn {_name, palette} -> palette.variant end)

    colors =
      case variants do
        [{nil, palette}] ->
          [{"theme-color", palette.roles.background, nil}]

        variants ->
          for {name, palette} <- variants,
              do: {"theme-color", palette.roles.background, "(prefers-color-scheme: #{name})"}
      end

    text ++
      [{"generator", Expresso.CommandLine.version(), nil}, {"color-scheme", scheme, nil}] ++
      colors
  end

  # The text of an option on one line. A text of more than one line, such as
  # a heredoc, gets one space in place of each sequence of white space.
  defp one_line(nil), do: ""
  defp one_line(text), do: text |> String.split() |> Enum.join(" ")

  # The `color-scheme` property for the parts that the `meta` element cannot
  # tell. The key `t` writes `data-scheme` on the `html` element, and the
  # scheme of the browser must then follow the variant that shows. Paper has
  # the default theme, which is light.
  defp scheme_rules(deck) do
    variants = variants(deck)

    switch =
      if length(variants) == 2 do
        "\n:root[data-scheme=\"light\"] { color-scheme: light; }" <>
          "\n:root[data-scheme=\"dark\"] { color-scheme: dark; }"
      else
        ""
      end

    paper =
      if Enum.any?(variants, fn {_name, palette} -> palette.variant == :dark end) do
        "\n@media print { #{@paper}, #{@paper}[data-scheme] { color-scheme: light; } }"
      else
        ""
      end

    switch <> paper
  end

  defp document_title(%{name: name}) when is_binary(name) and name != "", do: name

  defp document_title(deck) do
    Enum.find_value(deck.slides, "Slides", & &1.metadata[:heading])
  end

  defp slide_label(deck, slide, step) do
    position = place(deck, slide)

    position =
      case step do
        {step, max} ->
          if Expresso.Overlay.Render.first_step(slide) < max,
            do: "#{position}, step #{step} of #{max}",
            else: position

        _single ->
          position
      end

    case slide.metadata[:heading] || slide.name do
      nil -> position
      name -> "#{position}: #{name}"
    end
  end

  # The columns of the overview and the zoom of each page in it. Each page is as
  # large as the window, and the style sheet scales it with `zoom`. The padding
  # and the gaps of the grid are 1vw wide and 1vh high. The number of rows is not
  # more than the number of columns, so a zoom that fits the width also fits the
  # height.
  defp overview_sizes(deck) do
    columns = deck.slides |> length() |> Program.columns()
    zoom = (98 - (columns - 1)) / (100 * columns)
    "--overview-columns: #{columns}; --overview-zoom: #{:erlang.float_to_binary(zoom, [:short])};"
  end

  # The value of `data-morph` on a slide: the morph of the slide, else the
  # morph of the deck. A deck from the imperative API can have no metadata,
  # and it then morphs. The presenter reads the value of the slide that gives
  # the kind of the transition.
  defp morph(deck, slide) do
    value = slide.metadata[:morph] || (deck.metadata || %{})[:morph] || :auto
    Atom.to_string(value)
  end

  # The value of `data-scale` on the `html` element. Only `scale :fit` writes
  # it, and the style sheet then removes the limit of the text of a slide.
  defp scale(deck) do
    case deck.metadata do
      %{scale: :fit} -> "fit"
      _other -> nil
    end
  end

  # The value of `data-progress` on the `body`. A deck from the imperative API
  # can have no metadata, and it then shows the progress bar.
  defp progress(deck) do
    case deck.metadata do
      %{progress: false} -> "false"
      _other -> "true"
    end
  end

  # The value of `data-print-notes` on the `body`. The notes stay in the
  # document with either value, because the speaker view reads them there.
  defp print_notes(deck) do
    case deck.metadata do
      %{print_notes: false} -> "false"
      _other -> "true"
    end
  end

  # The text of the number of a slide, such as "3 / 12", or nil. A deck shows
  # the numbers only with `slide_numbers: true`, and slide 1 shows no number.
  # The numbers count only the slides of the talk, so a hidden slide shows no
  # number.
  defp slide_number(deck, slide) do
    case {deck.metadata, slide.metadata[:talk_number]} do
      {%{slide_numbers: true}, number} when is_integer(number) and number > 1 ->
        "#{number} / #{Expresso.Deck.talk_length(deck)}"

      _other ->
        nil
    end
  end

  # The longest number of the deck, such as "12 / 12", for a slide that shows a
  # number, or nil. The style sheet keeps a space of its width beside the
  # footnotes, so the space is the same on each slide.
  defp longest_number(deck, slide) do
    if slide_number(deck, slide) do
      total = Expresso.Deck.talk_length(deck)
      "#{total} / #{total}"
    end
  end

  # The value of `data-omit` on a page of the handout view. A page of a hidden
  # slide gets "hidden", and the key `a` does not show it. The deck option
  # `handout_hidden true` gives a hidden slide the pages of its handout option.
  # The page of step 0 also gets "hidden", because paper and the exports have
  # no step 0, also with the key `a` and with `--pdf-steps all`.
  defp omit(deck, slide, step, printed) do
    cond do
      Expresso.Slide.hidden?(slide) and (deck.metadata || %{})[:handout_hidden] != true ->
        "hidden"

      step == 0 ->
        "hidden"

      step not in printed ->
        true

      true ->
        false
    end
  end

  # The index of the slide that the present view shows before the script
  # starts: the first slide of the talk.
  defp first_shown(deck),
    do: Enum.find_index(deck.slides, &(not Expresso.Slide.hidden?(&1))) || 0

  # `Expresso.Deck.render/1` writes the doctype. Floki drops a doctype node, and the
  # deck function writes this tree with Floki. Therefore the doctype cannot come
  # from this function.
  #
  # The two style sheets are files of this repository, the rules of the token
  # classes come from Makeup, and the presenter bundle comes from files of this
  # repository. The renderer reads them at compile time, and no input of a user
  # can change them. The generated style block comes from the deck, and
  # `Expresso.Overlay.Render.style/1` escapes each value of it. The list of the
  # steps and the program also come from the deck, and `Expresso.Steps.json/1`
  # and `Expresso.Presenter.Program.json/1` escape each `<`.
  # The three parts of a slide. The present view and the handout view show the
  # same parts, and each view gives its own container.
  #
  # The present view gives `typed: true`. The body then holds each character
  # of an element with `effect :type` in its own `span`, from
  # `Expresso.Overlay.Typewriter.wrap/1`. A page of the handout view and a
  # copy in the menu do not move, so they keep the text as it is. A toc in such
  # a copy is no landmark, as `Expresso.Element.Toc.copy/1` tells.
  defp slide_parts(assigns) do
    assigns =
      if assigns[:typed],
        do: assigns,
        else: Map.update!(assigns, :slide, &Expresso.Element.Toc.copy/1)

    body = Expresso.Template.render_slide_template(%{deck: assigns.deck, slide: assigns.slide})
    body = if assigns[:typed], do: typed(body), else: body

    assigns =
      Map.merge(assigns, %{
        body: body,
        hidden_heading: hidden_heading(assigns.deck, assigns.slide, body)
      })

    temple do
      # The background of the slide comes first, behind each other part.
      c(&background/1, background: Expresso.Background.of(@deck, @slide))

      # A screen reader moves from heading to heading, so each slide gets an
      # h1. A slide template that writes no h1 gets one that the style sheet
      # hides from the eye.
      if @hidden_heading do
        h1 class: "slide-hidden-heading" do
          @hidden_heading
        end
      end

      div style: "width: 100%; flex-grow: 0; display: flex;justify-content: center;" do
        c(&Expresso.Template.render_deck_template(:header, &1), deck: @deck, slide: @slide)
      end

      # The body takes the height that the header and the footer leave. With
      # `min-height: 0`, it can be shorter than its content, so an element
      # such as a chart can fit into the height that is left.
      div style:
            "width: 100%; flex-grow: 1; min-height: 0; display: flex; justify-content: center;" do
        @body
      end

      # The footnotes of the slide go under the slide template, so each
      # template gets them. `Expresso.Element.Footnote` gives the reasons.
      c(&footnotes/1, footnotes: Footnote.of_slide(@slide), deck: @deck, slide: @slide)

      # The shapes of the slide go into one layer over the whole slide.
      # `Expresso.Element.Shape` gives the reasons.
      c(&shapes/1, shapes: Shape.of_slide(@slide))

      # The number of the slide goes into the row of the footer, so a page of
      # the handout view shows it above the notes. The style sheet puts it in
      # the right corner of that row.
      div style:
            "width: 100%; flex-grow: 0; flex-shrink: 0; display: flex;justify-content: center; position: relative;" do
        c(&Expresso.Template.render_deck_template(:footer, &1), deck: @deck, slide: @slide)

        if number = slide_number(@deck, @slide) do
          span class: "slide-number" do
            number
          end
        end
      end
    end
  end

  # The layer of the drawing. Temple writes the name of an attribute with a
  # hyphen for each underscore, and `viewBox` has a capital letter, so the
  # element is text. The text holds no value of a deck.
  # sobelow_skip ["XSS.Raw"]
  defp drawing(_assigns) do
    Phoenix.HTML.raw(
      ~s(<svg id="drawing" aria-hidden="true" viewBox="0 0 1 1" preserveAspectRatio="none"></svg>)
    )
  end

  # The notes of one page of the handout view. A note of an earlier step
  # that has no page of its own has `data-covered` and a label with its
  # steps. The speaker view leaves such a note out. `Expresso.Notes.html/1`
  # makes the HTML of a note, and it escapes the HTML of the deck.
  defp notes(assigns) do
    temple do
      if @notes != [] do
        aside class: "notes", aria_label: @label do
          for note <- @notes do
            c(&note/1, note: note)
          end
        end
      end
    end
  end

  # One note of a page. `label` is a tag in a Temple block, so the label of
  # the steps has a different name here.
  # sobelow_skip ["XSS.Raw"]
  defp note(%{note: %{html: html, label: steps}}) do
    assigns = %{html: html, steps: steps}

    temple do
      div class: "note", data_covered: @steps != nil do
        if @steps do
          span class: "note-step" do
            @steps
          end
        end

        Phoenix.HTML.raw(@html)
      end
    end
  end

  # The body of a slide with the characters of each element with
  # `effect :type`. The HTML comes from the render functions of the
  # elements, and the function adds only tags of its own.
  # sobelow_skip ["XSS.Raw"]
  defp typed(body) do
    html = Phoenix.HTML.safe_to_string(body)

    if Expresso.Overlay.Typewriter.typed?(html),
      do: Phoenix.HTML.raw(Expresso.Overlay.Typewriter.wrap(html)),
      else: body
  end

  # The background of a slide: an image or a layer of color, and the dim
  # layer over it. The style sheet puts the element behind the content of the
  # slide. A screen reader gets no element, because the background is
  # decoration. `Expresso.Assets.dedupe/1` keeps one copy of the data URI of
  # the image for the copies of the slide.
  defp background(assigns) do
    temple do
      if @background do
        div class: "slide-background",
            aria_hidden: "true",
            data_background: @background.kind do
          if @background.kind == :image do
            img class: "slide-background-image",
                src: Expresso.Image.data_uri!(@background.image),
                alt: "",
                style: Expresso.Background.fit(@background)
          else
            div class: "slide-background-fill", style: Expresso.Background.fill(@background) do
            end
          end

          if @background.dim > 0 do
            div class: "slide-background-dim", style: "opacity: #{@background.dim};" do
            end
          end
        end
      end
    end
  end

  defp footnotes(assigns) do
    temple do
      if @footnotes != [] do
        ol class: "footnotes", data_longest_number: longest_number(@deck, @slide) do
          for footnote <- @footnotes do
            c(&Footnote.render/1,
              rest!: Expresso.Element.assigns(footnote)
            )
          end
        end
      end
    end
  end

  defp shapes(assigns) do
    temple do
      if @shapes != [] do
        div class: "shapes" do
          for shape <- @shapes do
            c(&Shape.render/1,
              rest!: Expresso.Element.assigns(shape)
            )
          end
        end
      end
    end
  end

  # The page of the sources: the footnotes of each slide, after the last page
  # of the handout view. The style sheet hides it in the speaker view and in
  # the overview. A deck with no footnote gets no page.
  defp sources(assigns) do
    temple do
      if @slides != [] do
        section class: "sources" do
          h2 do
            "Sources"
          end

          for {slide, footnotes} <- @slides do
            c(&slide_sources/1, slide: slide, footnotes: footnotes)
          end
        end
      end
    end
  end

  defp slide_sources(assigns) do
    temple do
      h3 do
        case {@slide.metadata[:talk_number], @slide.metadata[:heading] || @slide.name} do
          {nil, nil} -> "Hidden slide"
          {nil, name} -> "Hidden slide: #{name}"
          {number, _name} -> "#{number}. #{menu_name(@slide)}"
        end
      end

      ol do
        for footnote <- @footnotes do
          li do
            div do
              Footnote.html(footnote)
            end
          end
        end
      end
    end
  end

  # The slides with footnotes, each with its footnotes.
  # The page of the sources leaves out a hidden slide, as the handout view
  # does, except with the deck option `handout_hidden true`.
  defp footnoted(deck) do
    for slide <- deck.slides,
        not Expresso.Slide.hidden?(slide) or (deck.metadata || %{})[:handout_hidden] == true,
        footnotes = Footnote.of_slide(slide),
        footnotes != [],
        do: {slide, footnotes}
  end

  # A `script` element with JSON for the presenter, or nothing for `nil`. Each
  # caller makes the JSON with `Expresso.Json.for_script/1`, which escapes
  # each `<`, so a text of the deck cannot close the element.
  # sobelow_skip ["XSS.Raw"]
  defp json_script(assigns) do
    temple do
      if @json do
        script id: @id, type: "application/json" do
          Phoenix.HTML.raw(@json)
        end
      end
    end
  end

  # The `meta` and `link` elements of the head, after the title. The first
  # group needs no option. The second group has the address of the deck, the
  # tags of a link preview, the icon and the directives for a search engine,
  # from the options of the deck.
  defp head_elements(assigns) do
    temple do
      for {name, content, media} <- head_tags(@deck) do
        meta name: name, content: content, media: media
      end

      for {tag, attributes} <- Expresso.LinkPreview.tags(@deck, document_title(@deck)) do
        c(&preview_tag/1, tag: tag, attributes: attributes)
      end
    end
  end

  # One element of the head from `Expresso.LinkPreview.tags/2`: a `meta` or a
  # `link` element with its attributes.
  defp preview_tag(%{tag: :meta} = assigns) do
    temple do
      meta rest!: @attributes
    end
  end

  defp preview_tag(%{tag: :link} = assigns) do
    temple do
      link rest!: @attributes
    end
  end

  # The list of keys: a `dialog` with a search field, and a section for each
  # mode. The key `?` or `/` opens it, and the script opens the section of the
  # mode under it. Each row holds its words in lower case, and the filter of
  # the script looks for the typed text in them. Temple escapes each text.
  defp help_lists(assigns) do
    temple do
      dialog id: "help", aria_labelledby: "help-title", closedby: "any" do
        h2 id: "help-title", class: "help-hidden" do
          "Keys and commands"
        end

        label class: "help-search" do
          span class: "help-hidden" do
            "Search the keys"
          end

          # A field of the type `search` clears its text at the first
          # `Escape`, and the dialog then stays open. A field of text closes it.
          input type: "text",
                id: "help-filter",
                role: "searchbox",
                enterkeyhint: "search",
                autocomplete: "off",
                autofocus: true,
                placeholder: "Type a key or a word, such as dark or next"
        end

        div class: "help-body" do
          for {mode, groups} <- @groups do
            details data_mode: mode do
              summary do
                span class: "help-mode" do
                  Help.title(mode)
                end

                span class: "help-count" do
                  count(groups)
                end
              end

              for {heading, rows} <- groups do
                c(&help_group/1, heading: heading, rows: rows)
              end
            end
          end

          p class: "help-none" do
            "No key matches the search."
          end
        end

        # The script writes the number of matches here for a screen reader.
        # It is in the dialog, because `showModal` makes the rest inert.
        p id: "help-status", role: "status", class: "help-hidden"

        p class: "help-footer" do
          kbd(do: "Esc")
          " closes the list."
        end
      end
    end
  end

  # The time of each slide: a `dialog` that the key `e` of the speaker view
  # opens. The speaker view records the time of each step, and the script
  # writes a row for each slide into the table, and the lines of the
  # `advance` option into the `code` element. `docs/rehearsal.md` gives the
  # design.
  defp times(_assigns) do
    temple do
      dialog id: "times", aria_labelledby: "times-title", closedby: "any" do
        h2 id: "times-title" do
          "The time of each slide"
        end

        p id: "times-total" do
        end

        table do
          thead do
            tr do
              th(scope: "col", do: "Slide")
              th(scope: "col", do: "Steps")
              th(scope: "col", do: "Time")
            end
          end

          tbody id: "times-rows" do
          end
        end

        p do
          "Copy these lines into the slides of the deck. The deck then moves by these times."
        end

        pre tabindex: "0", aria_label: "The lines of the advance option" do
          code id: "times-code" do
          end
        end

        p class: "help-footer" do
          kbd(do: "Esc")
          " closes the table."
        end
      end
    end
  end

  # A group holds its heading and its rows, so the style sheet hides the two
  # together when no row matches the search.
  defp help_group(assigns) do
    temple do
      div class: "help-set" do
        if @heading do
          h3 class: "help-group" do
            @heading
          end
        end

        ul do
          for row <- @rows do
            li data_words: row.words do
              c(&help_keys/1, row: row)

              span class: "help-action" do
                row.text
              end
            end
          end
        end
      end
    end
  end

  # A row with a label shows the label in place of its keys.
  defp help_keys(%{row: %{label: label}} = assigns) when is_binary(label) do
    temple do
      span class: "help-keys" do
        span class: "help-label" do
          @row.label
        end
      end
    end
  end

  defp help_keys(assigns) do
    temple do
      span class: "help-keys" do
        for key <- @row.keys do
          kbd(do: key)
        end
      end
    end
  end

  defp count(groups) do
    case groups |> Enum.map(fn {_heading, rows} -> length(rows) end) |> Enum.sum() do
      1 -> "1 row"
      rows -> "#{rows} rows"
    end
  end

  @doc """
  Make the HTML tree of a deck

  The assigns hold the deck under the key `deck`. `Expresso.Deck.render/1` calls
  this function, and it writes the tree and adds the doctype. The function
  dims the lines of each code element with the `highlight` option with
  `Expresso.Element.Code.spotlight/1` first. It runs the tool of each graph
  with `Expresso.Element.Diagram.draw/1`, so a render runs each tool one time.
  `Expresso.Element.Math.typeset/1` makes the MathML of each formula in LaTeX,
  in one run of Node, and `Expresso.Element.Math.place/1` writes each move of
  a part of a formula.
  `Expresso.Element.Window.apply/1` gives each code element, image and embed
  the window of the deck when it has none of its own.
  It gives each element its identity
  with `Expresso.Overlay.Render.identify/1` next. Then `Expresso.Goto.resolve/1` gives each link its number and its
  commands, and it raises for a link to a slide or a step that the deck does not have.

  The function makes the document in `Expresso.Copies.number/1`. Thus the
  copies of a diagram and of an arrow get the same ids in each render of a
  deck.
  """
  @spec render(map() | keyword()) :: Phoenix.HTML.safe()
  def render(assigns), do: Expresso.Copies.number(fn -> document(assigns) end)

  # Sobelow reports `XSS.HTML` for the attribute of the `html` element. The
  # value of that attribute is the text "en" in this module, and no input of a
  # user reaches it.
  # sobelow_skip ["XSS.Raw", "XSS.HTML"]
  defp document(assigns) do
    assigns =
      assigns
      |> Map.new()
      |> Map.update!(
        :deck,
        &(&1
          |> Expresso.Element.Code.spotlight()
          |> Expresso.Element.Diagram.draw()
          |> Expresso.Element.Diagram.place()
          |> Expresso.Element.Math.typeset()
          |> Expresso.Element.Math.place()
          |> Expresso.Element.Embed.number()
          |> Expresso.Element.Window.apply()
          |> Expresso.Media.external()
          |> Expresso.Element.Video.number()
          |> Expresso.Element.Audio.number()
          |> Expresso.Overlay.Render.identify()
          |> Expresso.Goto.resolve()
          |> Expresso.Morph.sign())
      )

    assigns = Map.put(assigns, :program, Program.compile(Definition.presenter(), assigns.deck))

    temple do
      # The language of the document, from the `lang` option of the deck. A
      # screen reader reads the attribute, and it selects a voice from the
      # value.
      html lang: lang(@deck), data_variants: two_variants?(@deck), data_scale: scale(@deck) do
        head do
          # The encoding goes in front of each other element of the head. A
          # browser reads the first 1024 bytes of a document for it. Without
          # this element the browser makes a guess, and the guess comes from
          # the locale of the person. Elixir writes UTF-8 only.
          meta charset: "utf-8"

          # A phone then gives the document the width of its screen, and not
          # a width of 980 pixels at a smaller scale. The font size of the
          # `html` element follows the window, so a slide fits that width.
          # `docs/small-windows.md` gives the design.
          meta name: "viewport", content: "width=device-width, initial-scale=1"

          # A deck has no name when the DSL gives no `name` option, or when
          # `Expresso.Deck.new/3` takes `nil`. The title then comes from the
          # first heading of the deck.
          title(do: document_title(@deck))

          c(&head_elements/1, deck: @deck)

          style do
            Phoenix.HTML.raw(fonts())
          end

          # A browser starts to load a font only when a layout needs it. The
          # first layout can then have the fallback font, and the text moves
          # when the font comes. This script starts the load of each face
          # before the browser reads the body.
          script do
            Phoenix.HTML.raw(Expresso.Font.loader())
          end

          style do
            Phoenix.HTML.raw(theme(@deck) <> "\n" <> style())
          end

          style do
            Phoenix.HTML.raw(Expresso.Highlight.stylesheet() <> math_css(@deck))
          end

          style do
            Phoenix.HTML.raw(Expresso.Overlay.Render.style(@deck))
          end

          if css = deck_css(@deck) do
            style do
              Phoenix.HTML.raw(css)
            end
          end
        end

        # `svh` is the height of the window while the bars of the browser of
        # a phone show. `vh` comes first for a browser that does not know it.
        body style:
               "min-height: 100vh; min-height: 100svh; width: 100%; margin: 0px; " <>
                 overview_sizes(@deck),
             data_view: "present",
             data_progress: progress(@deck),
             data_print_notes: print_notes(@deck) do
          # The two views of the slides are the main content of the document.
          # The element takes no box, so the views keep their layout.
          main class: "views" do
            div class: "screen" do
              for {slide, index} <- Enum.with_index(@deck.slides), shown = first_shown(@deck) do
                section id: "slide-#{slide.metadata.slide_number}",
                        class: Expresso.Element.classes("slide", slide.metadata[:class]),
                        role: "group",
                        aria_roledescription: "slide",
                        aria_label: slide_label(@deck, slide, nil),
                        data_step: Expresso.Overlay.Render.first_step(slide),
                        data_max_step: Expresso.Overlay.Render.max_step(slide),
                        data_morph: morph(@deck, slide),
                        style:
                          "height: 100%; display: #{if index == shown, do: "flex", else: "none"}; flex-direction: column; justify-content: stretch" do
                  c(&slide_parts/1, deck: @deck, slide: slide, typed: true)
                end
              end
            end

            div class: "handout" do
              # Each step gets a page, because the speaker view shows the page of
              # each step. A page that the handout option does not select gets
              # `data-omit`, and the style sheet hides it in the handout view and
              # on paper. The overview shows the page of the last step of each
              # slide, which has `data-thumbnail`, and a click on that page runs
              # its `data-commands`. A page of a hidden slide has `data-hidden`,
              # and the overview shows it with a mark. `omit/4` tells when the
              # handout view and paper leave it out. That page also holds the name of its slide
              # with no step in `data-overview-label`, because Enter in the
              # overview goes to the first step. The script tells a screen reader that
              # name when the overview selects the slide. `data-index` is the
              # index of the step in the list of the steps, and the speaker view
              # marks pages by it.
              for {slide, %{first: first, first_step: first_step}} <-
                    Enum.zip(@deck.slides, Expresso.Steps.slides(@deck)),
                  printed <- [Expresso.Handout.printed(@deck, slide)],
                  notes <- [Expresso.Notes.of_slide(slide)],
                  max = Expresso.Overlay.Render.max_step(slide),
                  step <- Expresso.Overlay.Render.steps(slide) do
                section class: Expresso.Element.classes("handout-page", slide.metadata[:class]),
                        role: "group",
                        aria_roledescription: "slide",
                        aria_label: slide_label(@deck, slide, {step, max}),
                        data_step: step,
                        data_slide: slide.metadata.slide_number,
                        data_index: first + step - first_step,
                        data_omit: omit(@deck, slide, step, printed),
                        data_hidden: Expresso.Slide.hidden?(slide),
                        data_thumbnail: step == max,
                        data_commands: step == max && page_commands(slide),
                        data_overview_label: step == max && slide_label(@deck, slide, nil) do
                  c(&slide_parts/1, deck: @deck, slide: slide)

                  # The notes of the speaker go under each page of the slide, and
                  # the present view does not show them. `Expresso.Notes` gives
                  # the notes of the page and their HTML.
                  c(&notes/1,
                    notes: Expresso.Notes.of_page(notes, step, printed),
                    label: "Notes: " <> slide_label(@deck, slide, {step, max})
                  )
                end
              end

              c(&sources/1, slides: footnoted(@deck))

              # The five elements of the speaker view. They go into the handout
              # view, because the style sheet places them in the grid of that
              # view. The style sheet hides them in each other view and on paper.
              for id <-
                    ~w(speaker-notes speaker-position speaker-timer speaker-left speaker-advance) do
                div id: id do
                end
              end
            end

            # The progress bar of the present view. The style sheet sets its width
            # from `--fraction`, which the script writes on the `body`, and the
            # script writes the same part into `aria-valuenow`.
            div id: "progress",
                role: "progressbar",
                aria_label: "Progress",
                aria_valuemin: 0,
                aria_valuemax: 100,
                aria_valuenow: 0 do
            end

            c(&menu_button/1, [])

            # The dot of the laser pointer. The key `l` turns the pointer on,
            # and the script then moves the dot with the mouse. The dot is
            # decoration for the eye, so a screen reader gets no element.
            div id: "laser", aria_hidden: "true" do
            end

            # The drawing of the presenter. The key `x` turns the drawing on,
            # and the script then writes a path for each line into this
            # element. Its box goes from 0 to 1 in each direction, as the
            # points of a line do. A screen reader gets no element.
            c(&drawing/1, [])

            # The script writes the slide and the step of each move into this
            # element, and a screen reader reads the text.
            div id: "announce", role: "status", class: "announce" do
            end
          end

          c(&menu/1, deck: @deck)

          c(&help_lists/1, groups: Help.groups(Definition.presenter()))
          c(&times/1, [])

          # The list of the steps. The presenter reads it at load, so it comes
          # before the script.
          c(&json_script/1, id: "expresso-deck", json: Expresso.Steps.json(@deck))

          # The program of the presenter for this deck. The interpreter of the
          # script runs it.
          c(&json_script/1, id: "expresso-program", json: Program.json(@program))

          # The commands of the links of the `goto` option. A link holds only
          # its number in `data-link`, so the HTML of a deck cannot give a
          # link new commands. A deck with no link has no such element.
          c(&json_script/1, id: "expresso-links", json: Expresso.Goto.json(@deck))

          script do
            Phoenix.HTML.raw(presenter())
          end

          # The three elements below come after the script, because they can
          # be large: a video file of 20 MB is 27 MB as a data URI. A browser
          # runs the script when it reads it, so the presenter starts before
          # the browser received these elements. The script reads each one
          # only when it needs it, and it looks again when the browser read
          # the whole document.
          #
          # The sources of the embeds. The presenter gives a frame its source
          # when its slide shows, so each page loads one time. The videos and
          # the sounds hold each file one time, and the presenter gives an
          # element its source when it plays. A deck with no element of a kind
          # has no such `script` element.
          c(&json_script/1,
            id: "expresso-embeds",
            json: Expresso.Element.Embed.json(@deck)
          )

          c(&json_script/1, id: "expresso-videos", json: Expresso.Element.Video.json(@deck))
          c(&json_script/1, id: "expresso-audios", json: Expresso.Element.Audio.json(@deck))
        end
      end
    end
  end
end
