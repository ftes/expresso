defmodule Expresso.Element.Diagram.D2 do
  @moduledoc """
  Draws a graph in the language of D2, and names its elements

  `draw!/2` draws the graph of a `diagram` with a `.d2` file.

  D2 gives no `id` to a shape. It puts each shape, container and connection in
  a `g` element with one class: the key of the element in Base64, such as
  `YXBwLndlYg==` for `app.web`. The key of a connection holds its two ends and
  its index, such as `(app.api -> db)[0]`. A connection inside a container
  has the key of the container in front, such as `app.(web -> api)[0]`.
  Therefore `name/1` gives each such `g` element an `id`:

  | Element | Key | Name |
  | --- | --- | --- |
  | A shape | `app.web` | `app.web` |
  | A container | `app` | `app` |
  | A connection | `(app.api -> db)[0]` | `app.api->db` |
  | A connection in a container | `app.(web -> api)[0]` | `app.web->app.api` |
  | A second connection between the same ends | `(app.api -> db)[1]` | `app.api->db:2` |

  The name of a connection has no spaces, and each end has its full key.
  Therefore a part names a connection as the source names its ends. Each
  connection also gets the keys of its two ends, in the attributes
  `data-graph-from` and `data-graph-to`, for the `edges` option of
  `Expresso.Element.Diagram`.

  D2 puts the link of a shape around the `g` element of the shape. `name/1`
  puts the link inside that element, so a step that hides the shape also hides
  the link.
  """

  alias Expresso.Element.Diagram.{Font, Tool}

  @tool %{
    name: "D2",
    program: "d2",
    variable: "EXPRESSO_D2",
    install: "https://d2lang.com"
  }

  # The layout engines of D2 that its binary holds. The first one is the
  # default of the `layout` option.
  @layouts [:elk, :dagre]

  # The key of a connection: the key of its container, then the two ends, the
  # arrow and the index, such as `app.(web -> api)[0]`.
  @connection ~r/\A((?:.*\.)?)\((.+) (<->|->|<-|--) (.+)\)\[(\d+)\]\z/

  @doc "The tool, for `Expresso.Element.Diagram.Tool`"
  @spec tool() :: Tool.t()
  def tool, do: @tool

  @doc "The layout engines of D2, for the `layout` option"
  @spec layouts() :: [atom()]
  def layouts, do: @layouts

  @doc """
  Run D2 on a source file, and return the SVG and the names

  The function runs `d2` with the layout engine of the `layout` option,
  through `Expresso.Element.Diagram.Tool`. The names are the `id` of each
  shape, container and connection, in the order of the file. The function
  raises an `ArgumentError` when D2 is not present and when D2 fails.
  """
  @spec draw!(Path.t(), atom(), Font.t()) :: {String.t(), [String.t()]}
  def draw!(src, layout, font \\ Font.builtin()) do
    # D2 measures each text with the font, and it puts the font into the SVG.
    # D2 uses the semibold style for some text, and the bold file stands for it.
    command = fn dir ->
      fonts =
        for {option, style} <- [regular: :regular, bold: :bold, italic: :italic, semibold: :bold],
            do: ["--font-#{option}", Path.join(dir, "font-#{style}.ttf")]

      args =
        ["--layout", "#{layout}", "--omit-version", "--pad", "0"] ++
          List.flatten(fonts) ++ [src, Path.join(dir, "graph.svg")]

      {args, []}
    end

    @tool
    |> Tool.run!(src, command, Font.files(font))
    |> name()
  end

  # The classes of the palette of D2: N1 to N7 for the text, the lines and the
  # background, B1 to B6 for the shapes and the connections, and AA and AB for
  # the second and third colors.
  @palette ~r/\.(fill|stroke|background-color|color)-(N[1-7]|B[1-6]|AA[2-5]|AB[45])\{(fill|stroke|background-color|color):(#[0-9A-Fa-f]{3,8});\}/

  @doc """
  Give a graph of D2 the colors of the theme

  D2 gives each element a class of its palette, such as `fill-B4`, and a rule
  of its style sheet gives the class a color. The function writes each color
  as `var(--graph-B4, #E3E9FD)`, so the custom property of the style sheet of
  the deck gives the color. It also removes the rectangle of the background.

      iex> svg = ~s|<svg><style>.d2-1 .fill-B4{fill:#E3E9FD;}</style></svg>|
      iex> Expresso.Element.Diagram.D2.theme(svg)
      ~s|<svg><style>.d2-1 .fill-B4{fill:var(--graph-B4, #E3E9FD);}</style></svg>|
  """
  @spec theme(String.t()) :: String.t()
  def theme(svg) do
    svg = Regex.replace(@palette, svg, ".\\1-\\2{\\3:var(--graph-\\2, \\4);}")

    Regex.replace(~r/(<svg class="d2-[^"]*"[^>]*>)<rect\b[^>]*\bfill-N7\b[^>]*\/>/, svg, "\\1",
      global: false
    )
  end

  @doc """
  Give each shape, container and connection of an SVG of D2 the name from its key

  The function returns the SVG and the names, in the order of the file.

      iex> svg = ~s(<svg><g class="YXBwLndlYg=="><g class="shape"></g></g></svg>)
      iex> Expresso.Element.Diagram.D2.name(svg)
      {~s(<svg><g id="app.web" class="YXBwLndlYg==" data-graph-kind="node"><g class="shape"></g></g></svg>), ["app.web"]}
  """
  @spec name(String.t()) :: {String.t(), [String.t()]}
  def name(svg) do
    {tree, {names, _counts}} =
      svg
      |> Floki.parse_fragment!()
      |> walk({[], %{}})

    shapes =
      for {"g", attrs, _} <- Floki.find(tree, "g[id]:not([data-graph-kind])"), do: id(attrs)

    {tree |> put_kinds(MapSet.new(shapes)) |> Floki.raw_html(), Enum.reverse(names)}
  end

  defp id(attrs), do: with({"id", id} <- List.keyfind(attrs, "id", 0), do: id)

  # The kind of each shape for the list of `Expresso.Element.Diagram.Outline`:
  # a container holds a shape with its key in front, such as `app` for
  # `app.web`. The parent of a shape is the longest key in front of its key.
  defp put_kinds(nodes, shapes) when is_list(nodes), do: Enum.map(nodes, &put_kinds(&1, shapes))

  defp put_kinds({"g", attrs, children}, shapes) do
    children = put_kinds(children, shapes)
    id = id(attrs)

    if is_binary(id) and MapSet.member?(shapes, id) and
         List.keyfind(attrs, "data-graph-kind", 0) == nil do
      kind =
        if Enum.any?(shapes, &String.starts_with?(&1, id <> ".")), do: "container", else: "node"

      {"g", attrs ++ [{"data-graph-kind", kind} | parent(id, shapes)], children}
    else
      {"g", attrs, children}
    end
  end

  defp put_kinds({tag, attrs, children}, shapes) when is_binary(tag),
    do: {tag, attrs, put_kinds(children, shapes)}

  defp put_kinds(node, _shapes), do: node

  defp parent(id, shapes) do
    parts = String.split(id, ".")

    (length(parts) - 1)..1//-1
    |> Enum.map(&(parts |> Enum.take(&1) |> Enum.join(".")))
    |> Enum.find(&MapSet.member?(shapes, &1))
    |> case do
      nil -> []
      parent -> [{"data-graph-parent", parent}]
    end
  end

  defp walk(nodes, acc) when is_list(nodes), do: Enum.map_reduce(nodes, acc, &walk/2)

  defp walk({"g", attrs, children}, acc) do
    {attrs, acc} =
      case {key(attrs), List.keyfind(attrs, "id", 0)} do
        {nil, _id} -> {attrs, acc}
        {key, nil} -> give_name(attrs, key, acc)
        {_key, {"id", _id}} -> {attrs, acc}
      end

    {children, acc} = walk(children, acc)
    {{"g", attrs, children}, acc}
  end

  # The link of a shape goes into the group of the shape. The `Tab` key does not go
  # to a link in a hidden group.
  defp walk({"a", link, [{"g", attrs, children}]} = node, acc) do
    if key(attrs),
      do: walk({"g", attrs, [{"a", link, children}]}, acc),
      else: walk_children(node, acc)
  end

  defp walk({tag, _attrs, _children} = node, acc) when is_binary(tag),
    do: walk_children(node, acc)

  defp walk(node, acc), do: {node, acc}

  defp walk_children({tag, attrs, children}, acc) do
    {children, acc} = walk(children, acc)
    {{tag, attrs, children}, acc}
  end

  # The key of a `g` element: its one class, in Base64, when that class
  # decodes to a text. A class such as `shape` is not Base64.
  defp key(attrs) do
    with {"class", class} <- List.keyfind(attrs, "class", 0),
         [token] <- String.split(class),
         {:ok, text} <- Base.decode64(token),
         true <- String.printable?(text) do
      unescape(text)
    else
      _other -> nil
    end
  end

  defp give_name(attrs, key, {names, counts}) do
    {base, ends} = name_of(key)
    count = Map.get(counts, base, 0) + 1
    name = if count == 1, do: base, else: "#{base}:#{count}"
    {[{"id", name} | attrs] ++ ends, {[name | names], Map.put(counts, base, count)}}
  end

  # The name of a connection has its two ends with the key of their container,
  # and no spaces. The index of D2 does not go into the name, because
  # `give_name/3` counts the connections with the same ends. The function also
  # returns the attributes of the ends of a connection.
  defp name_of(key) do
    case Regex.run(@connection, key, capture: :all_but_first) do
      [container, from, arrow, to, _index] ->
        {container <> from <> arrow <> container <> to,
         [
           {"data-graph-from", container <> from},
           {"data-graph-to", container <> to},
           {"data-graph-kind", "edge"},
           {"data-graph-arrow", arrow}
         ]}

      nil ->
        {key, []}
    end
  end

  # D2 writes the `<` and the `>` of an arrow as entities in the key.
  defp unescape(text) do
    text
    |> String.replace("&lt;", "<")
    |> String.replace("&gt;", ">")
    |> String.replace("&quot;", "\"")
    |> String.replace("&#39;", "'")
    |> String.replace("&amp;", "&")
  end
end
