defmodule Expresso.Css do
  @moduledoc """
  Reads the CSS of a deck, and finds the names in a style sheet

  `resolve/1` returns the style sheet that the `css` option of a deck gives.
  The renderer puts it into the document after the theme and after the
  generated rules. Thus a rule of the deck can replace each rule of the theme.

  The document is one file. Thus `render/2` also puts each local file of a
  `url()`, such as a font or an image, into the style sheet as a data URI.

  `scan/1` returns the names in a style sheet that the compiler examines.
  `Expresso.Theme` scans the theme in the same way, and the verifiers join the
  two results. `classes/1` returns the class names of a style sheet, and
  `Expresso.Theme` calls it for the theme only.
  """

  alias Shoddy.Result

  @typedoc "The names of a style sheet"
  @type names :: %{
          used: MapSet.t(String.t()),
          declared: MapSet.t(String.t()),
          registered: %{String.t() => String.t()},
          effects: MapSet.t(String.t()),
          transitions: MapSet.t(String.t())
        }

  @doc """
  Give the style sheet of a `css` option

  A value with a brace or a line break is a style sheet. A different value is
  the path of a file, relative to the working directory of the command, as the
  path of an image is. `Expresso.PathTransformer` joins the path to the `root`
  option of the deck. `nil` gives an empty style sheet.
  """
  @spec resolve(String.t() | nil) :: {:ok, String.t()} | {:error, String.t()}
  def resolve(nil), do: {:ok, ""}

  def resolve(css) when is_binary(css) do
    if inline?(css), do: {:ok, css}, else: read(css)
  end

  # The media types of the files that a `url()` can name: the images of
  # `Expresso.Image`, and the fonts.
  @fonts %{
    ".otf" => "font/otf",
    ".ttf" => "font/ttf",
    ".woff" => "font/woff",
    ".woff2" => "font/woff2"
  }

  @extensions @fonts
              |> Map.keys()
              |> Enum.concat(Expresso.Image.extensions())
              |> Enum.sort()
              |> Enum.join(", ")

  # A `url()` with a quoted or an unquoted value.
  @url ~r/\Aurl\(\s*(?:"([^"]*)"|'([^']*)'|([^)"'\s]+))\s*\)\z/

  # The parts of a style sheet that `embed/2` reads: a comment, a quoted
  # string and a `url()`. A `url()` in a comment or in a string is text, so
  # the comment and the string come first. A comment or a string with no
  # end goes to the end of the style sheet, as in a browser.
  @token ~r"""
  /\*.*?(?:\*/|\z)
  | "(?:[^"\\\n]|\\.)*(?:"|$|\z)
  | '(?:[^'\\\n]|\\.)*(?:'|$|\z)
  | url\(\s*(?:"[^"]*"|'[^']*'|[^)"'\s]+)\s*\)
  """xsm

  @doc """
  Give the style sheet of a `css` option, with each local file of a `url()` as a data URI

  `root` is the `root` option of the deck, or `nil`. A `url()` resolves as in
  a browser. A `url()` of a file resolves from the directory of the file. A
  `url()` of a style sheet in the option resolves from `root`, or from the
  working directory without it. An address, such as
  `https://example.com/font.woff2`, a `data:` URI and a fragment, such as
  `#shadow`, stay as they are.
  """
  @spec render(String.t() | nil, Path.t() | nil) :: {:ok, String.t()} | {:error, String.t()}
  def render(css, root) do
    with {:ok, text} <- resolve(css), do: embed(text, base(css, root))
  end

  defp base(css, root) do
    cond do
      css != nil and not inline?(css) -> Path.dirname(css)
      root != nil -> root
      true -> "."
    end
  end

  @doc """
  Put each local file of a `url()` into a style sheet as a data URI

  `base` is the directory that a relative path starts from. A query or a
  fragment of the path, such as `font.woff2?v=2`, is not part of the file
  name. A `url()` in a comment or in a quoted string stays as it is. The
  function gives an error tuple for a file that it cannot read, and for a
  file of a type that it does not know.

      iex> Expresso.Css.embed("a { background: url(#shadow); }", ".")
      {:ok, "a { background: url(#shadow); }"}

      iex> Expresso.Css.embed(~s|/* url(gone.png) */ a::after { content: "url(x.png)"; }|, ".")
      {:ok, ~s|/* url(gone.png) */ a::after { content: "url(x.png)"; }|}
  """
  @spec embed(String.t(), Path.t()) :: {:ok, String.t()} | {:error, String.t()}
  def embed(css, base) do
    @token
    |> Regex.split(css, include_captures: true)
    |> Enum.map(&part(&1, base))
    |> Result.collect()
    |> Result.map_ok(&IO.iodata_to_binary/1)
  end

  # A part of the split is a comment, a string, a `url()` or the text between
  # two of them. Only a `url()` matches `@url`.
  defp part(text, base) do
    case Regex.run(@url, text, capture: :all_but_first) do
      nil ->
        {:ok, text}

      groups ->
        case url(Enum.find(groups, "", &(&1 != "")), base) do
          {:ok, nil} -> {:ok, text}
          {:ok, uri} -> {:ok, "url(\"" <> uri <> "\")"}
          {:error, message} -> {:error, message}
        end
    end
  end

  # The data URI of a local file, or `nil` for a value that names no local file.
  defp url(value, base) do
    if Regex.match?(~r/\A(?:[a-zA-Z][a-zA-Z0-9+.-]*:|\/\/|#)/, value) or value == "" do
      {:ok, nil}
    else
      [name | _rest] = String.split(value, ["?", "#"], parts: 2)
      fragment = fragment(value)
      path = Path.expand(name, base)

      with {:ok, media_type} <- media_type(path),
           {:ok, bytes} <- read_url(path) do
        {:ok, "data:#{media_type};base64,#{Base.encode64(bytes)}#{fragment}"}
      end
    end
  end

  # A fragment, such as `#icon` of `icons.svg#icon`, names a part of the file.
  defp fragment(value) do
    case String.split(value, "#", parts: 2) do
      [_name, fragment] -> "#" <> fragment
      [_name] -> ""
    end
  end

  defp media_type(path) do
    case Map.fetch(@fonts, path |> Path.extname() |> String.downcase()) do
      {:ok, media_type} ->
        {:ok, media_type}

      :error ->
        case Expresso.Image.media_type(path) do
          {:ok, media_type} ->
            {:ok, media_type}

          {:error, _message} ->
            {:error,
             "the url() #{inspect(path)} of the CSS is not a font or an image of a type that " <>
               "Expresso knows: expected one of #{@extensions}"}
        end
    end
  end

  defp read_url(path) do
    case Expresso.DeckFile.read(path) do
      {:ok, bytes} ->
        {:ok, bytes}

      {:error, reason} ->
        {:error, "cannot read the file \"#{path}\" of a url() of the CSS: #{reason}"}
    end
  end

  @doc """
  Tell whether a `css` option is a style sheet, and not a path
  """
  @spec inline?(String.t()) :: boolean()
  def inline?(css), do: String.contains?(css, ["{", "\n"])

  defp read(path) do
    case Expresso.DeckFile.read_text(path) do
      {:ok, css} -> {:ok, css}
      {:error, reason} -> {:error, Expresso.DeckFile.read_error(path, "CSS file", reason)}
    end
  end

  @doc """
  Make a style sheet safe for a `style` element

  The text `</` can close the `style` element. The function writes `<\\/`,
  which CSS reads as the same two characters in a string, a comment or a URL.
  """
  @spec escape(String.t()) :: String.t()
  def escape(css), do: String.replace(css, "</", "<\\/")

  @doc """
  Remove each comment of a style sheet, and the white space that CSS does not
  need

  The renderer gives `assets/style.css` to this function at compile time, so
  the document of a deck holds a smaller style sheet. The comments stay in
  the file for the developer. The function changes no rule:

  - It keeps each string and each `url()` as it is, also one that holds `/*`.
  - It writes one space for each comment and for each sequence of white
    space.
  - It then removes the space on each side of `{`, `}`, `;` and `,`, the
    space after `:`, and the `;` in front of `}`.

  A space in a selector or in a value stays, because it can have a meaning:
  `a :hover` is not `a:hover`, and `calc(1px + 2px)` needs its spaces.

      iex> Expresso.Css.minify("a :hover { color: red; /* a note */ margin: 0   auto; }")
      "a :hover{color:red;margin:0 auto}"

      iex> Expresso.Css.minify(~s(a::after { content: "/* no comment */  x" ; }))
      ~s(a::after{content:"/* no comment */  x"})
  """
  @spec minify(String.t()) :: String.t()
  def minify(css) do
    css
    |> pieces([], [])
    |> Enum.map_join(fn
      {:code, text} -> compact(text)
      {:kept, text} -> text
    end)
    |> String.trim()
  end

  # The pieces of a style sheet in sequence: `{:kept, text}` for a string and
  # for the address of a `url()`, and `{:code, text}` for each other part,
  # with one space in the place of each comment. `code` holds the characters
  # of the current code piece, the last one first.
  defp pieces("", done, code), do: Enum.reverse(flush(done, code))

  defp pieces("/*" <> rest, done, code) do
    case String.split(rest, "*/", parts: 2) do
      [_comment, rest] -> pieces(rest, done, [" " | code])
      [_comment] -> pieces("", done, code)
    end
  end

  defp pieces(<<quote, rest::binary>>, done, code) when quote in [?", ?'] do
    {string, rest} = string(rest, quote, [quote])
    pieces(rest, [{:kept, string} | flush(done, code)], [])
  end

  defp pieces("url(" <> rest, done, code) do
    case String.trim_leading(rest) do
      <<quote, _rest::binary>> when quote in [?", ?'] ->
        pieces(rest, done, ["url(" | code])

      _address ->
        [address, rest] = String.split(rest, ")", parts: 2)
        pieces(rest, [{:kept, String.trim(address) <> ")"} | flush(done, ["url(" | code])], [])
    end
  end

  defp pieces(<<char::utf8, rest::binary>>, done, code) do
    pieces(rest, done, [<<char::utf8>> | code])
  end

  defp flush(done, []), do: done
  defp flush(done, code), do: [{:code, code |> Enum.reverse() |> IO.iodata_to_binary()} | done]

  # The text of a string to its closing quote, and the text after it. A
  # backslash keeps the character after it, so `"\""` is one string.
  defp string("", _quote, text), do: {text |> Enum.reverse() |> IO.iodata_to_binary(), ""}

  defp string(<<?\\, char::utf8, rest::binary>>, quote, text) do
    string(rest, quote, [<<?\\, char::utf8>> | text])
  end

  defp string(<<quote, rest::binary>>, quote, text) do
    {[quote | text] |> Enum.reverse() |> IO.iodata_to_binary(), rest}
  end

  defp string(<<char::utf8, rest::binary>>, quote, text) do
    string(rest, quote, [<<char::utf8>> | text])
  end

  defp compact(code) do
    code
    |> String.replace(~r/\s+/, " ")
    |> String.replace(~r/ ?([{};,]) ?/, "\\1")
    |> String.replace(": ", ":")
    |> String.replace(";}", "}")
  end

  @doc """
  Give the names of a style sheet

  - `used` holds each name after two hyphens. CSS reads a custom property
    with `var()` only, and it writes one in a declaration or in an
    `@property` rule. Each of the three forms holds the name after two
    hyphens.
  - `declared` holds each custom property that the style sheet gives a value
    that is not a number, such as `--dur: 300ms`. A number with
    `!important`, such as `--dim: 0 !important`, is a number.
  - `registered` gives the `syntax` descriptor of each `@property` rule.
  - `effects` holds each effect with a rule for `[data-effect="..."]`, with
    underscores, as the deck writes the atom. The names stay strings, because
    a style sheet of a deck must not make atoms.
  - `transitions` holds each transition with a rule for
    `html[data-transition="..."]`, with underscores, as for the effects.
  """
  @spec scan(String.t()) :: names()
  def scan(css) do
    %{
      used: used(css),
      declared: non_number_declarations(css),
      registered: property_syntaxes(css),
      effects: effects(css),
      transitions: transitions(css)
    }
  end

  @doc """
  Give the class names that the selectors of a style sheet use

  A dot and a letter also occur in a comment, in a string and in a `url()`,
  such as `main.ts` in a comment. The function does not read these parts.

      iex> Expresso.Css.classes(".note > .item { margin: .5rem; } /* main.ts */")
      MapSet.new(["note", "item"])
  """
  @spec classes(String.t()) :: MapSet.t(String.t())
  def classes(css) do
    for {:code, code} <- pieces(css, [], []),
        [name] <- Regex.scan(~r/\.(-?[_a-zA-Z][\w-]*)/, code, capture: :all_but_first),
        into: MapSet.new(),
        do: name
  end

  @doc """
  Join the names of two style sheets
  """
  @spec merge(names(), names()) :: names()
  def merge(a, b) do
    %{
      used: MapSet.union(a.used, b.used),
      declared: MapSet.union(a.declared, b.declared),
      registered: Map.merge(a.registered, b.registered),
      effects: MapSet.union(a.effects, b.effects),
      transitions: MapSet.union(a.transitions, b.transitions)
    }
  end

  defp used(css) do
    ~r/--([\w-]+)/ |> Regex.scan(css, capture: :all_but_first) |> List.flatten() |> MapSet.new()
  end

  defp non_number_declarations(css) do
    for [name, value] <-
          Regex.scan(~r/--([\w-]+)\s*:\s*([^;}]*)/, css, capture: :all_but_first),
        not Regex.match?(~r/^-?\d+(\.\d+)?(\s*!important)?$/, String.trim(value)),
        into: MapSet.new(),
        do: name
  end

  defp property_syntaxes(css) do
    for [name, body] <-
          Regex.scan(~r/@property\s+--([\w-]+)\s*\{([^}]*)\}/, css, capture: :all_but_first),
        descriptor = Regex.run(~r/syntax:\s*"([^"]*)"/, body, capture: :all_but_first),
        into: %{},
        do: {name, hd(descriptor)}
  end

  defp effects(css), do: names(~r/\[data-effect="([\w-]+)"\]/, css)

  defp transitions(css), do: names(~r/html\[data-transition="([\w-]+)"\]/, css)

  defp names(regex, css) do
    for [name] <- Regex.scan(regex, css, capture: :all_but_first),
        into: MapSet.new(),
        do: String.replace(name, "-", "_")
  end
end
