defmodule Expresso.Element.DiagramOutlineTest do
  use ExUnit.Case, async: true

  import Expresso.Test.HTML

  alias Expresso.Builder
  alias Expresso.Element.Diagram.{D2, Graphviz, Outline}

  doctest Outline

  # The fixtures of the tools, named as `Diagram.draw/1` names them, so these
  # tests run without the tools.
  defp graphviz,
    do: "test/fixtures/graphviz/flow.svg" |> File.read!() |> Graphviz.name() |> elem(0)

  defp d2, do: "test/fixtures/d2/flow.svg" |> File.read!() |> D2.name() |> elem(0)

  defp drawn(src, svg, opts \\ []), do: struct!(Builder.diagram(src, opts), svg: svg, names: [])

  describe "Outline.items/1" do
    test "a graph of Graphviz: each cluster holds its nodes, and each node has the edges that leave it" do
      assert Outline.items(graphviz()) == [
               %{
                 label: "App",
                 edges: [],
                 children: [
                   %{label: "web", edges: ["to api"], children: []},
                   %{label: "api", edges: ["to db", "to db (replica)"], children: []}
                 ]
               },
               %{label: "db", edges: [], children: []}
             ]
    end

    test "a graph of D2: a connection with <- leaves its second end" do
      assert [_app, _db, %{label: "cache", edges: ["to db"]}] = Outline.items(d2())
    end

    test "an edge with no direction goes with its first end, and an element with no text has its name" do
      svg = """
      <svg><g id="a" data-graph-kind="node"></g><g id="b" data-graph-kind="node"><text>B</text></g>
      <g id="a--b" data-graph-kind="edge" data-graph-from="a" data-graph-to="b" data-graph-arrow="--"></g></svg>
      """

      assert Outline.items(svg) == [
               %{label: "a", edges: ["with B"], children: []},
               %{label: "B", edges: [], children: []}
             ]
    end

    test "an SVG without marks has no items" do
      assert Outline.items(File.read!("test/fixtures/flow.svg")) == []
    end

    test "the marks of a node give its label and its values, and an edge takes only the label" do
      svg = """
      <svg><g id="a" data-graph-kind="node" data-graph-label="A &amp; co" data-graph-value="40%"><text>x</text></g>
      <g id="b" data-graph-kind="node" data-graph-value="5"><text>B</text></g>
      <g data-graph-kind="edge" data-graph-from="b" data-graph-to="a" data-graph-arrow="-&gt;"></g></svg>
      """

      assert Outline.items(svg) == [
               %{label: "A & co, 40%", edges: [], children: []},
               %{label: "B, 5", edges: ["to A & co"], children: []}
             ]
    end
  end

  describe "Outline.title/1" do
    test "returns the text of the first element with the mark of a title" do
      svg = """
      <svg><title data-graph-kind="title">For a screen reader</title>
      <text data-graph-kind="title"><tspan x="1">On the screen</tspan></text></svg>
      """

      assert Outline.title(svg) == "For a screen reader"
    end

    test "puts a space between two lines of a title" do
      svg =
        ~s(<svg><text data-graph-kind="title"><tspan x="1">Time of</tspan><tspan x="1">a talk</tspan></text></svg>)

      assert Outline.title(svg) == "Time of a talk"
    end

    test "returns nil for a graph with no title, or with an empty title" do
      assert Outline.title(graphviz()) == nil
      assert Outline.title(d2()) == nil
      assert Outline.title(~s(<svg><text data-graph-kind="title"> </text></svg>)) == nil
    end
  end

  describe "the render" do
    test "a graph gets a nested list for a screen reader, and its SVG is hidden from the screen reader" do
      figure =
        [drawn("test/fixtures/graphviz/flow.dot", graphviz())]
        |> one_slide()
        |> document()
        |> screen(".diagram")

      assert count(figure, ~s(.diagram > svg[aria-hidden="true"])) == 1

      assert figure |> texts(".graph-list > li > ul > li") |> Enum.map(&String.trim/1) == [
               "web, to api",
               "api, to db, to db (replica)"
             ]

      assert count(figure, ".graph-list > li") == 2
      assert LazyHTML.attribute(LazyHTML.query(figure, ".graph-list"), "aria-label") == ["Graph"]
    end

    test "a graph with the alt option is one image, with no list" do
      figure =
        [drawn("test/fixtures/d2/flow.d2", d2(), alt: "The system")]
        |> one_slide()
        |> document()
        |> screen(".diagram")

      assert count(figure, ".graph-list") == 0
      assert count(figure, "svg[aria-hidden]") == 0
      assert LazyHTML.attribute(figure, "role") == ["img"]
    end

    test "a graph with an empty alt option is decorative, with no list" do
      figure =
        [drawn("test/fixtures/d2/flow.d2", d2(), alt: "")]
        |> one_slide()
        |> document()
        |> screen(".diagram")

      assert count(figure, ".graph-list") == 0
      assert LazyHTML.attribute(figure, "aria-hidden") == ["true"]
      assert LazyHTML.attribute(figure, "role") == []
    end

    test "a diagram of an SVG file gets no list" do
      figure =
        [Builder.diagram("test/fixtures/flow.svg")]
        |> one_slide()
        |> document()
        |> screen(".diagram")

      assert count(figure, ".graph-list") == 0
      assert count(figure, "svg[aria-hidden]") == 0
    end
  end
end
