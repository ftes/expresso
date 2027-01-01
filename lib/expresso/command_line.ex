defmodule Expresso.CommandLine do
  @moduledoc """
  Reads and runs the command line of `mix expresso`

  The command takes these arguments:

      <input> [output] [--watch [--port <port>] | --check[=<level>] [--size <size>]...]
              [--pdf <file> [--pdf-pages <pages>] [--pdf-steps all] [--pdf-paper <paper>]]
              [--png <directory> [--png-steps all]] [--size <size>]
              [--card <file> [--card-slide <number>]]
              [--help | -h] [--version] [--install-check-tools]

  `parse/1` reads the arguments, and `run/3` runs them. `Mix.Tasks.Expresso`
  calls `run/3`.
  """

  # The version in `mix.exs`. The value comes in at compile time, so a release
  # with no `Mix` also has it.
  @version Mix.Project.config()[:version]

  # The levels of `--check`. Each level runs the checks of the level before it.
  @check_levels %{"layout" => :layout, "a11y" => :a11y, "browser" => :browser}

  # The port of the watch mode without `--port`. Phoenix uses 4000, so a
  # Phoenix application and a deck can run at the same time.
  @default_port 4100

  # The options of the export that take a value.
  @export_options ~w(--pdf --pdf-pages --pdf-steps --pdf-paper --png --png-steps --card
                     --card-slide)

  @doc """
  Read the arguments of a command line

  The function returns the first of these results that applies:

    * `:help` for `--help` or `-h` in any position.
    * `:version` for `--version` in any position.
    * `:install_check_tools` for `--install-check-tools` alone. With another
      argument, the option is an error.
    * `{:error, message}` for an unknown option, a third path, a bad
      `--port` or a bad level of `--check`. Each argument that starts with
      `-` is an option, except `-` alone. `--port` without `--watch` is an
      error too, and so is `--check` with `--watch`. An output path that
      names the input file is an error in each mode, because the HTML would
      replace the deck. A link to the input file is such a path too.
    * `{:check, level, input, output, sizes}` for `--check`. The level is
      `:basic` for `--check`, `:layout` for `--check=layout`, `:a11y` for
      `--check=a11y` and `:browser` for `--check=browser`. The check needs an
      input, and it writes its report to the standard output, so `-` is an
      error for the output. `sizes` holds a tuple `{width, height}` for each
      `--size 1280x720` or `--size=1280x720`, in sequence, and it is `[]`
      without the option. `--size` needs a browser level.
    * `{:export, input, output, options}` for `--pdf`, `--png` or `--card`.
      `options` holds the options of `Expresso.Export`: the path of the PDF,
      the directory of the PNG files, the path of the card, and the values of
      `--pdf-pages`, `--pdf-steps`, `--pdf-paper`, `--png-steps`,
      `--card-slide` and `--size`. The export needs an input, and it writes a
      line for each export to the standard output, so `-` is an error for the
      output. `--watch` and `--check` are errors with an export, and so is a
      second `--size`. The card always has 1200 × 630 pixels, so `--size`
      needs `--pdf` or `--png`.
    * `{:watch, input, output, port}` for `--watch`. The port comes from
      `--port 4200` or `--port=4200`, and it is 4100 without that option. The
      watch mode needs an input file, and it does not write to the standard
      output, so `-` is an error for either path.
    * `{:paths, input, output}` otherwise. A missing path is `nil`, and `-`
      gives the standard input or the standard output.

  A path that starts with `-` needs a directory in front of it, such as
  `./-deck.exs`.

      iex> Expresso.CommandLine.parse(["deck.exs", "deck.html"])
      {:paths, "deck.exs", "deck.html"}

      iex> Expresso.CommandLine.parse(["deck.exs", "--watch"])
      {:watch, "deck.exs", nil, 4100}

      iex> Expresso.CommandLine.parse(["deck.exs", "deck.html", "--watch", "--port", "4200"])
      {:watch, "deck.exs", "deck.html", 4200}

      iex> Expresso.CommandLine.parse(["deck.exs", "--check=layout"])
      {:check, :layout, "deck.exs", nil, []}

      iex> Expresso.CommandLine.parse(["deck.exs", "--check=layout", "--size", "1280x720"])
      {:check, :layout, "deck.exs", nil, [{1280, 720}]}

      iex> {:export, "deck.exs", nil, options} =
      ...>   Expresso.CommandLine.parse(["deck.exs", "--pdf", "deck.pdf", "--size", "1280x720"])
      iex> {options.pdf, options.pdf_pages, options.size}
      {"deck.pdf", :slides, {1280, 720}}

      iex> {:export, "deck.exs", "deck.html", options} =
      ...>   Expresso.CommandLine.parse(["deck.exs", "deck.html", "--png=slides", "--png-steps", "all"])
      iex> {options.png, options.png_steps}
      {"slides", :all}

      iex> {:export, "deck.exs", nil, options} =
      ...>   Expresso.CommandLine.parse(["deck.exs", "--card", "card.png", "--card-slide", "3"])
      iex> {options.card, options.card_slide}
      {"card.png", 3}

      iex> Expresso.CommandLine.parse(["deck.exs", "--pdf-pages", "handout"])
      {:error, "--pdf-pages needs --pdf"}

      iex> Expresso.CommandLine.parse(["deck.exs", "-h"])
      :help

      iex> Expresso.CommandLine.parse(["--version"])
      :version

      iex> Expresso.CommandLine.parse(["--install-check-tools"])
      :install_check_tools

      iex> Expresso.CommandLine.parse(["--verbose"])
      {:error, "Unknown option: --verbose"}

      iex> Expresso.CommandLine.parse(["deck.exs", "deck.html", "notes.html"])
      {:error, "Unexpected argument: notes.html"}
  """
  @spec parse([String.t()]) ::
          :help
          | :version
          | :install_check_tools
          | {:paths, String.t() | nil, String.t() | nil}
          | {:watch, String.t(), String.t() | nil, :inet.port_number()}
          | {:check, Expresso.Check.level(), String.t(), String.t() | nil,
             [Expresso.Check.size()]}
          | {:export, String.t(), String.t() | nil, Expresso.Export.options()}
          | {:error, String.t()}
  def parse(args) do
    cond do
      Enum.any?(args, &(&1 in ["--help", "-h"])) ->
        :help

      "--version" in args ->
        :version

      args == ["--install-check-tools"] ->
        :install_check_tools

      "--install-check-tools" in args ->
        {:error, "--install-check-tools takes no other argument"}

      true ->
        options = %{
          watch: false,
          port: nil,
          check: nil,
          sizes: [],
          export: Expresso.Export.defaults(),
          given: []
        }

        args |> take_options(options, []) |> command()
    end
  end

  # Take `--watch`, `--port`, `--check`, `--size` and the options of the
  # export out of the arguments. The other arguments keep their order.
  defp take_options(["--watch" | rest], options, args),
    do: take_options(rest, %{options | watch: true}, args)

  defp take_options(["--port", value | rest], options, args),
    do: take_port(value, rest, options, args)

  defp take_options(["--port"], _options, _args), do: {:error, "--port needs a number"}

  defp take_options(["--port=" <> value | rest], options, args),
    do: take_port(value, rest, options, args)

  defp take_options(["--check" | rest], options, args),
    do: take_options(rest, %{options | check: :basic}, args)

  defp take_options(["--check=" <> level | rest], options, args) do
    case Map.fetch(@check_levels, level) do
      {:ok, level} -> take_options(rest, %{options | check: level}, args)
      :error -> {:error, "Unknown level of --check: #{level}. Give layout, a11y or browser."}
    end
  end

  defp take_options(["--size", value | rest], options, args),
    do: take_size(value, rest, options, args)

  defp take_options(["--size"], _options, _args),
    do: {:error, "--size needs a width and a height, such as 1280x720"}

  defp take_options(["--size=" <> value | rest], options, args),
    do: take_size(value, rest, options, args)

  defp take_options([name, value | rest], options, args) when name in @export_options,
    do: take_export(name, value, rest, options, args)

  defp take_options([name], _options, _args) when name in @export_options,
    do: {:error, "#{name} needs a value"}

  defp take_options([arg | rest], options, args) do
    case String.split(arg, "=", parts: 2) do
      [name, value] when name in @export_options -> take_export(name, value, rest, options, args)
      _other -> take_options(rest, options, [arg | args])
    end
  end

  defp take_options([], options, args), do: {options, Enum.reverse(args)}

  defp take_port(value, rest, options, args) do
    case Integer.parse(value) do
      {port, ""} when port in 1..65_535 -> take_options(rest, %{options | port: port}, args)
      _other -> {:error, "Invalid port: #{value}"}
    end
  end

  @size_limits 200..8000

  @doc """
  Return the range of pixels that each side of a `--size` can have
  """
  @spec size_limits() :: Range.t()
  def size_limits, do: @size_limits

  # A size of the window, such as `1280x720`. Each side is in `size_limits/0`.
  defp take_size(value, rest, options, args) do
    with [width, height] <- String.split(value, ["x", "×"]),
         {width, ""} when width in @size_limits <- Integer.parse(width),
         {height, ""} when height in @size_limits <- Integer.parse(height) do
      take_options(rest, %{options | sizes: options.sizes ++ [{width, height}]}, args)
    else
      _other ->
        {:error,
         "Invalid size: #{value}. Give a width and a height from " <>
           "#{@size_limits.first} to #{@size_limits.last}, such as 1280x720."}
    end
  end

  # One option of the export. `given` holds the name of each such option,
  # so `mode/3` can find an option with no `--pdf` or no `--png`.
  defp take_export(name, value, rest, options, args) do
    case export_value(name, value) do
      {:ok, key, value} ->
        options = %{
          options
          | export: Map.put(options.export, key, value),
            given: [name | options.given]
        }

        take_options(rest, options, args)

      {:error, message} ->
        {:error, message}
    end
  end

  defp export_value("--pdf", path),
    do: export_path(:pdf, path, "--pdf needs a file, such as deck.pdf")

  defp export_value("--png", path),
    do: export_path(:png, path, "--png needs a directory, such as slides")

  # The card is a PNG file, so a path with a different extension is an error.
  defp export_value("--card", path) do
    case export_path(:card, path, "--card needs a file, such as card.png") do
      {:ok, :card, path} = ok ->
        if path |> Path.extname() |> String.downcase() == ".png",
          do: ok,
          else: {:error, "--card writes a PNG file, so give a path that ends with .png"}

      error ->
        error
    end
  end

  defp export_value("--card-slide", value) do
    case Integer.parse(value) do
      {number, ""} when number > 0 ->
        {:ok, :card_slide, number}

      _other ->
        {:error,
         "Invalid value of --card-slide: #{value}. Give the number of a slide, such as 2."}
    end
  end

  defp export_value("--pdf-pages", "slides"), do: {:ok, :pdf_pages, :slides}
  defp export_value("--pdf-pages", "handout"), do: {:ok, :pdf_pages, :handout}

  defp export_value("--pdf-pages", value),
    do: {:error, "Unknown value of --pdf-pages: #{value}. Give slides or handout."}

  defp export_value("--pdf-paper", "a4"), do: {:ok, :pdf_paper, :a4}
  defp export_value("--pdf-paper", "letter"), do: {:ok, :pdf_paper, :letter}

  defp export_value("--pdf-paper", value),
    do: {:error, "Unknown value of --pdf-paper: #{value}. Give a4 or letter."}

  defp export_value("--pdf-steps", "all"), do: {:ok, :pdf_steps, :all}
  defp export_value("--png-steps", "all"), do: {:ok, :png_steps, :all}

  defp export_value(name, value) when name in ["--pdf-steps", "--png-steps"],
    do: {:error, "Unknown value of #{name}: #{value}. Give all."}

  # A path of the export. The export writes no file to the standard output,
  # and a value that starts with `-` is an option with no path in front of it.
  defp export_path(_key, "", message), do: {:error, message}
  defp export_path(_key, "-" <> _rest, message), do: {:error, message}
  defp export_path(key, path, _message), do: {:ok, key, path}

  # Make the result of `parse/1` from the watch options and the other
  # arguments.
  defp command({:error, _message} = error), do: error

  defp command({options, args}) do
    cond do
      option = Enum.find(args, &option?/1) -> {:error, "Unknown option: #{option}"}
      length(args) > 2 -> {:error, "Unexpected argument: #{Enum.at(args, 2)}"}
      same_file?(args) -> {:error, "The output file is the input file"}
      true -> mode(options, Enum.at(args, 0), Enum.at(args, 1))
    end
  end

  # An output path that names the input file replaces the deck with its HTML.
  # `-` names the standard input or the standard output, and not a file. A
  # symbolic link, a hard link or a name with different case on macOS can name
  # the input file too, so two files with the same device and inode are the
  # same file. Windows gives the inode 0 for each file, so the inode does not
  # count there.
  defp same_file?([input, output]) when input != "-" and output != "-",
    do: Path.expand(input) == Path.expand(output) or same_inode?(input, output)

  defp same_file?(_args), do: false

  defp same_inode?(input, output) do
    with {:ok, %File.Stat{inode: inode, major_device: device}} when inode > 0 <- File.stat(input),
         {:ok, %File.Stat{inode: ^inode, major_device: ^device}} <- File.stat(output) do
      true
    else
      _other -> false
    end
  end

  # The mode of the command, from the options that `take_options/3` found.
  defp mode(%{given: [_ | _]} = options, input, output), do: export(options, input, output)

  defp mode(%{watch: true, check: level}, _input, _output) when level != nil,
    do: {:error, "--check and --watch do not go together"}

  defp mode(%{check: level, sizes: [_ | _]}, _input, _output) when level in [nil, :basic],
    do: {:error, "--size needs --check=layout, --check=a11y, --check=browser, --pdf or --png"}

  defp mode(%{check: level, port: nil, sizes: sizes}, input, output) when level != nil,
    do: check(level, input, output, sizes)

  defp mode(%{watch: true, port: port}, input, output),
    do: watch(input, output, port || @default_port)

  defp mode(%{port: port}, _input, _output) when port != nil,
    do: {:error, "--port needs --watch"}

  defp mode(_options, input, output), do: {:paths, input, output}

  # `-` alone is a path, and each other argument that starts with `-` is an
  # option.
  defp option?("-" <> rest), do: rest != ""
  defp option?(_arg), do: false

  defp watch(input, _output, _port) when input in [nil, "-"],
    do: {:error, "--watch needs an input file"}

  defp watch(_input, "-", _port), do: {:error, "--watch cannot write to the standard output"}
  defp watch(input, output, port), do: {:watch, input, output, port}

  defp check(_level, nil, _output, _sizes), do: {:error, "--check needs an input"}

  defp check(_level, _input, "-", _sizes),
    do: {:error, "--check writes its report to the standard output, so give a file for the HTML"}

  defp check(level, input, output, sizes), do: {:check, level, input, output, sizes}

  # The export. Each option of the PDF needs `--pdf`, `--png-steps` needs
  # `--png`, and `--card-slide` needs `--card`. The export takes one size.
  defp export(%{export: export} = options, input, output) do
    case export_error(options, input, output) do
      nil -> {:export, input, output, %{export | size: List.first(options.sizes)}}
      message -> {:error, message}
    end
  end

  # The first error of an export, or nil.
  defp export_error(options, input, output) do
    first_error([
      {options.watch, "--pdf, --png and --card do not go with --watch or --check"},
      {options.check != nil, "--pdf, --png and --card do not go with --watch or --check"},
      {options.port != nil, "--port needs --watch"},
      {missing(options), missing(options)},
      {length(options.sizes) > 1, "--pdf and --png take one --size"},
      {options.sizes != [] and options.export.pdf == nil and options.export.png == nil,
       "--size needs --check=layout, --check=a11y, --check=browser, --pdf or --png. " <>
         "The card of --card always has 1200 × 630 pixels."},
      {input == nil, "--pdf, --png and --card need an input"},
      {output == "-",
       "--pdf, --png and --card write a line to the standard output, so give a file for the HTML"}
    ])
  end

  # The error of an option of the export that needs a different option, or
  # nil.
  defp missing(%{export: export, given: given}) do
    pdf_options = Enum.filter(given, &(&1 in ["--pdf-pages", "--pdf-steps", "--pdf-paper"]))

    first_error([
      {export.pdf == nil and pdf_options != [], "#{List.last(pdf_options)} needs --pdf"},
      {export.png == nil and "--png-steps" in given, "--png-steps needs --png"},
      {export.card == nil and "--card-slide" in given, "--card-slide needs --card"},
      {export.pdf_pages == :slides and "--pdf-paper" in given,
       "--pdf-paper needs --pdf-pages handout"}
    ])
  end

  # The message of the first pair with a true condition, or nil. Each pair
  # holds a condition and the message of its error.
  defp first_error(pairs),
    do: Enum.find_value(pairs, fn {error?, message} -> if error?, do: message end)

  @doc """
  Run a command line, and return its exit status

  `Mix.Tasks.Expresso` calls this function. `program` is the name of the
  command in the usage text, and `help` is the text for `--help`. For each
  result of `parse/1`:

    * `:help` writes `help` to the standard output. The exit status is 0.
    * `:version` writes the version to the standard output. The exit status
      is 0.
    * `:install_check_tools` calls `Expresso.Check.Tools.install/2`. The exit
      status is 1 for an error, and 0 otherwise.
    * `{:error, message}` writes the message and the usage text to the
      standard error. The exit status is 1.
    * `{:paths, nil, _}` writes the usage text to the standard error. The exit
      status is 1.
    * `{:paths, input, output}` calls `Expresso.main/2`, which writes each
      error message. The exit status is 1 for an error, and 0 otherwise. A
      standard output that closed, as for `| head`, is not an error.
    * `{:watch, input, output, port}` calls `Expresso.Watch.run/3`. That
      function returns only for an error, so the exit status is 1.
    * `{:check, level, input, output, sizes}` calls `Expresso.Check.run/4`. The exit
      status is 1 for a problem or an error, and 0 otherwise.
    * `{:export, input, output, options}` calls `Expresso.Export.run/3`. The
      exit status is 1 for an error, and 0 otherwise.

  The function does not catch an exception from the deck. Mix writes it.
  """
  @spec run([String.t()], String.t(), String.t()) :: 0 | 1
  def run(args, program, help) do
    case parse(args) do
      :help ->
        IO.write(help)
        0

      :version ->
        IO.puts(version())
        0

      :install_check_tools ->
        install_check_tools()

      {:error, message} ->
        IO.puts(:stderr, [message, ?\n, usage(program)])
        1

      {:paths, nil, _output_path} ->
        IO.puts(:stderr, usage(program))
        1

      command ->
        execute(command)
    end
  end

  # Run a command with an input, and return its exit status.
  defp execute({:paths, input_path, output_path}),
    do: input_path |> Expresso.main(output_path) |> status()

  # The watch mode returns only for an error, and it writes the message.
  defp execute({:watch, input_path, output_path, port}) do
    {:error, _message} = Expresso.Watch.run(input_path, output_path, port: port)
    1
  end

  defp execute({:check, level, input_path, output_path, sizes}),
    do: Expresso.Check.run(input_path, output_path, level, sizes)

  defp execute({:export, input_path, output_path, options}),
    do: Expresso.Export.run(input_path, output_path, options)

  defp install_check_tools do
    case Expresso.Check.Tools.install() do
      :ok ->
        0

      {:error, message} ->
        IO.puts(:stderr, message)
        1
    end
  end

  defp status(:ok), do: 0
  defp status({:error, :closed}), do: 0
  defp status({:error, _message}), do: 1

  @doc """
  Return the usage text of a command with the name `program`

      iex> Expresso.CommandLine.usage("mix expresso")
      "Usage: mix expresso <input> [output]"
  """
  @spec usage(String.t()) :: String.t()
  def usage(program), do: "Usage: #{program} <input> [output]"

  @doc """
  Return the text for `--version`: the name and the version of Expresso
  """
  @spec version() :: String.t()
  def version, do: "Expresso #{@version}"
end
