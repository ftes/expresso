defmodule Expresso.Element.DiagramLinksTest do
  use ExUnit.Case, async: true

  import Expresso.Test.HTML

  alias Expresso.Builder
  alias Expresso.Element.Diagram
  alias Expresso.Element.Diagram.{D2, Links}

  doctest Links

  # A graph as Graphviz writes it, with the names and the marks of
  # `Diagram.draw/1`: the node `a` and the edge have a link, and `b` has none.
  @graph """
  <svg xmlns:xlink="http://www.w3.org/1999/xlink" viewBox="0 0 90 90"><g class="graph">
  <!-- a -->
  <g id="a" class="node" data-graph-kind="node"><title>a</title>
  <g id="a_node1"><a xlink:href="https://example.com/a" xlink:title="the tip">
  <ellipse cx="20" cy="20" rx="9" ry="9"></ellipse><text x="20" y="18">One</text><text x="20" y="24">two</text></a></g></g>
  <g id="b" class="node" data-graph-kind="node"><title>b</title><text x="20" y="80">b</text></g>
  <g id="a->b" class="edge" data-graph-kind="edge" data-graph-from="a" data-graph-to="b" data-graph-arrow="->">
  <title>a->b</title><g id="a_edge1"><a xlink:href="https://example.com/e"><path d="M20,30L20,70"></path></a></g></g>
  </g></svg>
  """

  @no_link """
  <svg viewBox="0 0 90 90"><g id="a" data-graph-kind="node"><title>a</title><a><text x="9" y="9">A</text></a></g></svg>
  """

  defp figure(svg, opts \\ []) do
    diagram = struct!(Builder.diagram("graph.dot", opts), svg: svg, names: [])
    [diagram] |> one_slide() |> document() |> screen(".diagram") |> only!()
  end

  # The links of an SVG after `Links.hide/2`, as the tree of Floki.
  defp links(svg),
    do: svg |> Floki.parse_fragment!() |> Links.hide("Graph") |> Floki.find("a")

  # The `title` child of a link, which gives its name to a screen reader.
  defp name(link), do: link |> Floki.children() |> hd() |> Floki.text()

  # The number of the elements that are not hidden from a screen reader, and
  # that are not in a hidden element.
  defp read(html, tag),
    do: count(html, ~s{#{tag}:not([aria-hidden="true"]):not([aria-hidden="true"] *)})

  describe "a graph with a link" do
    test "keeps each link for a screen reader, with the text of its node as the name" do
      figure = figure(@graph)

      assert texts(figure, "a > title") == ["One two", "One two to b"]
      assert read(figure, "a") == 2
      assert count(figure, "a[tabindex]") == 0
    end

    test "hides each part that holds no link, and gives a group around a link no role" do
      figure = figure(@graph)

      assert count(figure, ~s{.diagram > svg[role="none"]:not([aria-hidden])}) == 1
      assert count(figure, ~s(g.node[role="none"])) == 1
      assert count(figure, ~s(g.edge[role="none"])) == 1
      assert count(figure, ~s(g.node[aria-hidden="true"])) == 1
      assert read(figure, "g > title:not(a title)") == 0
      assert count(figure, ".graph-list") == 1
    end

    test "keeps the tooltip of a link in a group with no role" do
      figure = figure(@graph)
      assert texts(figure, ~s(a > g[role="none"] > title)) == ["the tip"]
      assert count(figure, ~s(a > g[role="none"] > ellipse)) == 1

      # The tooltip of Graphviz is the label when the source gives no tooltip.
      [link] =
        links(
          ~s(<svg><a xlink:href="https://example.com" xlink:title="A"><text>A</text></a></svg>)
        )

      assert link ==
               {"a", [{"xlink:href", "https://example.com"}],
                [{"title", [], ["A"]}, {"text", [], ["A"]}]}
    end

    test "does not change a link with one line of text and no tooltip" do
      link = ~s(<a href="https://example.com"><rect width="9"></rect><text x="1">One</text></a>)
      assert links("<svg>#{link}</svg>") == Floki.parse_fragment!(link)
    end

    test "takes the role and the name of Pele off the SVG" do
      svg = """
      <svg role="graphics-document document" aria-roledescription="flowchart" aria-labelledby="t">
      <title id="t">Orders</title><g id="a" data-graph-kind="node"><a href="https://example.com"><text>A</text></a></g></svg>
      """

      assert [{"svg", attrs, _children}] = svg |> Floki.parse_fragment!() |> Links.hide("Orders")
      assert attrs == [{"role", "none"}]
    end

    test "gives a link with no text the name of its node, or of the graph" do
      svg = """
      <svg><a href="https://example.com/graph"><rect width="9" height="9"></rect></a>
      <g id="point" data-graph-kind="node"><a href="https://example.com"><circle r="2"></circle></a></g></svg>
      """

      assert svg |> links() |> Enum.map(&name/1) == ["Graph", "point"]
    end

    test "gives an edge one stop of the Tab key when its line and its label have the same link" do
      svg = """
      <svg><g id="a->b" data-graph-kind="edge" data-graph-from="a" data-graph-to="b" data-graph-arrow="->">
      <a xlink:href="https://example.com/e" xlink:title="go"><path d="M0,0L9,9"></path></a>
      <a xlink:href="https://example.com/e" xlink:title="go"><text>go</text></a>
      <a xlink:href="https://example.com/head"><path d="M0,0L9,9"></path></a></g></svg>
      """

      assert [line, label, head] = links(svg)
      assert Floki.attribute(line, "tabindex") == ["-1"]
      assert Floki.attribute(line, "aria-hidden") == ["true"]
      assert Enum.map([label, head], &name/1) == ["go", "a to b (go)"]
      assert Floki.attribute([label, head], "tabindex") == []
    end

    test "writes the characters of HTML in a name and in a tooltip as entities" do
      figure =
        figure("""
        <svg><g id="a" data-graph-kind="node"><a xlink:href="https://example.com/?x=1&amp;y=2" xlink:title="&lt;b&gt; &amp; c">
        <text>A &amp; "B"</text><text>&lt; C</text></a></g></svg>
        """)

      assert texts(figure, "a > title") == [~s(A & "B" < C)]
      assert texts(figure, "a > g > title") == ["<b> & c"]
      assert count(figure, "a b") == 0
    end

    test "a copy of a part takes no stop of the Tab key" do
      parts = [Builder.part("a", copies: [Builder.copy("b", at: 2)])]
      figure = figure(@graph, elements: parts)

      assert count(figure, "a") == 3
      assert count(figure, ~s(.part-copy > g[aria-hidden="true"] a[tabindex="-1"])) == 1
      assert count(figure, "a[tabindex]") == 1
    end
  end

  describe "the SVG does not change" do
    test "in a graph with no link, apart from aria-hidden on its root" do
      assert [{"svg", _, _}] = tree = @no_link |> String.trim() |> Floki.parse_fragment!()
      [{"svg", attrs, children}] = tree

      assert Links.hide(tree, "Graph") == [{"svg", [{"aria-hidden", "true"} | attrs], children}]
    end

    test "in a graph with the alt option" do
      for alt <- ["The system", ""] do
        figure = figure(@graph, alt: alt)

        for attribute <- ~w(aria-hidden role tabindex),
            do: assert(count(figure, "svg [#{attribute}]") == 0)

        assert count(figure, "a > title") == 0
      end
    end
  end

  describe "D2" do
    # D2 puts the link around the group of a shape, with the key of the shape
    # in Base64 as the class of the group.
    @d2 ~s(<svg><a href="https://example.com"><g class="YQ=="><g class="shape"></g><text>One</text></g></a></svg>)

    test "a part of a shape holds its link, so a step hides the link too" do
      assert {svg, ["a"]} = D2.name(@d2)

      assert [{"svg", [], [{"g", attrs, [{"a", _link, [_shape, _text]}]}]}] =
               Floki.parse_fragment!(svg)

      assert {"id", "a"} in attrs

      diagram =
        struct!(Builder.diagram("graph.d2", elements: [Builder.part("a", at: 2)]),
          svg: svg,
          names: ["a"]
        )

      figure = [diagram] |> one_slide() |> document() |> screen(".diagram") |> only!()
      assert texts(figure, ~s(g[data-on="2"] a)) == ["One"]
    end
  end

  describe "with the tools" do
    @describetag :tmp_dir

    # The name of each link: its `title` child, or else its text.
    defp names(tmp_dir, file, source) do
      path = Path.join(tmp_dir, file)
      File.write!(path, source)
      %{svg: svg} = path |> Builder.diagram() |> Diagram.get_assigns()

      for {"a", _attrs, children} <- svg |> Floki.parse_fragment!() |> Floki.find("a") do
        case children do
          [{"title", _title, name} | _shown] -> Floki.text(name)
          shown -> Floki.text(shown)
        end
      end
    end

    @tag :graphviz
    test "Graphviz: a node, a cluster and an edge", %{tmp_dir: tmp_dir} do
      source = """
      digraph {
        subgraph cluster_x { label="Box"; URL="https://example.com/x"; c [label="Two\\nlines" URL="https://example.com/c"] }
        a [URL="https://example.com/a" label="One"]
        a -> c [URL="https://example.com/e"]
      }
      """

      assert tmp_dir |> names("graph.dot", source) |> Enum.sort() == [
               "Box",
               "One",
               "One to Two lines",
               "Two lines"
             ]
    end

    @tag :d2
    test "D2: a shape, a container and the label of a connection", %{tmp_dir: tmp_dir} do
      source = """
      a: One {link: https://example.com/a}
      box: Box {link: https://example.com/box
        c: See {link: https://example.com/c; tooltip: the tip}
      }
      a -> box.c: go {link: https://example.com/e}
      """

      assert tmp_dir |> names("graph.d2", source) |> Enum.sort() == ["Box", "One", "See", "go"]
    end

    @tag :mermaid
    test "Mermaid: a node of a flowchart, a class and a task", %{tmp_dir: tmp_dir} do
      flowchart = """
      flowchart LR
        a[One] --> b[Two]
        click a "https://example.com/a" "the tip"
      """

      class = """
      classDiagram
        class Shape
        click Shape href "https://example.com/shape"
      """

      gantt = """
      gantt
        dateFormat YYYY-MM-DD
        Task one :t1, 2026-01-01, 3d
        click t1 href "https://example.com/t"
      """

      assert names(tmp_dir, "flow.mmd", flowchart) == ["One"]
      assert names(tmp_dir, "class.mmd", class) == ["Shape"]
      assert names(tmp_dir, "gantt.mmd", gantt) == ["Task one"]
    end
  end
end
