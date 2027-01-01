defmodule Expresso.Element.Diagram.Links do
  @moduledoc """
  Hides the SVG of a graph from a screen reader, and keeps its links

  The list of `Expresso.Element.Diagram.Outline` takes the place of the SVG of a
  graph for a screen reader. A node of a graph can have a link, such as from the
  attribute `URL` of Graphviz, and the `Tab` key goes to that link. A link in an
  element with `aria-hidden` has no name and no role for a screen reader.
  Therefore `hide/2` does not hide an element that holds a link:

  | Part of the SVG | Result |
  | --- | --- |
  | An SVG with no link | `aria-hidden` on the `svg` element only |
  | A link | Its name, in a `title` child when its text does not give the name |
  | An element that holds a link | The role `none`, so a screen reader does not read its `title` |
  | Each other element | `aria-hidden` |

  A link is an `a` element with an `href` or an `xlink:href` attribute. Its name is
  the text that it shows. A link with no text, such as the line of an edge, gets the
  name of its element from `Expresso.Element.Diagram.Outline.names/1`.
  """

  alias Expresso.Element.Diagram.Outline

  @doc """
  Hide each part of the SVG of a graph from a screen reader, apart from its links

  `name` is the name of the graph. A link with no text that is not in a node, an
  edge or a container gets this name.

      iex> svg = ~s(<svg><g><a href="#x"><text>One</text></a></g><g><text>Two</text></g></svg>)
      iex> svg |> Floki.parse_fragment!() |> Expresso.Element.Diagram.Links.hide("Graph") |> Floki.raw_html()
      ~s(<svg role="none"><g role="none"><a href="#x"><text>One</text></a></g>) <>
        ~s(<g aria-hidden="true"><text>Two</text></g></svg>)

      iex> svg = ~s(<svg><g><text>Two</text></g></svg>)
      iex> svg |> Floki.parse_fragment!() |> Expresso.Element.Diagram.Links.hide("Graph") |> Floki.raw_html()
      ~s(<svg aria-hidden="true"><g><text>Two</text></g></svg>)
  """
  @spec hide([Floki.html_node()], String.t()) :: [Floki.html_node()]
  def hide(tree, name) do
    names = if Enum.any?(tree, &holds_link?/1), do: Outline.names(tree), else: %{}
    Enum.map(tree, &keep_links(&1, %{names: names, name: name, texts: []}))
  end

  # `element` holds the names of the graph, the name of the element around the
  # node, and the addresses of the links with a text in that element.
  defp keep_links({tag, attrs, children} = node, element) when is_binary(tag) do
    cond do
      link?(node) -> keep_link(node, Outline.text(node), element)
      holds_link?(node) -> {tag, no_role(attrs), keep_links(children, enter(node, element))}
      true -> hidden(node)
    end
  end

  defp keep_links(nodes, element) when is_list(nodes),
    do: Enum.map(nodes, &keep_links(&1, element))

  defp keep_links(node, _element), do: node

  # Graphviz writes one link on the line of an edge and one on its label. The
  # `Tab` key goes to the link with the text only, and a click opens each one.
  defp keep_link({tag, attrs, children} = link, text, element) do
    if text == "" and address(link) in element.texts,
      do: hidden({tag, [{"tabindex", "-1"} | attrs], children}),
      else: give_name(link, if(text == "", do: element.name, else: text))
  end

  # The text of a link gives its name when the text is one line and the link has
  # no tooltip. A browser takes the name of a link from its `title` child first,
  # so each other link gets a `title`. A browser shows the tooltip of the nearest
  # `title`, so the tooltip of the tool goes into a group inside the link.
  defp give_name({tag, attrs, children} = link, name) do
    {titles, shown} = Enum.split_with(children, &match?({"title", _attrs, _text}, &1))
    tooltip = List.first(titles) || attrs |> attribute("xlink:title") |> title()
    name_title = title(name)

    cond do
      tooltip == nil and one_line?(shown, name) ->
        link

      tooltip in [nil, name_title] ->
        {tag, List.keydelete(attrs, "xlink:title", 0), [name_title | shown]}

      true ->
        group = {"g", [{"role", "none"}], [tooltip | shown]}
        {tag, List.keydelete(attrs, "xlink:title", 0), [name_title, group]}
    end
  end

  # A browser puts no space between two `tspan` elements of a text, so the name of
  # a link with two lines needs a `title`. axe-core does not read the text of an
  # `svg` in a link, which D2 writes for a label in Markdown.
  defp one_line?(shown, name), do: Floki.text(shown) == name and Floki.find(shown, "svg") == []

  # Floki writes the text of a `title` with no change, so the text gets its
  # entities here.
  defp title(nil), do: nil

  defp title(text) do
    escaped = text |> Phoenix.HTML.html_escape() |> Phoenix.HTML.safe_to_string()
    {"title", [], [escaped]}
  end

  # A node, an edge or a container gives its name to the links in it.
  defp enter({_tag, attrs, children}, element) do
    with {"id", id} <- List.keyfind(attrs, "id", 0),
         {:ok, name} <- Map.fetch(element.names, id) do
      texts = for link <- links(children), Outline.text(link) != "", do: address(link)
      %{element | name: name, texts: texts}
    else
      _other -> element
    end
  end

  defp hidden({tag, attrs, children}) when is_binary(tag),
    do: {tag, [{"aria-hidden", "true"} | List.keydelete(attrs, "aria-hidden", 0)], children}

  defp hidden(node), do: node

  # A browser ignores the role `none` of an element with an ARIA attribute, such
  # as the `aria-roledescription` that Pele writes on the `svg` element.
  defp no_role(attrs) do
    attrs =
      Enum.reject(attrs, fn {name, _} -> name == "role" or String.starts_with?(name, "aria-") end)

    [{"role", "none"} | attrs]
  end

  defp holds_link?(node), do: links([node]) != []

  defp links(nodes) do
    Enum.flat_map(nodes, fn
      {tag, _attrs, children} = node when is_binary(tag) ->
        if link?(node), do: [node], else: links(children)

      _node ->
        []
    end)
  end

  defp link?({"a", _attrs, _children} = node), do: address(node) != nil
  defp link?(_node), do: false

  defp address({_tag, attrs, _children}),
    do: attribute(attrs, "href") || attribute(attrs, "xlink:href")

  defp attribute(attrs, name) do
    with {^name, value} <- List.keyfind(attrs, name, 0), do: value
  end
end
