defmodule Expresso.Element.Diagram.Tool do
  @moduledoc """
  Finds and runs the tool that draws a graph, such as Graphviz, or Node for
  the MathML of a formula

  Expresso does not hold the tools. `find/3` looks for the program of a tool. A
  tool that is not present stops the render with a message that names the tool
  and the way to install it.

  `System.cmd/3` cannot return the standard error and the standard output as
  two different texts. Therefore the tool writes the SVG to a file in a private
  directory, and the standard error goes into the standard output. A tool that
  fails stops the render with that output, which holds the message of the
  tool, such as a syntax error and its line. A tool that succeeds can also
  write a warning, such as a color that it does not support. The render does
  not show that warning, so a test does not write to the standard error.

  Graphviz and D2 succeed for a source that holds no graph, such as an empty
  file, and they write no SVG. The render stops for such a source too, with a
  message that names the source. D2 also succeeds for a source with more than
  one board, from `layers`, `scenarios` or `steps`. It then writes a directory
  with one SVG for each board, and the message of the render tells the cause.
  """

  @typedoc "A tool: its name for the user, its program and its variable of the environment"
  @type t :: %{name: String.t(), program: String.t(), variable: String.t(), install: String.t()}

  @typedoc """
  The thing that a tool draws, for a message: the path of a diagram, or
  `{:subject, text}` with the words of the message, such as
  `{:subject, "the formulas of the deck"}`
  """
  @type subject :: Path.t() | {:subject, String.t()}

  @doc """
  Find the program of a tool

  The variable of the tool in `env`, such as `EXPRESSO_DOT`, gives the path
  of the program. Without the variable, the function looks for the program
  on the `PATH`. `src` is the path of the source or a subject, for the
  message.
  """
  @spec find(t(), subject(), %{String.t() => String.t()}) ::
          {:ok, Path.t()} | {:error, String.t()}
  def find(tool, src, env \\ System.get_env()) do
    case env[tool.variable] do
      nil -> on_path(tool, src)
      path -> given(tool, path)
    end
  end

  defp on_path(tool, src) do
    case System.find_executable(tool.program) do
      nil ->
        {:error,
         "#{subject(src)} needs #{tool.name}, and the render does not find " <>
           "`#{tool.program}` on the path. Install #{tool.name} from #{tool.install}, " <>
           "or give its path in #{tool.variable}"}

      path ->
        {:ok, path}
    end
  end

  @doc """
  The identity of the program of a tool, for the key of a cache

  The identity is the path of the program and the time and the size of its
  file, so a new version of the tool gives a new identity. The function
  returns `nil` for a tool that is not present.
  """
  @spec identity(t(), subject()) :: {Path.t(), integer(), non_neg_integer()} | nil
  def identity(tool, src) do
    with {:ok, path} <- find(tool, src),
         {:ok, %File.Stat{mtime: mtime, size: size}} <- File.stat(path, time: :posix) do
      {path, mtime, size}
    else
      _other -> nil
    end
  end

  defp given(tool, path) do
    if File.regular?(path),
      do: {:ok, path},
      else: {:error, "#{tool.variable} gives #{path}, and that file does not exist"}
  end

  @doc """
  Run a tool, and return the SVG that it writes

  `command` is a function that takes the private directory of the run and
  returns the arguments of the program and its variables of the environment.
  The tool writes its result to `output` in that directory, `graph.svg` by
  default, and the function returns the text of that file. `files` go into the
  directory before the run, such as the files of a font. The function raises an
  `ArgumentError` for a tool that is not present, for a tool that fails, and
  for a tool that succeeds and writes no file, an empty file or a directory.
  """
  @spec run!(
          t(),
          subject(),
          (Path.t() -> {[String.t()], [{String.t(), String.t()}]}),
          [{String.t(), binary()}],
          String.t()
        ) :: String.t()
  # The program comes from the `PATH` or from the variable of the tool, and
  # System.cmd/3 starts no shell, so no shell reads the arguments. Each file is
  # in a private directory of this run.
  # sobelow_skip ["CI.System", "Traversal"]
  def run!(tool, src, command, files \\ [], output \\ "graph.svg") do
    program =
      case find(tool, src) do
        {:ok, program} -> program
        {:error, message} -> raise ArgumentError, message
      end

    private_dir = Expresso.PrivateDir.open!("graph")

    try do
      for {name, bytes} <- files, do: File.write!(Path.join(private_dir.path, name), bytes)
      {args, env} = command.(private_dir.path)

      case System.cmd(program, args, stderr_to_stdout: true, env: env) do
        {message, 0} ->
          result!(tool, src, Path.join(private_dir.path, output), message)

        {message, status} ->
          raise ArgumentError,
                "#{tool.name} did not draw #{subject(src)}, and it ended with the " <>
                  "status #{status}:\n\n#{String.trim(message)}"
      end
    after
      Expresso.PrivateDir.close(private_dir)
    end
  end

  # The text of the file that the tool wrote. The path is in the private
  # directory of this run.
  # sobelow_skip ["Traversal"]
  defp result!(tool, src, path, message) do
    text = if File.exists?(path), do: File.read!(path), else: ""

    cond do
      text != "" -> text
      boards?(path) -> raise ArgumentError, boards(tool, src)
      true -> raise ArgumentError, no_result(tool, src, message)
    end
  end

  defp no_result(tool, src, message) do
    output =
      case String.trim(message) do
        "" -> ""
        text -> " The output of #{tool.name}:\n\n#{text}"
      end

    "#{tool.name} did not draw #{subject(src)}. It ended with the status 0, and it wrote " <>
      "no result.#{cause(src)}#{output}"
  end

  # D2 writes `graph.svg` for a source with one board. For a source with more
  # boards, it writes a file for each board into the directory `graph`, such as
  # `graph/index.svg` and `graph/x.svg`.
  defp boards?(path), do: path |> Path.rootname() |> File.dir?()

  defp boards(tool, src) do
    "#{tool.name} did not draw #{subject(src)}, because its source has more than one board. " <>
      "A diagram takes a source with one board, so the source takes no `layers`, `scenarios` " <>
      "or `steps`. Put each board into a file of its own."
  end

  # The cause is only probable.
  defp cause({:subject, _text}), do: ""
  defp cause(_src), do: " The probable cause is that the source is empty or holds no graph."

  defp subject({:subject, text}), do: text
  defp subject(src), do: "the diagram \"#{src}\""
end
