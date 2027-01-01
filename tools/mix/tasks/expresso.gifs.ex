defmodule Mix.Tasks.Expresso.Gifs do
  @moduledoc """
  Record a GIF or a PNG of each example deck of `examples/`

      mix expresso.gifs [--partition I/N] [output] [name ...]

  The task renders each example deck to an HTML file. `Expresso.Recorder`
  then opens each HTML file in Chromium, does the actions of the example, and
  returns the frames. The task writes one GIF for each example and each color
  scheme into the output directory, with `Expresso.Gif`, or one PNG for a
  still. The default output directory is `_build/gifs`. With a list of names,
  the task records only those examples.

  An example deck without a `theme` option gets the two variants of Rosé Pine:
  Rosé Pine Dawn for a light color scheme and Rosé Pine Moon for a dark one.
  The task records such an example two times, as `name.gif` with the light
  scheme and as `name-dark.gif` with the dark scheme. A guide shows the file
  that agrees with the color scheme of the reader. A deck with a `theme`
  option keeps its theme, and the task records it one time.
  `docs/demo-themes.md` gives the design.

  The option `--partition I/N` records one part of the examples. `N` is the
  number of parts, and `I` is the part to record, from 1 to `N`. Part `I` holds
  each example whose position in `examples/0` has the remainder `I - 1` after a
  division by `N`. The parts are of nearly equal size, and each example is in
  exactly one part. The task renders only the decks that its part needs. The
  option and a list of names together select the examples of the list that are
  in the part. CI runs four parts in parallel jobs.

  The task makes the GIFs for the guides in `docs/` from the decks of
  `examples/animations/`. It makes the GIFs and the stills for
  `docs/reference/presenter.md` and `docs/how-to/present-a-deck.md` from the
  decks of `examples/presenter/`. It makes one still for each built-in theme
  from the deck of `examples/themes/`, and `docs/reference/theme-option.md`
  shows these stills.

  The task is in `tools/`, so it is available in dev and in test only. The
  recorder needs the Playwright driver of `npm install` and Chromium. The
  environment variable `EXPRESSO_CHROMIUM` gives the path of a Chromium
  executable, as it does for the browser tests. `Expresso.Gif` needs Zig to
  compile. `docs/development/gifs.md` gives the details.
  """

  use Mix.Task

  alias Expresso.{Gif, Recorder}

  @shortdoc "Record a GIF or a PNG of each example deck"

  @typedoc """
  An example: its name, the path of its deck file, the address after the path
  of the HTML file, its actions, whether it is a still, the page that shows
  it, the theme of the deck and its color schemes

  An action is a key, or `{:advance, milliseconds}`, which moves the clock of
  the page. The speaker view then shows a later time. A still gives one PNG
  after the actions, and each other example gives a GIF of each action. The
  height is the height of the picture, in the layout of a window of 1280 by
  720 pixels. A still of the handout view can then show several pages. A
  theme replaces the `theme` option of the deck, and `nil` keeps it. The task
  records the example one time for each color scheme.
  """
  @type example :: %{
          name: String.t(),
          deck: Path.t(),
          address: String.t(),
          actions: [Expresso.Recorder.action()],
          still: boolean(),
          height: pos_integer(),
          page: :guides | :presenter | :themes,
          theme: Expresso.Palette.theme() | nil,
          schemes: [Expresso.Recorder.scheme(), ...]
        }

  # The examples of the guides. Each guide shows the code of its decks and the
  # GIF of each one, so an example here has only keys.
  @guides [
    %{name: "transition-fade", deck: "transition_fade.exs", actions: ["j", "k"]},
    %{name: "transition-slide", deck: "transition_slide.exs", actions: ["j", "k"]},
    %{name: "transition-zoom", deck: "transition_zoom.exs", actions: ["j", "k"]},
    %{name: "transition-none", deck: "transition_none.exs", actions: ["j", "k"]},
    %{name: "transition-override", deck: "transition_override.exs", actions: ["j", "j"]},
    %{name: "transition-custom", deck: "transition_custom.exs", actions: ["j", "k"]},
    %{name: "overlay-at", deck: "overlay_at.exs", actions: ["j", "j"]},
    %{name: "overlay-alert", deck: "overlay_alert.exs", actions: ["j", "j"]},
    %{name: "text-parts", deck: "text_parts.exs", actions: ["j", "j", "j"]},
    %{name: "overlay-move", deck: "overlay_move.exs", actions: ["j"]},
    %{name: "overlay-list", deck: "overlay_list.exs", actions: ["j", "j", "j"]},
    %{name: "overlay-code", deck: "overlay_code.exs", actions: ["j", "j"]},
    %{name: "typewriter", deck: "typewriter.exs", actions: ["j", "j", "j"]},
    %{name: "overlay-scale", deck: "overlay_scale.exs", actions: ["j", "j"]},
    %{name: "overlay-color", deck: "overlay_color.exs", actions: ["j", "j"]},
    %{name: "overlay-dim", deck: "overlay_dim.exs", actions: ["j", "j", "j"]},
    %{name: "overlay-dim-code", deck: "overlay_dim_code.exs", actions: ["j", "j", "j"]},
    %{name: "overlay-dim-color", deck: "overlay_dim_color.exs", actions: ["j", "j", "j"]},
    %{
      name: "step-labels",
      deck: "step_labels.exs",
      address: "?speaker",
      actions: ["j", "j", "j"]
    },
    %{
      name: "speaker-notes",
      deck: "speaker_notes.exs",
      address: "?speaker",
      actions: ["j", "j", "j"]
    },
    %{name: "overlay-row", deck: "overlay_row.exs", actions: ["j", "j"]},
    %{name: "overlay-diagram", deck: "overlay_diagram.exs", actions: ["j", "j"]},
    %{name: "diagram-move-to", deck: "diagram_move_to.exs", actions: ["j", "j", "j"]},
    %{name: "overlay-effects", deck: "overlay_effects.exs", actions: ["j", "j", "j", "j", "j"]},
    %{
      name: "overlay-effect-list",
      deck: "overlay_effect_list.exs",
      actions: ["j", "j", "j", "k"]
    },
    %{name: "overlay-speed", deck: "overlay_speed.exs", actions: ["j"]},
    %{name: "overlay-easing", deck: "overlay_easing.exs", actions: ["j"]},
    %{name: "overlay-custom", deck: "overlay_custom.exs", actions: ["j", "j", "j"]},
    %{name: "code-whole-first", deck: "code_whole_first.exs", actions: ["j", "j"]},
    %{name: "code-config", deck: "code_config.exs", actions: ["j"]},
    %{name: "code-undim", deck: "code_undim.exs", actions: ["d", "j"]},
    %{name: "template-section", deck: "template_section.exs", actions: ["j", "j"]},
    %{name: "embed-page", deck: "embed_page.exs", actions: ["j"]},
    %{name: "video", deck: "video.exs", actions: ["p"]},
    %{name: "video-at", deck: "video_at.exs", actions: ["j"]},
    %{name: "video-controls", deck: "video_controls.exs", still: true},
    %{name: "video-captions", deck: "video_captions.exs", still: true},
    %{name: "video-external", deck: "video_external.exs", still: true},
    %{name: "chart", deck: "chart.exs", actions: ["j", "j"]},
    %{name: "chart-line", deck: "chart_line.exs", actions: ["j", "j", "j"]},
    %{name: "chart-pie", deck: "chart_pie.exs", still: true},
    %{name: "chart-frames", deck: "chart_frames.exs", actions: ["j", "j"]},
    %{name: "chart-frames-csv", deck: "chart_frames_csv.exs", actions: ["j"]},
    %{name: "chart-grow", deck: "chart_grow.exs", actions: ["j"]},
    %{name: "chart-treemap", deck: "chart_treemap.exs", actions: ["j"]},
    %{name: "chart-sunburst", deck: "chart_sunburst.exs", actions: ["j"]},
    %{name: "chart-voronoi", deck: "chart_voronoi.exs", actions: ["j", "j"]},
    %{name: "chart-sankey", deck: "chart_sankey.exs", actions: ["j", "j", "j"]},
    %{name: "chart-sankey-frames", deck: "chart_sankey_frames.exs", actions: ["j"]},
    %{name: "chart-sankey-funnel", deck: "chart_sankey_funnel.exs", still: true},
    %{name: "chart-sankey-loop", deck: "chart_sankey_loop.exs", still: true},
    %{name: "chart-chord", deck: "chart_chord.exs", actions: ["j", "j", "j", "j", "j"]},
    %{name: "chart-alluvial", deck: "chart_alluvial.exs", actions: ["j", "j", "j"]},
    %{name: "code-window", deck: "code_window.exs", actions: ["j", "j", "j"]},
    %{name: "tree-org", deck: "tree_org.exs", actions: ["j", "j", "j"]},
    %{name: "tree-disk", deck: "tree_disk.exs", actions: ["j", "j"]},
    %{name: "tree-reorg", deck: "tree_reorg.exs", actions: ["j"]},
    %{name: "tree-supervision", deck: "tree_supervision.exs", actions: ["j", "j", "j"]},
    %{
      name: "tree-one-for-one",
      deck: "tree_supervision.exs",
      address: "#2",
      actions: ["j", "j"]
    },
    %{
      name: "tree-one-for-all",
      deck: "tree_supervision.exs",
      address: "#3",
      actions: ["j", "j", "j"]
    },
    %{
      name: "tree-rest-for-one",
      deck: "tree_supervision.exs",
      address: "#4",
      actions: ["j", "j", "j"]
    },
    %{
      name: "tree-dynamic-supervisor",
      deck: "tree_supervision.exs",
      address: "#5",
      actions: ["j", "j", "j", "j", "j"]
    },
    %{
      name: "tree-partition-supervisor",
      deck: "tree_supervision.exs",
      address: "#6",
      actions: ["j", "j", "j", "j"]
    },
    %{name: "graph-graphviz", deck: "graph_graphviz.exs", actions: ["j", "j", "j"]},
    %{name: "graph-d2", deck: "graph_d2.exs", actions: ["j", "j", "j"]},
    %{name: "mermaid-flowchart", deck: "mermaid_flowchart.exs", actions: ["j", "j", "j"]},
    %{name: "mermaid-sequence", deck: "mermaid_sequence.exs", actions: ["j", "j", "j"]},
    %{name: "scatter-services", deck: "scatter_services.exs", actions: ["j", "j", "j"]},
    %{name: "scatter-trend", deck: "scatter_trend.exs", actions: ["j", "j"]},
    %{name: "scatter-frames", deck: "scatter_frames.exs", actions: ["j", "j"]},
    %{name: "waterfall-cash", deck: "waterfall_cash.exs", actions: ["j", "j", "j", "j", "j"]},
    %{name: "waterfall-budget", deck: "waterfall_budget.exs", actions: ["j"]},
    %{name: "waterfall-years", deck: "waterfall_years.exs", actions: ["j"]},
    %{name: "y-combinator", deck: "y_combinator.exs", actions: List.duplicate("j", 15)},
    %{name: "math-parts", deck: "math_parts.exs", actions: ["j", "j"]},
    %{name: "math-lines", deck: "math_lines.exs", actions: List.duplicate("j", 5)},
    %{name: "math-redex", deck: "math_redex.exs", actions: ["j", "j", "j"]},
    %{name: "math-move", deck: "math_move.exs", actions: ["j", "j", "j"]},
    %{name: "math-copy", deck: "math_copy.exs", actions: ["j", "j", "j"]},
    %{name: "math-link", deck: "math_link.exs", actions: ["j", "j", "j"]},
    %{name: "math-each", deck: "math_each.exs", actions: ["j", "j"]},
    %{name: "math-rule", deck: "math_rule.exs", actions: List.duplicate("j", 7)},
    %{name: "math-reduce", deck: "math_reduce.exs", actions: List.duplicate("j", 8)},
    %{
      name: "chart-parallel-sets",
      deck: "chart_parallel_sets.exs",
      actions: ["j", "j", "j", "j", "j"]
    },
    %{name: "chart-levels", deck: "chart_levels.exs", still: true},
    %{name: "chart-tsv", deck: "chart_tsv.exs", still: true},
    %{name: "chart-labels", deck: "chart_labels.exs", still: true},
    %{name: "callout", deck: "callout.exs", actions: ["j", "j"]},
    %{name: "callout-kinds", deck: "callout_kinds.exs", still: true},
    %{name: "accessible", deck: "accessible.exs", actions: ["j", "j", "m", "j", "j"]},
    %{name: "dim-contrast", deck: "dim_contrast.exs", address: "#1.2", still: true},
    %{name: "export-deck", deck: "export_deck.exs", address: "#1.3", still: true},
    %{
      name: "rehearsal",
      deck: "timed_deck.exs",
      address: "?speaker&rehearse",
      actions: [
        "j",
        {:advance, 24_000},
        "j",
        {:advance, 31_000},
        "j",
        {:advance, 18_000},
        "e"
      ],
      still: true
    },
    %{
      name: "timed-deck",
      deck: "timed_deck.exs",
      actions: [
        "j",
        {:advance, 20_000},
        {:advance, 20_000},
        {:advance, 10_000}
      ]
    },
    %{name: "toc", deck: "toc.exs", actions: ["j", "j", "j", "j"]},
    %{name: "toc-recap", deck: "toc_recap.exs", actions: ["j", "j", "j"]},
    %{name: "toc-progress", deck: "toc_progress.exs", address: "#3", still: true},
    %{name: "stat", deck: "stat.exs", actions: ["j", "j"]},
    %{name: "icon", deck: "icon.exs", actions: ["j", "j", "j"]},
    %{name: "morph", deck: "morph.exs", actions: ["j", "k"]},
    %{name: "morph-code", deck: "morph_code.exs", actions: ["j", "k"]},
    %{name: "morph-key", deck: "morph_key.exs", actions: ["j", "k"]},
    %{name: "shape", deck: "shape.exs", actions: ["j"]},
    %{name: "shape-move", deck: "shape_move.exs", actions: ["j", "j"]},
    %{name: "shape-color", deck: "shape_color.exs", actions: ["j", "j"]},
    %{name: "audio", deck: "audio.exs", still: true},
    %{name: "audio-at", deck: "audio_at.exs", actions: ["j"]},
    %{name: "audio-handout", deck: "audio_handout.exs", actions: ["p"], still: true},
    %{name: "qr-code", deck: "qr_code.exs", still: true},
    %{name: "qr-code-at", deck: "qr_code_at.exs", actions: ["j"]},
    %{name: "qr-code-colors", deck: "qr_code_colors.exs", still: true},
    %{name: "footnote", deck: "footnote.exs", still: true},
    %{name: "footnote-at", deck: "footnote_at.exs", actions: ["j", "j"]},
    %{
      name: "footnote-sources",
      deck: "footnote_sources.exs",
      actions: ["p"],
      still: true,
      height: 2160
    },
    %{name: "talk-from-data", deck: "talk_from_data.exs", actions: List.duplicate("j", 5)},
    %{name: "style-heading", deck: "style_heading.exs", actions: ["j"]},
    %{name: "theme-map", deck: "theme_map.exs", actions: ["j", "j"]},
    %{name: "project-root", deck: "project_root.exs", actions: ["j", "j"]},
    %{name: "code-text-groups", deck: "code_text_groups.exs", actions: ["j"]},
    %{name: "code-long-lines", deck: "code_long_lines.exs", still: true},
    %{name: "css-files", deck: "css_files.exs", actions: ["j"]},
    %{name: "theme-variants", deck: "theme_variants.exs", actions: ["t"]},
    %{
      name: "theme-variants-speaker",
      deck: "theme_variants.exs",
      address: "?speaker",
      actions: ["t"]
    },
    %{name: "layout-check", deck: "layout_check.exs", address: "?check", still: true},
    %{name: "check-deck", deck: "check_deck.exs", still: true},
    %{name: "background", deck: "background.exs", actions: ["j", "j"]},
    %{
      name: "backup-slides",
      deck: "backup_slides.exs",
      actions: ["j", "j", "o", "ArrowLeft", "Enter", "j"]
    }
  ]

  # The examples of the presenter pages. The tour deck has ten
  # steps and a talk of ten minutes, so the pace of the speaker view changes
  # at the times below: it is behind from three minutes, and over from ten.
  @presenter [
    %{
      name: "present-keys",
      deck: "tour.exs",
      actions: ["j", "j", "j", "j", "k", "b", "b", "End"]
    },
    %{
      name: "present-help",
      deck: "tour.exs",
      address: "#2",
      actions: ["j", "/", "d", "a", "r", "k"]
    },
    %{
      name: "present-overview",
      deck: "tour.exs",
      address: "#2",
      actions: ["j", "o", "j", "j", "Enter"]
    },
    %{
      name: "present-menu",
      deck: "tour.exs",
      address: "#2",
      actions: ["j", "m", "j", "j", "Enter"]
    },
    %{
      name: "present-speaker",
      deck: "tour.exs",
      address: "?speaker&duration=10#2.1",
      still: true
    },
    %{
      name: "present-pace",
      deck: "tour.exs",
      address: "?speaker&duration=10#2.1",
      actions: ["j", {:advance, 90_000}, {:advance, 150_000}, {:advance, 420_000}]
    },
    %{
      name: "present-laser",
      deck: "tour.exs",
      address: "#2",
      actions: ["j", "l", {:point, 0.33, 0.44}, {:point, 0.5, 0.44}, {:point, 0.67, 0.44}, "j"]
    },
    %{
      name: "present-drawing",
      deck: "tour.exs",
      address: "#2",
      actions: [
        "j",
        "x",
        {:drag, [{0.3, 0.5}, {0.7, 0.5}]},
        "h",
        {:drag, [{0.52, 0.43}, {0.69, 0.43}]},
        "j",
        "c"
      ]
    },
    %{
      name: "present-zoom",
      deck: "tour.exs",
      address: "#5",
      actions: [{:alt_click, 0.5, 0.55}, "Escape"]
    },
    %{name: "present-progress", deck: "short.exs", actions: ["j", "j", "j"]},
    %{
      name: "present-slide-numbers",
      deck: "tour.exs",
      address: "#3",
      actions: ["j"],
      still: true
    },
    %{name: "present-handout", deck: "tour.exs", actions: ["p"], still: true, height: 2160}
  ]

  # The stills of the themes. Each still shows the deck at step 2, with a
  # dimmed item.
  @themes for theme <- Expresso.Palette.Builtin.names(),
              do: %{
                name: "theme-" <> String.replace(Atom.to_string(theme), "_", "-"),
                deck: "showcase.exs",
                theme: theme,
                address: "#1.2",
                still: true
              }

  @defaults %{address: "", actions: [], still: false, height: 720, theme: nil}

  # The theme of each example deck without a `theme` option.
  @rose_pine [dark: :rose_pine_moon, light: :rose_pine_dawn]

  # The example decks with a `theme` option. Each one shows its own theme, so
  # the task records it one time, with the light color scheme.
  @own_theme ~w(background.exs dim_contrast.exs qr_code.exs qr_code_colors.exs
                theme_map.exs theme_variants.exs)

  @doc """
  Return each example, with the path of its deck file
  """
  @spec examples() :: [example()]
  def examples do
    Enum.map(@guides, &example(&1, :guides, "examples/animations")) ++
      Enum.map(@presenter, &example(&1, :presenter, "examples/presenter")) ++
      Enum.map(@themes, &example(&1, :themes, "examples/themes"))
  end

  @doc """
  Return the name of the file of an example in the output directory, for a
  color scheme

  The light scheme gives the name of the example, and the dark scheme adds
  `-dark`.

      iex> example = %{name: "overlay-at", still: false}
      iex> Mix.Tasks.Expresso.Gifs.file(example, :light)
      "overlay-at.gif"
      iex> Mix.Tasks.Expresso.Gifs.file(%{example | still: true}, :dark)
      "overlay-at-dark.png"
  """
  @spec file(example() | map(), Expresso.Recorder.scheme()) :: String.t()
  def file(example, scheme) do
    suffix = if scheme == :dark, do: "-dark", else: ""
    extension = if example.still, do: ".png", else: ".gif"
    example.name <> suffix <> extension
  end

  @doc """
  Return the names of the files of an example in the output directory, one
  for each color scheme
  """
  @spec files(example()) :: [String.t(), ...]
  def files(example), do: Enum.map(example.schemes, &file(example, &1))

  # A theme still and a deck with its own theme keep their theme. Each other
  # deck gets the two variants of Rosé Pine, and the task records it with
  # each color scheme.
  defp example(example, page, directory) do
    example = Map.merge(@defaults, example)

    {theme, schemes} =
      if page == :themes or example.deck in @own_theme,
        do: {example.theme, [:light]},
        else: {@rose_pine, [:light, :dark]}

    %{
      example
      | deck: Path.join(directory, example.deck),
        theme: theme
    }
    |> Map.merge(%{page: page, schemes: schemes})
  end

  @doc false
  @impl Mix.Task
  def run(args) do
    Mix.Task.run("compile")
    {:ok, _apps} = Application.ensure_all_started(:playwright)
    # Playwright logs two debug messages for each call.
    Logger.put_application_level(:playwright, :info)
    {output, names, partition} = parse(args)
    work = Path.join(System.tmp_dir!(), "expresso-gifs-#{System.unique_integer([:positive])}")
    File.mkdir_p!(work)
    File.mkdir_p!(output)

    examples = selected(names, partition)

    # Several examples can share one deck and one theme, and the pair renders
    # one time. A deck of the DSL defines a module, so the task loads each
    # deck file one time for each theme.
    rendered =
      examples
      |> Enum.map(&{&1.deck, &1.theme})
      |> Enum.uniq()
      |> Enum.with_index()
      |> Map.new(fn {{deck, theme} = key, index} ->
        html = Path.join([work, "#{index}", Path.basename(deck, ".exs") <> ".html"])
        render(deck, theme, html)
        {key, html}
      end)

    recorder = Recorder.start()

    try do
      for example <- examples, scheme <- example.schemes do
        html = Map.fetch!(rendered, {example.deck, example.theme})
        url = "file://" <> Path.expand(html) <> example.address
        frames = Recorder.record(recorder, url, example.actions, example.height, scheme)
        path = Path.join(output, file(example, scheme))
        write(path, contents(example, frames))
        Mix.shell().info("#{path}: #{describe(example, frames)}")
      end
    after
      Recorder.stop(recorder)
    end
  end

  # The task writes the HTML file as `Expresso.main/2` does, with the copies of
  # the files of `external` elements next to it. A theme replaces the theme of
  # the deck.
  defp render(deck_file, theme, html) do
    {:ok, deck} = Expresso.load_file(deck_file)
    deck = if theme, do: %{deck | metadata: Map.put(deck.metadata, :theme, theme)}, else: deck
    File.mkdir_p!(Path.dirname(html))
    directory = Expresso.MediaFiles.directory(html)

    {document, copies} =
      Expresso.MediaFiles.collect(directory, fn -> Expresso.Deck.render(deck) end)

    write(html, document)
    :ok = Expresso.MediaFiles.write(copies, html)
  end

  # A still is the last frame, which shows the page after each action.
  defp contents(%{still: true}, frames), do: List.last(frames).png

  defp contents(example, frames) do
    case Gif.encode(frames) do
      {:ok, gif} -> gif
      {:error, message} -> Mix.raise("#{example.name}: #{message}")
    end
  end

  defp describe(%{still: true}, _frames), do: "a still"
  defp describe(_example, frames), do: "#{length(frames)} frames"

  defp parse(args) do
    {options, rest} =
      case OptionParser.parse(args, strict: [partition: :string]) do
        {options, rest, []} -> {options, rest}
        {_options, _rest, [{flag, _value} | _]} -> Mix.raise("unknown option: #{flag}")
      end

    partition = options |> Keyword.get(:partition) |> parse_partition()

    case rest do
      [] -> {"_build/gifs", [], partition}
      [output | names] -> {output, names, partition}
    end
  end

  defp parse_partition(nil), do: nil

  defp parse_partition(text) do
    with [index, count] <- String.split(text, "/"),
         {index, ""} <- Integer.parse(index),
         {count, ""} <- Integer.parse(count),
         true <- count >= 1 and index >= 1 and index <= count do
      {index, count}
    else
      _ -> Mix.raise("invalid partition: #{text}. Use I/N, with 1 <= I <= N.")
    end
  end

  @doc """
  Return the examples of part `index` of `count` parts

  The part holds each example whose position in the list, from 0, has the
  remainder `index - 1` after a division by `count`. The parts of a list
  together hold each example exactly once.
  """
  @spec partition([example()], pos_integer(), pos_integer()) :: [example()]
  def partition(examples, index, count) do
    examples
    |> Enum.with_index()
    |> Enum.filter(fn {_example, position} -> rem(position, count) == index - 1 end)
    |> Enum.map(&elem(&1, 0))
  end

  defp selected(names, partition) do
    chosen =
      case Enum.reject(names, fn name -> Enum.any?(examples(), &(&1.name == name)) end) do
        _ when names == [] -> examples()
        [] -> Enum.filter(examples(), &(&1.name in names))
        unknown -> Mix.raise("unknown example: #{Enum.join(unknown, ", ")}")
      end

    case partition do
      nil -> chosen
      {index, count} -> partition(chosen, index, count)
    end
  end

  # The path is a file in the output directory that the user gives.
  # sobelow_skip ["Traversal.FileModule"]
  defp write(path, contents), do: File.write!(path, contents)
end
