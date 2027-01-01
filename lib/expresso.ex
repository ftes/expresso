defmodule Expresso do
  @moduledoc """
  Expresso makes one HTML document from a deck

  A deck comes from one of two input paths. A module declares a deck with the
  DSL of this module, or a script makes an `Expresso.Deck` struct with the
  functions of `Expresso.Builder`. The two paths use the same transformers and
  verifiers. `to_deck/1` accepts the value of either path.

  `main/2` is the entry point of the command `mix expresso <input> [output]`.

  `docs/architecture.md` gives the render pipeline, the templates and the
  elements.
  """
  use Spark.Dsl,
    default_extensions: [extensions: Expresso.Extension]

  # The `node` entity of a tree and of a chart of flows has the name of
  # `Kernel.node/1`, so a call such as `node "Ben"` would name two functions.
  # A deck module does not use the node of the Erlang runtime, so it does not
  # import that function.
  defmacro __using__(opts) do
    dsl = super(opts)

    quote do
      unquote(dsl)
      import Kernel, except: [node: 1]
      import Expresso.Element.Hierarchy, only: [branch: 1]
    end
  end

  @doc """
  Make a deck from a module that uses the DSL
  """
  @spec parse(module()) :: Expresso.Deck.t()
  def parse(module), do: from_dsl_state(module.spark_dsl_config())

  @doc """
  Make a deck from the state of the DSL

  The state comes from a module that uses the DSL, or from
  `Expresso.Builder.deck/2`. The transformers of the DSL already ran on it.
  """
  @spec from_dsl_state(map()) :: Expresso.Deck.t()
  def from_dsl_state(state) do
    option = &Spark.Dsl.Transformer.get_option(state, [:deck], &1, &2)

    slides =
      state
      |> Spark.Dsl.Transformer.get_entities([:deck])
      |> Enum.map(&Expresso.Slide.put_options_in_metadata/1)

    metadata = %{
      progress: option.(:progress, true),
      handout: option.(:handout, :all),
      print_notes: option.(:print_notes, true),
      slide_numbers: option.(:slide_numbers, false),
      duration: option.(:duration, nil),
      transition: option.(:transition, :fade),
      morph: option.(:morph, :auto),
      lang: option.(:lang, "en"),
      effect: option.(:effect, :fade),
      speed: option.(:speed, nil),
      easing: option.(:easing, nil),
      css: option.(:css, nil),
      theme: option.(:theme, :default),
      math_font: option.(:math_font, Expresso.Element.Math.Font.default())
    }

    # The templates and the renderer read a key when it is present, so the key
    # is present only for an option that the deck gives.
    given =
      [:template, :slide_template, :root, :dim_contrast, :dim_graphic_opacity, :window] ++
        [:handout_hidden, :background, :advance, :loop, :external, :description, :author] ++
        [:url, :card, :favicon, :robots, :scale]

    metadata =
      Enum.reduce(given, metadata, fn key, metadata ->
        case option.(key, nil) do
          nil -> metadata
          template -> Map.put(metadata, key, template)
        end
      end)

    :name
    |> option.(nil)
    |> Expresso.Deck.new(metadata, slides)
    |> Expresso.Deck.number_slides()
  end

  @doc """
  Make a deck from the value of an input script

  An input script returns one of three values. It returns a deck, or a module that
  uses the DSL, or the tuple of a `defmodule` expression.
  """
  @spec to_deck(term()) :: {:ok, Expresso.Deck.t()} | {:error, String.t()}
  def to_deck(%Expresso.Deck{} = deck), do: {:ok, deck}

  def to_deck({:module, module, _binary, _result}), do: to_deck(module)

  def to_deck(module) when is_atom(module) do
    if dsl_module?(module) do
      {:ok, parse(module)}
    else
      {:error, unknown_input_message()}
    end
  end

  def to_deck(_value), do: {:error, unknown_input_message()}

  @doc """
  Make a deck from the value of an input script, or raise an error

  The function accepts the same values as `to_deck/1`. For a value that is not a
  deck, it raises an `ArgumentError` with the message of `to_deck/1`.
  """
  @spec to_deck!(term()) :: Expresso.Deck.t()
  def to_deck!(input), do: input |> to_deck() |> Shoddy.Result.unwrap!(& &1)

  @doc """
  Render a deck to an HTML file, and return the path of the file

  `input` takes the same values as `to_deck/1`. A script that declares a deck can
  call `write!(MyDeck)` as its last line, such as a script for `Mix.install/2`.

  Without the `:output` option, the file goes next to the `.exs` file that
  declares the module, with the extension `.html`. A deck struct, or a module
  from a different source, such as IEx or a `.ex` file, needs the `:output`
  option. A file of an element with `external true` goes into a directory next
  to the HTML file, as with `mix expresso`.

  With `:pdf`, `:png` or `:card`, the function also exports the deck, as
  `mix expresso --pdf` does, and it prints a line for each export. With `:check`,
  the function checks the deck, as `mix expresso --check` does, and it prints the
  report. `:check` does not go with `:pdf`, `:png` or `:card`. The function does not
  run the script again, so a script can call it with each option.

  A relative path in `:output`, `:pdf`, `:png` or `:card` goes from the current directory.
  The default HTML file goes next to the `.exs` file. In a script, use
  `Path.join(__DIR__, "deck.pdf")` to put a file next to the script.

  The function raises an `ArgumentError` for a bad option. It raises a
  `RuntimeError` when it cannot write a file, when an export fails, or when the
  report of the check has a problem.

  ## Options

    * `:output` - the path of the HTML file.
    * `:pdf` - the path of a PDF, as `--pdf`.
    * `:pdf_pages` - `:slides` or `:handout`, as `--pdf-pages`. The default is `:slides`.
    * `:pdf_steps` - `:selected` or `:all`, as `--pdf-steps`. The default is `:selected`.
    * `:pdf_paper` - `:a4` or `:letter`, as `--pdf-paper`. The default is `:a4`.
    * `:png` - the directory of the PNG files, as `--png`.
    * `:png_steps` - `:last` or `:all`, as `--png-steps`. The default is `:last`.
    * `:card` - the path of the picture of a link preview, as `--card`.
    * `:card_slide` - the number of the slide of the card, as `--card-slide`. The
      default is 1.
    * `:size` - the size of the page as `{width, height}` in pixels, as `--size`. The
      default is `{1920, 1080}`.
    * `:check` - the level of the check, as `--check`: `:basic`, `:layout`, `:a11y` or
      `:browser`.
  """
  @spec write!(term(), keyword()) :: Path.t()
  def write!(input, options \\ []) do
    defaults = Expresso.Export.defaults()
    options = Keyword.validate!(options, [:output, check: nil] ++ Map.to_list(defaults))
    validate_choices!(options)
    export = Map.new(Keyword.take(options, Map.keys(defaults)))
    exports? = Enum.any?([export.pdf, export.png, export.card])

    if options[:check] && exports? do
      raise ArgumentError, ":check does not go with :pdf, :png or :card"
    end

    deck = to_deck!(input)
    output = options[:output] || default_output!(input)

    cond do
      exports? ->
        export!(deck, output, export)

      options[:check] ->
        check!(deck, output, options[:check], if(export.size, do: [export.size], else: []))

      true ->
        write_html!(deck, output)
    end

    output
  end

  # The values that each option of `write!/2` with a choice takes.
  @choices [
    pdf_pages: [:slides, :handout],
    pdf_steps: [:selected, :all],
    pdf_paper: [:a4, :letter],
    png_steps: [:last, :all],
    check: [nil, :basic, :layout, :a11y, :browser]
  ]

  defp validate_choices!(options) do
    for {key, values} <- @choices, options[key] not in values do
      raise ArgumentError,
            "#{inspect(key)} takes one of #{inspect(values)}, not #{inspect(options[key])}"
    end

    validate_card_slide!(options[:card_slide])
    validate_size!(options[:size])
  end

  defp validate_card_slide!(slide) when is_integer(slide) and slide > 0, do: :ok

  defp validate_card_slide!(slide) do
    raise ArgumentError, ":card_slide takes a positive integer, not #{inspect(slide)}"
  end

  defp validate_size!(nil), do: :ok

  defp validate_size!({width, height} = size) do
    limits = Expresso.CommandLine.size_limits()

    if is_integer(width) and is_integer(height) and width in limits and height in limits do
      :ok
    else
      invalid_size!(size)
    end
  end

  defp validate_size!(size), do: invalid_size!(size)

  defp invalid_size!(size) do
    limits = Expresso.CommandLine.size_limits()

    raise ArgumentError,
          ":size takes nil or a tuple {width, height} of integers from #{limits.first} " <>
            "to #{limits.last}, not #{inspect(size)}"
  end

  defp write_html!(deck, output) do
    directory = Expresso.MediaFiles.directory(output)

    {html, files} =
      Expresso.MediaFiles.collect(directory, fn -> Expresso.Deck.render(deck) end)

    with :ok <- write_file(html, output),
         :ok <- Expresso.MediaFiles.write(files, output) do
      :ok
    else
      {:error, message} -> raise message
    end
  end

  defp export!(deck, output, export) do
    case Expresso.Export.export_deck(deck, output, export) do
      {:ok, lines} -> Enum.each(lines, &IO.puts/1)
      {:error, message} -> raise message
    end
  end

  defp check!(deck, output, level, sizes) do
    case Expresso.Check.check_deck(deck, output, level, sizes) do
      {:ok, %{text: text, problems: 0}} ->
        IO.write(text)

      {:ok, %{text: text}} ->
        IO.write(text)
        raise "The check of #{output} found problems. The report gives each problem."

      {:error, message} ->
        raise message
    end
  end

  defp default_output!({:module, module, _binary, _result}), do: default_output!(module)

  defp default_output!(module) when is_atom(module) do
    source = to_string(module.module_info(:compile)[:source])

    if Path.extname(source) == ".exs" and File.regular?(source) do
      Path.rootname(source) <> ".html"
    else
      raise ArgumentError,
            "#{inspect(module)} does not come from an .exs file. Give the :output option."
    end
  end

  defp default_output!(%Expresso.Deck{}) do
    raise ArgumentError, "A deck struct has no .exs file. Give the :output option."
  end

  defp dsl_module?(module) do
    Code.ensure_loaded?(module) and function_exported?(module, :spark_is, 0) and
      module.spark_is() == __MODULE__
  end

  defp unknown_input_message do
    "The input file must return an Expresso.Deck struct, or a module that uses Expresso"
  end

  @doc """
  Load all the custom deck and slide templates
  """
  @spec load_templates() :: :ok
  def load_templates do
    templates = Path.wildcard("./priv/templates/{decks,slides}/*.exs")

    Kernel.ParallelCompiler.compile(templates, return_diagnostics: true)

    :ok
  end

  @doc """
  Make an HTML document from an input script

  The function writes the HTML to `output_path`. With `nil` or `-` as the output
  path, the function writes the HTML to the standard output. With `-` as the
  input path, the function reads the script from the standard input.

  With `nil` as the input path, the function writes the usage text to the
  standard error and returns an error tuple. The commands do not give `nil`:
  `Expresso.CommandLine` writes the usage text for a command with no argument.

  For each other error, the function writes the message to the standard error
  and returns an error tuple. The standard output then holds no text. A failed
  write of the output file is an error too.

  An `image`, a `video` or an `audio` element with `external true` keeps its file in a
  directory next to the output file, such as `talk_files/` for `talk.html`.
  The function writes each such file after the document.
  `Expresso.MediaFiles` gives the rules.

  When the standard output closes before the function writes all the HTML, as
  for `| head`, the function returns `{:error, :closed}` and writes no message.
  """
  @spec main(Path.t() | nil, Path.t() | nil) :: :ok | {:error, String.t() | :closed}
  def main(input_path, output_path \\ nil)

  def main(nil, _output_path), do: error(Expresso.CommandLine.usage("mix expresso"))

  def main(input_path, output_path) do
    # An `image`, a `video` or an `audio` element with `external true` keeps its file next
    # to the output file. The standard output has no directory for it, and
    # the render then raises an error that names the option.
    file = if output_path not in [nil, "-"], do: output_path
    directory = if file, do: Expresso.MediaFiles.directory(file)

    with {{:ok, rendered}, files} <-
           Expresso.MediaFiles.collect(directory, fn -> render_input(input_path) end),
         :ok <- output(rendered, output_path),
         :ok <- Expresso.MediaFiles.write(files, file) do
      :ok
    else
      {{:error, message}, _files} -> error(message)
      {:error, :closed} = closed -> closed
      {:error, message} -> error(message)
    end
  end

  @doc """
  Make the HTML document of an input file, and give it

  The function gives `{:ok, html}`, or `{:error, message}` for a file that it
  cannot find or render. An exception, an exit or a throw of the script also
  gives an error tuple, so the function does not raise. The function writes
  nothing. `Expresso.Watch` renders the deck with this function after each
  change.
  """
  @spec render_file(Path.t()) :: {:ok, String.t()} | {:error, String.t()}
  def render_file(input_path) do
    render_input(input_path)
  catch
    kind, reason -> {:error, Exception.format_banner(kind, reason, __STACKTRACE__)}
  end

  @doc """
  Read an input file, and return its deck

  The function returns `{:ok, deck}`, or `{:error, message}` for a file that it
  cannot find, or for a script that does not return a deck. With `-` as the
  path, the function reads the script from the standard input. An exception,
  an exit or a throw of the script also returns an error tuple.
  `Expresso.Check` reads the deck with this function.
  """
  @spec load_file(Path.t()) :: {:ok, Expresso.Deck.t()} | {:error, String.t()}
  def load_file(input_path) do
    load_input(input_path)
  catch
    kind, reason -> {:error, Exception.format_banner(kind, reason, __STACKTRACE__)}
  end

  defp render_input(input_path) do
    with {:ok, deck} <- load_input(input_path), do: {:ok, Expresso.Deck.render(deck)}
  end

  defp load_input("-") do
    case IO.read(:stdio, :eof) do
      {:error, reason} ->
        {:error, "Couldn't read the standard input: #{:file.format_error(reason)}"}

      # Empty input gives `:eof`, and an empty script gives `nil`.
      :eof ->
        to_deck(evaluate_deck_source(""))

      source ->
        to_deck(evaluate_deck_source(source))
    end
  end

  defp load_input(input_path) do
    case File.stat(input_path) do
      {:ok, _stat} -> to_deck(evaluate_deck_file(input_path))
      _ -> {:error, "Couldn't find input file"}
    end
  end

  # When the reader of the standard output stops, as `| head` does, the writer
  # of the VM gets `epipe` and stops. `IO.puts/1` then raises `:terminated`.
  defp output(rendered, nil) do
    ignore_closed_stdout_report()
    IO.puts(rendered)
  rescue
    error in ErlangError ->
      if error.original == :terminated,
        do: {:error, :closed},
        else: reraise(error, __STACKTRACE__)
  end

  defp output(rendered, "-"), do: output(rendered, nil)

  defp output(rendered, output_path), do: write_file(rendered, output_path)

  defp write_file(rendered, output_path) do
    case write_to_file(rendered, output_path) do
      :ok -> :ok
      {:error, reason} -> {:error, "Couldn't write output file: #{:file.format_error(reason)}"}
    end
  end

  defp error(message) do
    IO.puts(:stderr, message)
    {:error, message}
  end

  # In `mix expresso`, OTP logs "Writer crashed (epipe)" when the reader of the
  # standard output stops. The default handler of the logger then fails to
  # write to the standard output, and it writes a second message. This filter
  # drops that one report, so a closed standard output gives no message.
  defp ignore_closed_stdout_report do
    filter = {&__MODULE__.closed_stdout_filter/2, []}

    case :logger.add_primary_filter(:expresso_closed_stdout, filter) do
      :ok -> :ok
      {:error, {:already_exist, :expresso_closed_stdout}} -> :ok
    end
  end

  @doc false
  @spec closed_stdout_filter(:logger.log_event(), term()) :: :logger.filter_return()
  def closed_stdout_filter(
        %{meta: %{mfa: {:user_drv, _, _}}, msg: {~c"Writer crashed (~p)", [:epipe]}},
        _extra
      ),
      do: :stop

  def closed_stdout_filter(_event, _extra), do: :ignore

  # sobelow_skip ["RCE"]
  defp evaluate_deck_file(input_path) do
    input_path |> Code.eval_file() |> elem(0)
  end

  # The script of the standard input. A warning or an error of the compiler
  # names the file "stdin".
  # sobelow_skip ["RCE"]
  defp evaluate_deck_source(source) do
    source |> Code.eval_string([], file: "stdin") |> elem(0)
  end

  # sobelow_skip ["Traversal"]
  defp write_to_file(rendered, output_path) do
    File.write(output_path, rendered)
  end
end
