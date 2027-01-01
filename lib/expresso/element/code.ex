defmodule Expresso.Element.Code do
  @moduledoc """
  Defines an element that shows source code

  The `code` entity takes the name of the language as its optional first
  argument. The `text` option holds the source, or the `src` option gives the
  path of a file that holds it. `Expresso.Highlight` makes the markup of each
  line at render time. `Expresso.Highlight.languages/0` returns the names of
  the languages.

  The `src` option takes a relative path, as for an image. The path is
  relative to the working directory of the command or to the `root` option of
  the deck. `build/1` reads the file through `Expresso.DeckFile`, so the watch
  mode renders the deck again after a change to the file.

  The `lines` option takes a range of lines in the file, such as
  `3086..3095`, and the element then shows only those lines. It can also take
  a start text and an end text, such as `[from: "def start(", to: "\\n  end"]`.
  The excerpt then starts at the line of the start text and ends at the line
  of the end text. Therefore, a change above the excerpt does not move it.
  `to: :block` in place of an end text ends the excerpt at the end of the
  block that the start line opens.

  Each line has a number. The first line of the text is line 1. With `src`,
  the number of a line is its number in the file, so the first line of
  `lines: 3086..3095` is line 3086.

  The `reveal` option shows the lines in groups, one group at each step.
  `build/1` makes one `Expresso.Element.Lines` child for each item of the
  option, with the specification `[from: :next]`. The transformer then gives
  each group its steps, as it does for the items of a list. A line that is in
  no group shows at each step. A hidden line keeps its space, so the block
  does not move when a group shows.

  A group of `reveal` or `highlight` can also be texts, such as
  `[from: "let hit", to: "return hit;"]`, in the form of the `lines` option.
  The group then holds the lines from the line of the start text to the line
  of the end text, inside the text of the element. A group with only `from`
  is the line of the start text. A group with `to: :block` ends at the end of
  the block that the start line opens, as `block_end/2` finds it. The
  `relative` option counts the numbers of the groups from the first line of
  the element, so 1 is the first line of an excerpt. `resolve/2` changes each
  group into line numbers before the other checks.

  The `dim` option gives each group the state `dim` from the first step of a
  later group. A line that is in no group does not dim. `docs/overlays.md`
  gives the rules.

  The `highlight` option takes groups of lines in the same form as `reveal`.
  Each line shows at each step, and each group is in focus at its own step.
  At the step of a group, the lines of the group get the state `highlight`,
  and each other line gets the state `dim`. `build/1` gives each group an
  `on` entity with `:next`, so the transformer gives the groups one step each
  from the counter of the slide. Each line in no group goes into one more
  group with no `on` entity. `spotlight/1` then gives each group the state
  `dim` at the steps of the other groups, before the render.

  A group of `highlight` can also be `[each: "count"]`, each token of the
  highlighter with the text `count`. Its `Expresso.Element.Lines` child has
  `each` and no line numbers. At the step of the group, each line dims, and
  the tokens with the text show in full color with a bar under them. A token
  group does not dim at the steps of the other groups, because its tokens
  dim with their lines. `reveal` takes no such group, because a hidden token
  leaves an empty space in its line.

  The `whole_first` option gives the code element one step before its first
  group, as a `pause` in front of it does. At that step, no group is in focus,
  so the whole code shows in full color. `Expresso.Overlay.Expand` reads the
  option with `lead/1`.
  """

  use Expresso.Element

  alias Expresso.Element.{Lines, On}
  alias Expresso.Overlay

  @typedoc "The struct of a code element"
  @type t :: %__MODULE__{}

  defstruct [
              :class,
              :lang,
              :text,
              :src,
              :lines,
              :reveal,
              :highlight,
              :window,
              :window_title,
              dim: false,
              relative: false,
              trailing_comments: true,
              wrap: false,
              line_numbers: false,
              whole_first: false,
              first: 1,
              elements: [],
              __spark_metadata__: nil
            ] ++ Expresso.Overlay.fields()

  @doc """
  Read the source, and make the groups of lines from the `reveal` option

  `check/1` calls this function for an element with `text`, and
  `Expresso.PathTransformer` calls it for an element with `src`, after it
  joins the path to the `root` option of the deck. With `src`, the function reads
  the file, puts the lines of the `lines` option into `text`, and puts the
  number of the first line into `first`. A `lines` option with `from` and
  `to` gives its range from the text of the file. Then it puts one
  `Expresso.Element.Lines` child into `elements` for each item of the
  `reveal` option, in order.

  The function gives an error for:

    * an element with both `text` and `src`, or with neither,
    * a `lines` option without `src`,
    * a file that it cannot read, or a range that goes past the end of the
      file,
    * a start text that is not in the file or that is in it more than one
      time, and an end text that is not in the file after the start text,
    * a line number of `reveal` that the element does not show. Such a group
      shows nothing, and it takes one step of the slide, so the deck gets a
      step at which nothing changes,
    * a `whole_first` option without `highlight`,
    * an element with both `reveal` and `highlight`, a `highlight` with `dim`,
      a line number of `highlight` that the element does not show, and a line
      that is in two groups of `highlight`.
  """
  @spec build(t()) :: {:ok, t()} | {:error, String.t()}
  def build(%__MODULE__{} = code) do
    with {:ok, code} <- source(code),
         :ok <- options(code),
         do: groups(code)
  end

  @doc """
  Check the options of a code element, and build an element with `text`

  The transform of the `code` entity calls this function after it makes the
  struct, in the DSL and in `Expresso.Builder`. An element with `src` keeps
  its file until `Expresso.PathTransformer` runs, because the `root` option
  of the deck can change the path. The function checks each option that needs
  no file, so the error of such an option comes from the entity.
  """
  @spec check(t()) :: {:ok, t()} | {:error, String.t()}
  def check(%__MODULE__{text: nil, src: src} = code) when is_binary(src) do
    with :ok <- options(code), do: {:ok, code}
  end

  def check(%__MODULE__{} = code), do: build(code)

  defp source(%__MODULE__{text: text, src: src}) when is_binary(text) and is_binary(src),
    do: {:error, "a code element takes the text option or the src option, and not both"}

  defp source(%__MODULE__{text: nil, src: nil}),
    do: {:error, "a code element needs the text option or the src option"}

  defp source(%__MODULE__{src: nil, lines: lines}) when lines != nil,
    do: {:error, "the lines option of a code element needs the src option"}

  defp source(%__MODULE__{src: nil} = code), do: {:ok, code}

  defp source(%__MODULE__{src: src, lines: lines} = code) do
    with {:ok, bytes} <- read(src),
         {:ok, range} <- range(bytes, lines, src) do
      excerpt(code, split(bytes), range)
    end
  end

  defp read(src) do
    case Expresso.DeckFile.read_text(src) do
      {:ok, bytes} -> {:ok, bytes}
      {:error, reason} -> {:error, Expresso.DeckFile.read_error(src, "code file", reason)}
    end
  end

  # The range of a `lines` option with texts: from the line of the start text
  # to the line of the last character of the end text. The end text is the
  # first one after the start of the start text. Without `from`, the range
  # starts at line 1, and without `to`, it ends at the last line.
  defp range(bytes, lines, src) when is_list(lines) do
    with {:ok, start} <- start(bytes, lines[:from], src),
         {:ok, finish} <- finish(bytes, start, lines[:to], src) do
      {:ok, line_of(bytes, start)..line_of(bytes, finish)//1}
    end
  end

  defp range(_bytes, lines, _src), do: {:ok, lines}

  defp start(_bytes, nil, _src), do: {:ok, 0}

  # A start text that is in the file more than one time gives an error, so a
  # new copy of the text above the excerpt cannot move the excerpt.
  defp start(bytes, from, src) do
    case :binary.matches(bytes, from) do
      [{position, _length}] ->
        {:ok, position}

      [] ->
        {:error,
         "the start text #{inspect(from)} of the lines option is not in the file \"#{src}\""}

      matches ->
        {:error,
         "the start text #{inspect(from)} of the lines option is in the file \"#{src}\" " <>
           "#{length(matches)} times, and it must be in it one time"}
    end
  end

  defp finish(bytes, _start, nil, _src), do: {:ok, max(byte_size(bytes) - 1, 0)}
  defp finish(bytes, start, :block, _src), do: {:ok, block_end(bytes, start)}

  defp finish(bytes, start, to, src) do
    case :binary.match(bytes, to, scope: {start, byte_size(bytes) - start}) do
      {position, length} ->
        {:ok, position + length - 1}

      :nomatch ->
        {:error,
         "the end text #{inspect(to)} of the lines option is not in the file \"#{src}\" " <>
           "after the start text"}
    end
  end

  # The number of the line that holds the byte at a position.
  defp line_of(bytes, position) do
    bytes |> binary_part(0, position) |> :binary.matches("\n") |> length() |> Kernel.+(1)
  end

  defp excerpt(%__MODULE__{} = code, all, nil),
    do: {:ok, %__MODULE__{code | text: Enum.join(all, "\n")}}

  defp excerpt(%__MODULE__{} = code, all, first..last//1) do
    if last <= length(all) do
      text = all |> Enum.slice((first - 1)..(last - 1)//1) |> Enum.join("\n")
      {:ok, %__MODULE__{code | text: text, first: first}}
    else
      {:error,
       "the lines option ends at the line #{last}, and the file \"#{code.src}\" has #{count(length(all))}"}
    end
  end

  # The rules of the options that need no text.
  defp options(%__MODULE__{reveal: reveal, highlight: highlight})
       when reveal != nil and highlight != nil,
       do:
         {:error, "a code element takes the reveal option or the highlight option, and not both"}

  defp options(%__MODULE__{highlight: nil, whole_first: true}),
    do: {:error, "the whole_first option of a code element needs the highlight option"}

  defp options(%__MODULE__{highlight: highlight, dim: true}) when highlight != nil,
    do:
      {:error,
       "the highlight option dims the other lines itself, so the code element takes no dim option"}

  defp options(%__MODULE__{}), do: :ok

  defp groups(%__MODULE__{reveal: nil, highlight: nil} = code), do: {:ok, code}

  defp groups(%__MODULE__{reveal: reveal, highlight: nil} = code) do
    with :ok <- no_tokens(reveal),
         {:ok, reveal} <- resolve(code, :reveal, reveal),
         :ok <- shows(code, :reveal, reveal) do
      groups = Enum.map(reveal, &%Lines{numbers: numbers(&1), at: Overlay.implicit_next()})
      {:ok, %__MODULE__{code | elements: groups}}
    end
  end

  defp groups(%__MODULE__{highlight: highlight, text: text, first: first} = code) do
    with {:ok, highlight} <- resolve(code, :highlight, highlight),
         :ok <- shows(code, :highlight, highlight),
         :ok <- apart(highlight) do
      {:ok, next} = Overlay.new(:next)

      groups =
        Enum.map(highlight, fn
          {:each, text} ->
            %Lines{each: text, on: [%On{at: next, state: :highlight, set: [dimmed: 0]}]}

          item ->
            %Lines{numbers: numbers(item), on: [%On{at: next, state: :highlight}]}
        end)

      grouped = Enum.flat_map(highlight, &numbers/1)
      rest = Enum.to_list(first..(first + line_count(text) - 1)//1) -- grouped
      rest = if rest == [], do: [], else: [%Lines{numbers: rest}]

      {:ok, %__MODULE__{code | elements: groups ++ rest}}
    end
  end

  defp no_tokens(reveal) do
    case Enum.find(reveal, &match?([each: _text], &1)) do
      nil ->
        :ok

      group ->
        {:error,
         "the reveal option of a code element takes no group #{inspect(group)}, because a " <>
           "hidden token leaves a hole in its line. Use the highlight option"}
    end
  end

  defp shows(%__MODULE__{text: text, first: first} = code, option, items) do
    last = first + line_count(text) - 1

    case items |> Enum.flat_map(&numbers/1) |> Enum.find(&(&1 < first or &1 > last)) do
      nil ->
        :ok

      line when code.relative ->
        {:error,
         "the #{option} option has the line #{line - first + 1} of the excerpt, and " <>
           "the code element shows #{count(last - first + 1)}"}

      line ->
        {:error, "the #{option} option has the line #{line}, and " <> shown(code, first, last)}
    end
  end

  # The groups of an option as line numbers and ranges, with the numbers of
  # the file. A relative number counts from the first line of the element, and
  # a group of texts takes the lines of its texts in the text of the element.
  defp resolve(%__MODULE__{} = code, option, items) do
    Enum.reduce_while(items, {:ok, []}, fn item, {:ok, resolved} ->
      case resolve_item(code, option, item) do
        {:ok, group} -> {:cont, {:ok, resolved ++ [group]}}
        {:error, message} -> {:halt, {:error, message}}
      end
    end)
  end

  defp resolve_item(%__MODULE__{relative: true, first: first}, _option, line)
       when is_integer(line),
       do: {:ok, line + first - 1}

  defp resolve_item(%__MODULE__{relative: true, first: first}, _option, low..high//1),
    do: {:ok, (low + first - 1)..(high + first - 1)//1}

  defp resolve_item(_code, _option, each: text), do: {:ok, {:each, text}}
  defp resolve_item(_code, _option, line) when is_integer(line), do: {:ok, line}
  defp resolve_item(_code, _option, _low.._high//1 = range), do: {:ok, range}

  defp resolve_item(%__MODULE__{text: text, first: first}, option, texts) do
    text = text || ""

    with {:ok, start} <- group_start(text, texts[:from], option),
         {:ok, finish} <- group_finish(text, start, texts[:to], option) do
      {:ok, (line_of(text, start) + first - 1)..(line_of(text, finish) + first - 1)//1}
    end
  end

  # A start text that is in the code more than one time gives an error, as in
  # the lines option, so a new copy of the text cannot move the group.
  defp group_start(text, from, option) do
    case :binary.matches(text, from) do
      [{position, _length}] ->
        {:ok, position}

      [] ->
        {:error, "the start text #{inspect(from)} of the #{option} option is not in the code"}

      matches ->
        {:error,
         "the start text #{inspect(from)} of the #{option} option is in the code " <>
           "#{length(matches)} times, and it must be in it one time"}
    end
  end

  # Without an end text, the group is the line of the start text.
  defp group_finish(_text, start, nil, _option), do: {:ok, start}
  defp group_finish(text, start, :block, _option), do: {:ok, block_end(text, start)}

  defp group_finish(text, start, to, option) do
    case :binary.match(text, to, scope: {start, byte_size(text) - start}) do
      {position, length} ->
        {:ok, position + length - 1}

      :nomatch ->
        {:error,
         "the end text #{inspect(to)} of the #{option} option is not in the code after its start text"}
    end
  end

  @doc """
  Return the position of the first byte of the last line of the block that the line at a position opens

  The block holds each later line with more indent than the start line, and
  blank lines between them. The first later line with the same indent or
  less ends the block. That line is the last line of the block when it
  starts with `}`, `]`, `)` or `end`, as in most languages. Otherwise the
  last line of the block is the last line with more indent, as in Python. A
  start line with no line of more indent after it is a block of one line, so
  the block does not take the closing line of a block around it.

      iex> code = "if (a) {\\n  if (b) {\\n    c();\\n  }\\n}\\nd();\\n"
      iex> Expresso.Element.Code.block_end(code, 0)
      33
      iex> Expresso.Element.Code.block_end(code, 9)
      29
      iex> Expresso.Element.Code.block_end("def f():\\n    a\\n\\n    b\\nc\\n", 0)
      16
      iex> Expresso.Element.Code.block_end("a\\nb\\n", 0)
      0
  """
  @spec block_end(String.t(), non_neg_integer()) :: non_neg_integer()
  def block_end(text, position) do
    starts = line_starts(text)

    {line_start, index} =
      starts
      |> Enum.with_index()
      |> Enum.take_while(fn {at, _} -> at <= position end)
      |> List.last()

    depth = depth(line_text(text, starts, index))

    starts
    |> Enum.drop(index + 1)
    |> Enum.with_index(index + 1)
    |> Enum.reject(fn {_at, each} -> String.trim(line_text(text, starts, each)) == "" end)
    |> Enum.reduce_while(line_start, fn {at, each}, last ->
      line = line_text(text, starts, each)

      cond do
        depth(line) > depth -> {:cont, at}
        closes?(line) and last != line_start -> {:halt, at}
        true -> {:halt, last}
      end
    end)
  end

  # The position of the first byte of each line.
  defp line_starts(text) do
    [0 | text |> :binary.matches("\n") |> Enum.map(fn {at, 1} -> at + 1 end)]
    |> Enum.reject(&(&1 >= byte_size(text)))
  end

  defp line_text(text, starts, index) do
    from = Enum.at(starts, index)
    to = Enum.at(starts, index + 1, byte_size(text))
    text |> binary_part(from, to - from) |> String.trim_trailing("\n")
  end

  # The indent of a line: the number of spaces and tabs at its start.
  defp depth(line) do
    [indent] = Regex.run(~r/^[ \t]*/, line)
    byte_size(indent)
  end

  defp closes?(line), do: String.trim_leading(line) =~ ~r/^([}\])]|end\b)/

  # A line can have the attributes of one group only.
  defp apart(highlight) do
    numbers = Enum.flat_map(highlight, &numbers/1)

    case numbers -- Enum.uniq(numbers) do
      [] -> :ok
      [line | _] -> {:error, "the line #{line} is in two groups of the highlight option"}
    end
  end

  defp shown(%__MODULE__{src: nil}, 1, last), do: "the code element has #{count(last)}"
  defp shown(_code, first, last), do: "the code element shows the lines #{first} to #{last}"

  defp count(1), do: "1 line"
  defp count(lines), do: "#{lines} lines"

  # The render function removes one line break at the end of the text, so the
  # last line is the text after the last line break. These functions count the
  # lines the same way.
  defp line_count(nil), do: 0
  defp line_count(text), do: text |> split() |> length()

  defp split(text), do: text |> String.replace_suffix("\n", "") |> String.split("\n")

  @doc """
  Make sure that a `lines` option is a range of line numbers, or a start text and an end text

  This function is the custom type of the option. A range starts at 1 or
  more, and it has a step of 1. A keyword list has the key `from`, the key
  `to` or both, one time each, and each value is a text that is not empty.
  The value of `to` can also be `:block`.

      iex> Expresso.Element.Code.lines(10..24)
      {:ok, 10..24}

      iex> Expresso.Element.Code.lines(from: "def start(", to: "end")
      {:ok, [from: "def start(", to: "end"]}

      iex> Expresso.Element.Code.lines(from: "def start(", to: :block)
      {:ok, [from: "def start(", to: :block]}
  """
  @spec lines(term()) :: {:ok, Range.t() | keyword(String.t() | :block)} | {:error, String.t()}
  def lines(first..last//1 = range) when is_integer(first) and first >= 1 and first <= last,
    do: {:ok, range}

  def lines([_ | _] = texts) do
    if Keyword.keyword?(texts) and texts?(texts), do: {:ok, texts}, else: lines(nil)
  end

  def lines(_term) do
    {:error,
     "a lines option takes a range of line numbers, such as 10..24, or a start text and " <>
       "an end text, such as [from: \"def start(\", to: \"end\"]"}
  end

  defp texts?(texts) do
    keys = Keyword.keys(texts)

    keys -- [:from, :to] == [] and keys == Enum.uniq(keys) and
      Enum.all?(texts, fn
        {:to, :block} -> true
        {_key, value} -> is_binary(value) and value != ""
      end)
  end

  defp numbers({:each, _text}), do: []
  defp numbers(line) when is_integer(line), do: [line]
  defp numbers(_first.._last//1 = range), do: Enum.to_list(range)

  @doc """
  Return the number of steps that a code element takes before its groups

  The `whole_first` option gives one step, and the counter of the slide then
  goes one further before the first group takes its step.
  """
  @spec lead(t()) :: 0 | 1
  def lead(%__MODULE__{whole_first: true}), do: 1
  def lead(%__MODULE__{}), do: 0

  @doc """
  Dim the lines of each code element that are not in focus

  A code element with the `highlight` option has one group of lines for each
  item of the option, and one more group for the lines in no item. The
  transformer gives each group of an item its step, in the `on` entity with
  the state `highlight`. This function gives each other group of the element
  an `on` entity with the state `dim` at that step. The other lines then dim,
  and the group in focus shows in full.

  `Expresso.Renderer` calls this function before `Expresso.Overlay.Render.identify/1`,
  because a group needs an identity for its `on` entities.
  """
  @spec spotlight(Expresso.Deck.t()) :: Expresso.Deck.t()
  def spotlight(%Expresso.Deck{} = deck), do: Expresso.Element.Tree.map_deck(deck, &focus/1)

  defp focus(%__MODULE__{highlight: highlight} = code) when highlight != nil,
    do: %__MODULE__{code | elements: dim_others(code.elements)}

  defp focus(element), do: element

  defp dim_others(groups) do
    focus = Enum.map(groups, &focus_steps/1)

    groups
    |> Enum.with_index()
    |> Enum.map(fn
      {%Lines{each: text} = group, _index} when text != nil ->
        group

      {%Lines{} = group, index} ->
        others = focus |> List.delete_at(index) |> List.flatten() |> Enum.sort()
        dims = if others == [], do: [], else: [%On{state: :dim, steps: others}]
        %Lines{group | on: group.on ++ dims}
    end)
  end

  defp focus_steps(%Lines{on: on}),
    do: for(%On{state: :highlight, steps: steps} <- on, step <- steps || [], do: step)

  @doc """
  Make sure that a `reveal` option is a list of line numbers, ranges and texts

  This function is the custom type of the options `reveal` and `highlight`.
  Each item is a positive integer, a range with a step of 1, or a keyword list
  with `from` and an optional `to`, each a text that is not empty, or
  `to: :block`. An item can also be `[each: text]`, a token group, and
  `build/1` refuses it in `reveal`.

      iex> Expresso.Element.Code.reveal([1..2, [from: "let hit", to: "return hit;"], 7])
      {:ok, [1..2, [from: "let hit", to: "return hit;"], 7]}
  """
  @spec reveal(term()) :: {:ok, [pos_integer() | Range.t()]} | {:error, String.t()}
  def reveal([_ | _] = items) do
    if Enum.all?(items, &line_item?/1) do
      {:ok, items}
    else
      reveal(nil)
    end
  end

  def reveal(_term) do
    {:error,
     "a reveal option takes line numbers, ranges and texts, such as " <>
       "[1..3, 4..8, [from: \"def start(\", to: \"end\"]]. A highlight option also " <>
       "takes [each: \"text\"]"}
  end

  defp line_item?(line) when is_integer(line), do: line >= 1
  defp line_item?(first..last//1), do: first >= 1 and first <= last

  defp line_item?(each: text), do: is_binary(text) and text != ""

  defp line_item?([_ | _] = texts),
    do: Keyword.keyword?(texts) and Keyword.has_key?(texts, :from) and texts?(texts)

  defp line_item?(_item), do: false

  @doc """
  Make the assigns of the render function from the struct

  The key `overlay` holds the attributes of the overlay contract, from
  `Expresso.Overlay.Render.attributes/1`. The key `lines` holds one triple
  for each line: the number of the line, the HTML of the line and the overlay
  attributes of its group. The key `numbers` holds the width of the widest
  number in characters, or `nil` for an element without the `line_numbers`
  option.
  """
  @spec get_assigns(t()) :: map()
  @impl Expresso.Element
  def get_assigns(code) do
    %__MODULE__{text: text, lang: lang, elements: groups, first: first} = code

    source = String.replace_suffix(text, "\n", "")
    indents = source |> String.split("\n") |> Enum.map(&indent/1)

    tokens = for %Lines{each: text} = group <- groups, text != nil, do: group

    lines =
      source
      |> Expresso.Highlight.lines(lang, trailing_comments: code.trailing_comments)
      |> mark_tokens(tokens)
      |> Enum.zip(indents)
      |> Enum.with_index(first)
      |> Enum.map(fn {{html, indent}, number} ->
        {number, html, attributes(groups, number) ++ wrap_style(code.wrap, indent)}
      end)

    %{
      lines: lines,
      lang: lang,
      wrap: code.wrap,
      window: code.window,
      window_title: code.window_title,
      numbers: width(code.line_numbers, lines),
      overlay: Expresso.Overlay.Render.attributes(code)
    }
  end

  # Each token group puts its overlay attributes and the class `code-token`
  # on each token of the highlighter with its text. A token is an element of
  # the HTML of a line with no child element. A group with no token stops the
  # render.
  defp mark_tokens(lines, []), do: lines

  defp mark_tokens(lines, tokens) do
    Enum.reduce(tokens, lines, fn %Lines{each: text} = group, lines ->
      attributes = [{"class", "code-token"} | Expresso.Overlay.Render.attributes(group)]

      escaped = text |> Phoenix.HTML.html_escape() |> Phoenix.HTML.safe_to_string()
      {lines, count} = Enum.map_reduce(lines, 0, &tokens_of(&1, &2, text, escaped, attributes))

      if count == 0 do
        raise ArgumentError,
              "the highlight group [each: #{inspect(text)}] of a code element selects no " <>
                "token. A token is a word, a number or a sign that the lexer of the language " <>
                "finds, so a code element without a lexer has no token"
      end

      lines
    end)
  end

  # Only a line that holds the text changes, so each other line keeps the HTML
  # of the highlighter.
  defp tokens_of(html, count, text, escaped, attributes) do
    if String.contains?(html, escaped) do
      {nodes, n} = html |> Floki.parse_fragment!() |> tokens(text, attributes)
      {Floki.raw_html(nodes), count + n}
    else
      {html, count}
    end
  end

  # A token of the group gets the attributes of the group and the class
  # `code-token`, and it keeps its own class, so the rule of the color of its
  # role reads its own `--dimmed`. The highlighter keeps the white space around
  # a word in its token, and the bar must go under the word only. Therefore
  # the white space before the word goes to the end of the token before it,
  # and the white space after the word goes to the start of the token after
  # it. `Expresso.Deck.render/1` drops a text node of white space only, so the
  # white space stays in the token when its neighbor has no other character,
  # such as at the start and at the end of a line.
  defp tokens(nodes, text, attributes) do
    {acc, pending, n} =
      Enum.reduce(nodes, {[], "", 0}, fn node, {acc, pending, n} ->
        case split(node, text) do
          {:token, tag, attrs, lead, trail} ->
            {acc, word} = give_back(acc, pending <> lead, text)
            {[{:token, {tag, merge_class(attributes, attrs), [word]}} | acc], trail, n + 1}

          :other ->
            {acc, node} = give_forward(acc, pending, node)
            {[{:other, node} | acc], "", n}
        end
      end)

    acc = if pending == "", do: acc, else: append_last(acc, pending)
    {acc |> Enum.reverse() |> Enum.map(&elem(&1, 1)), n}
  end

  defp split({tag, attrs, [content]}, text) when is_binary(content) do
    if String.trim(content) == text do
      [lead, trail] = String.split(content, text, parts: 2)
      {:token, tag, attrs, lead, trail}
    else
      :other
    end
  end

  defp split(_node, _text), do: :other

  # The white space before a word goes to the token before it, when that token
  # is not a token of the group and has a visible character.
  defp give_back(acc, "", text), do: {acc, text}

  defp give_back([{:other, {tag, attrs, [last]}} | acc], space, text)
       when is_binary(last) do
    if String.trim(last) == "",
      do: {[{:other, {tag, attrs, [last]}} | acc], space <> text},
      else: {[{:other, {tag, attrs, [last <> space]}} | acc], text}
  end

  defp give_back(acc, space, text), do: {acc, space <> text}

  # The white space after a word goes to the start of the next token, when
  # that token has a visible character. Else it goes back to the word.
  defp give_forward(acc, "", node), do: {acc, node}

  defp give_forward(acc, space, {tag, attrs, [first]} = node) when is_binary(first) do
    if String.trim(first) == "",
      do: {append_last(acc, space), node},
      else: {acc, {tag, attrs, [space <> first]}}
  end

  defp give_forward(acc, space, node), do: {append_last(acc, space), node}

  defp append_last([{kind, {tag, attrs, [last]}} | acc], space),
    do: [{kind, {tag, attrs, [last <> space]}} | acc]

  defp merge_class([{"class", class} | attributes], attrs) do
    own = attrs |> List.keyfind("class", 0, {"class", ""}) |> elem(1)
    [{"class", String.trim("#{own} #{class}")} | attributes] ++ List.keydelete(attrs, "class", 0)
  end

  # The width of the white space at the start of a line, in characters. A tab
  # is 8 characters wide, as the `tab-size` of the browser.
  defp indent(line) do
    [space] = Regex.run(~r/^[ \t]*/, line)
    space |> String.graphemes() |> Enum.map(&if(&1 == "\t", do: 8, else: 1)) |> Enum.sum()
  end

  # A line of a code element with `wrap` gets its indent, and the style sheet
  # indents the next parts of a broken line under its start.
  defp wrap_style(true, indent), do: [{"style", "--indent: #{indent}ch"}]
  defp wrap_style(false, _indent), do: []

  defp width(false, _lines), do: nil
  defp width(true, lines), do: lines |> List.last() |> elem(0) |> Integer.digits() |> length()

  defp attributes(groups, number) do
    case Enum.find(groups, &(number in &1.numbers)) do
      nil -> []
      group -> Expresso.Overlay.Render.attributes(group)
    end
  end

  @doc """
  Make the HTML of a code element

  Each line goes into a `span` element with the class `line`, and the line
  break is inside the fragment of the line. With the `line_numbers` option,
  the number of the line goes into a `span` element with the class
  `line-number` at the start of the line. A screen reader does not read the
  number, and a copy of the text does not take it. The `code` element sets
  `--line-number-width`, so each number takes the width of the widest one.
  """
  @spec render(map()) :: Phoenix.HTML.safe()
  # `Expresso.Highlight` escapes each line, with Makeup or with
  # `Phoenix.HTML.html_escape/1`.
  # sobelow_skip ["XSS.Raw"]
  @impl Expresso.Element
  def render(assigns) do
    temple do
      div class:
            Expresso.Element.classes(
              if(@wrap, do: "code code-wrap", else: "code"),
              assigns[:class]
            ),
          rest!: @overlay do
        Expresso.Element.Window.wrap(assigns[:window], assigns[:window_title], block(assigns))
      end
    end
  end

  # sobelow_skip ["XSS.Raw"]
  defp block(assigns) do
    temple do
      pre do
        code class: "highlight",
             style: @numbers && "--line-number-width: #{@numbers}ch; --has-numbers: 1" do
          for {number, html, attributes} <- @lines do
            span class: "line", rest!: attributes do
              if @numbers do
                span class: "line-number", aria_hidden: "true" do
                  number
                end
              end

              Phoenix.HTML.raw(html)
            end
          end
        end
      end
    end
  end
end
