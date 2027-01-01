# `diagram` element

The `diagram` element shows an SVG file as a part of the document. Each `part` names an
element of the file, and that element can show, hide, move or change at steps.

```elixir
slide "the flow" do
  diagram "flow.svg" do
    width "60%"

    part "arrow", at: [from: 2]

    part "output" do
      at from: 3
      on 4, state: :alert
    end
  end
end
```

`Expresso.Builder` takes the same options, such as
`diagram("flow.svg", width: "60%", elements: [part("arrow", at: [from: 2])])`.

## Options of the diagram

| Option | Value | Effect |
| --- | --- | --- |
| The first argument | The path of an `.svg` file, or of a `.dot`, a `.gv`, a `.d2` or a `.mmd` file | The diagram, or the source of a graph. A path is relative to [the root option](root-option.md) of the deck, or to the working directory of the command. See [A graph from Graphviz](#a-graph-from-graphviz), [A graph from D2](#a-graph-from-d2) and [A diagram from Mermaid](#a-diagram-from-mermaid). |
| `source` | A string | The source of a graph in the deck, in place of a file. It needs `lang`. A diagram takes the first argument or `source`, and not both. |
| `lang` | `:mermaid` | The language of `source`. A file gives its language with its extension, so a file takes no `lang`. |
| `width` | A CSS width, such as `"900px"` or `"60%"` | The width of the diagram. A percentage is relative to the width of the slide. The default is the width that the file gives, and it does not follow [`scale :fit`](scale-option.md). Give a diagram of such a deck a width. |
| `alt` | A string | The text of the diagram for a screen reader. The diagram then has the role `img`, and a screen reader reads this text, and not the text of the SVG. Without it, a screen reader reads the text of the SVG, or the list of a graph. See [A graph and a screen reader](#a-graph-and-a-screen-reader). With an empty string, the diagram is decorative. See [A decorative diagram](#a-decorative-diagram). |
| `class` | CSS class names | See [the class option](class-option.md). |
| `morph` | A string | A key of the morph. See [the morph option](morph-option.md). |
| `layout` | For Graphviz, `:dot`, `:neato`, `:fdp`, `:sfdp`, `:circo` or `:twopi`. For D2, `:elk` or `:dagre`. | The layout engine of the tool. The default is `:dot` for Graphviz and `:elk` for D2. Pele has one layout, so a Mermaid diagram takes no `layout`. |
| `edges` | `:follow` or `:own` | When an edge of a graph without its own part shows. The default is `:follow`. See [The edges of a graph](#edges-of-a-graph). |
| `colors` | `:theme` or `:tool` | The colors of a graph. The default is `:theme`. See [The colors and the font of a graph](#colors-and-font-of-a-graph). |
| `font` | The path of a directory with TTF files | The font of the text in a graph. The default is the font of the built-in theme. A path is relative to the root option of the deck. |

## Options of a part

| Option | Value | Effect |
| --- | --- | --- |
| The first argument | A string | The `id` of an element in the SVG file, or the name of an element in a graph. |

A diagram and a part each take the overlay options, such as `at`, `effect` and the `on`
entity. The `on` entity of a part also takes `move_to`. See
[the overlay options](overlay-options.md#on).

## A graph from Graphviz

A `.dot` or a `.gv` file is the source of a graph in the language of Graphviz. The render
runs Graphviz on the source, and the diagram shows the SVG that Graphviz draws. A part names
a node, an edge or a cluster in the words of the source:

```elixir
slide "the system" do
  diagram "system.dot" do
    layout :dot

    part "web"
    part "web->api", at: [from: 2]
    part "api", at: [from: 2]

    part "cluster_app" do
      on 3, state: :alert
    end
  end
end
```

| Element | Name | Example |
| --- | --- | --- |
| A node | The name of the node | `web` |
| A cluster | The name of the subgraph | `cluster_app` |
| An edge | The two ends, with `->` in a `digraph` and `--` in a `graph` | `web->api` |
| A second edge between the same ends | The name of the first edge, then `:2` | `web->api:2` |

An element with an `id` in the source, such as `db [id="store"]`, keeps that `id`, and a
part names it with the `id`. A part with a name that the graph does not have stops the
render, and the message lists the names that the graph has.

The layout engines `:sfdp`, `:circo` and `:twopi` draw no cluster. With them, a part cannot
name a cluster.

The render finds the program `dot` on the `PATH`. The variable `EXPRESSO_DOT` gives a
different path. A deck without a graph does not need Graphviz.

The watch mode renders the deck again after a change to the source. It keeps the SVG of each
graph. It thus runs the tool again only after a change to the source, the `layout` option, the
font or the program of the tool. D2 can import a different file of D2 into a source. The watch
mode does not find a change to that file, so save the source again after such a change.

The graph gets the colors and the font of the theme. See
[The colors and the font of a graph](#colors-and-font-of-a-graph).

## A graph from D2

A `.d2` file is the source of a graph in the language of D2. The render runs D2 with the
layout engine ELK, or with the engine of the `layout` option. A part names a shape, a
container or a connection by its key in the source:

```elixir
slide "the system" do
  diagram "system.d2" do
    part "app.web"
    part "app.web->app.api", at: [from: 2]
    part "app.api", at: [from: 2]
    part "db", at: [from: 3]

    part "app" do
      on 4, state: :alert
    end
  end
end
```

| Element | Name | Example |
| --- | --- | --- |
| A shape | Its key, with the keys of its containers | `app.web` |
| A container | Its key | `app` |
| A connection | The keys of the two ends and the arrow, with no spaces | `app.api->db`, `db<-cache` |
| A connection inside a container | The key of the container in front of each end | `app.web->app.api` for `web -> api` in `app` |
| A second connection between the same ends | The name of the first connection, then `:2` | `app.api->db:2` |

ELK draws each connection with right angles. Dagre is approximately seven times faster,
but ELK takes only some seconds for a graph of a slide.

The render finds the program `d2` on the `PATH`. The variable `EXPRESSO_D2` gives a
different path. D2 holds the font in the SVG.

## A diagram from Mermaid

A `.mmd` file is the source of a diagram in the language of Mermaid. The `source` option with
`lang: :mermaid` gives the same source in the deck. The render draws it with
[Pele](https://pele.run) in Node. [Draw a diagram from
Mermaid](../how-to/draw-a-diagram-from-mermaid.md) gives the steps. A part names a node, a
subgraph or an edge of a flowchart by its id in the source:

```elixir
slide "the system" do
  diagram "system.mmd" do
    part "web"
    part "web->api", at: [from: 2]
    part "api", at: [from: 2]
    part "db", at: [from: 3]
  end
end

slide "a small flow" do
  diagram source: "flowchart LR\n  a --> b", lang: :mermaid
end
```

| Element of a flowchart | Name | Example |
| --- | --- | --- |
| A node | Its id | `web` for `web[Web]` |
| A subgraph | Its id | `app` for `subgraph app [App]` |
| An edge | The ids of the two ends and the arrow: `->`, `<->`, or `--` for an edge with no head | `web->api` |
| A second edge between the same ends | The name of the first edge, then `:2` | `api->db:2` |
| An edge with an id in the source | That id | `e1` for `web e1@--> api` |

The label of an edge shows at the steps of its edge.

A swimlane diagram and an agent flow name their parts as a flowchart does. A lane or a flow
is a container, such as `Presenter` for `subgraph Presenter` and `intake` for
`flow intake["Intake"]`. A collapsed flow is one node, and an edge to one of its members
goes to the flow, such as `receive->processing`.

A sequence diagram names its parts in the same way. A message is an edge from one actor to the
other. Thus a message without its own part shows from the step where both of its actors show:

| Element of a sequence diagram | Name | Example |
| --- | --- | --- |
| An actor or a participant, with its lifeline and its activations | Its id | `Web` for `participant Web as Web app` |
| A message | The two actors and the arrow: `<->` for a message with a head at each end, else `->` | `Customer->Web` |
| A second message between the same actors in the same direction | The name of the first message, then `:2` | `Web->Customer:2` |
| A note | `note` and its number, in the order of the source | `note1` |

A class diagram names a relation by its two classes and its arrow. The arrow points to the
end with a marker, such as the triangle of `<|--`:

| Element of a class diagram | Name | Example |
| --- | --- | --- |
| A class | Its id | `Turtle` |
| A namespace | Its id. Each class in it has the namespace as its parent. | `Reef` |
| A relation | The two classes, in the order of the source, and the arrow. The arrow is `->` for a marker at the second class, and `<-` for a marker at the first class. It is `<->` for a marker at each end, and `--` for no marker. | `Animal<-Turtle` for `Animal <\|-- Turtle` |
| A second relation between the same classes in the same direction | The name of the first relation, then `:2` | `Animal<-Turtle:2` |
| A note | `note` and its number from 0, in the order of the source | `note0` |
| The line from a note to its class | The note, `--` and the class | `note0--Turtle` |

A state diagram names a transition by its two states. A composite state is a container:

| Element of a state diagram | Name | Example |
| --- | --- | --- |
| A state | Its id | `Draft` |
| A composite state | Its id. Each state in it, and in each of its concurrent regions, has it as its parent. | `Review` |
| The start and the end of the diagram | `root_start` and `root_end` | `root_start` |
| The start and the end in a composite state | The composite state, then `_start` or `_end` | `Review_start` |
| A transition | The two states and `->` | `Draft->Submitted` |
| A second transition between the same states in the same direction | The name of the first transition, then `:2` | `Draft->Submitted:2` |
| A note | `note` and its number, in the order of the source | `note1` |
| The line from a note to its state | The note, `--` and the state | `note1--Draft` |

An entity relationship diagram names a relationship by its two entities. A relationship has
no direction, so its arrow is `--`:

| Element of an entity relationship diagram | Name | Example |
| --- | --- | --- |
| An entity | Its name in the source | `CUSTOMER` |
| A relationship | The two entities, in the order of the source, and `--` | `CUSTOMER--ORDER` |
| A second relationship between the same entities | The name of the first relationship, then `:2` | `CUSTOMER--ORDER:2` |

A C4 diagram names a relationship by its two ends. A boundary is a container:

| Element of a C4 diagram | Name | Example |
| --- | --- | --- |
| A person, a system, a container or a component | Its alias | `web` for `System(web, "Web store")` |
| A boundary or a deployment node | Its alias. Each shape in it has it as its parent. | `shop` |
| A relationship | The two ends and the arrow: `<-` for `Rel_Back`, `<->` for `BiRel`, else `->` | `customer->web` |

Mermaid keeps one relationship for two ends in the same order, so the last relationship of
the source replaces the others.

An architecture diagram names an edge by its two ends. A group is a container:

| Element of an architecture diagram | Name | Example |
| --- | --- | --- |
| A service or a junction | Its id | `api` |
| A group | Its id. Each service, junction or group in it has it as its parent. | `cloud` |
| An edge | The two ends and the arrow. The arrow is `->` for a head at the second end, and `<-` for a head at the first end. It is `<->` for a head at each end, and `--` for no head. | `web->api` for `web:R --> L:api` |
| A second edge between the same ends with the same arrow | The name of the first edge, then `:2` | `web->api:2` |

A block diagram names an edge by its two ends. A composite block is a container:

| Element of a block diagram | Name | Example |
| --- | --- | --- |
| A block | Its id | `server` |
| A composite block | Its id. Each block in it has it as its parent. | `store` for `block:store` |
| An edge | The two ends and the arrow. The arrow is `->` for a head at the end, and `<-` for a head at the start. It is `<->` for a head at each end, and `--` for no head. | `server->db` |
| A second edge between the same ends with the same arrow | The name of the first edge, then `:2` | `server->db:2` |

A mindmap names each line by the node and its child. A line has no direction, so its arrow
is `--`:

| Element of a mindmap | Name | Example |
| --- | --- | --- |
| A node | Its id, or its text for a node without an id | `root` for `root((Expresso))`, `Code` for `Code` |
| The line from a node to a child | The node, `--` and the child | `root--Elements` |

A requirement diagram names a relationship by its source and its destination:

| Element of a requirement diagram | Name | Example |
| --- | --- | --- |
| A requirement or an element | Its name | `fast` |
| A relationship | The source, `->` and the destination. The type of the relationship is its label. | `bundle->fast` for `bundle - satisfies -> fast` and for `fast <- satisfies - bundle` |
| A second relationship between the same ends in the same direction | The name of the first relationship, then `:2` | `bundle->fast:2` |

A use case diagram names a relationship by its two ends. A system boundary is a container:

| Element of a use case diagram | Name | Example |
| --- | --- | --- |
| An actor or a use case | Its id | `Talk` for `Talk("Give the talk")` |
| A system boundary | Its id. Each use case in it has it as its parent. | `Expresso` |
| A relationship | The two ends and the arrow: `->` for `-->`, `<-` for `<--`, and `--` for `---` and `--` | `Presenter->Talk` |
| A second relationship between the same ends with the same arrow | The name of the first relationship, then `:2` | `Presenter->Talk:2` |

A git graph names each line by the parent commit and the commit. A line has no head, so its
arrow is `--`:

| Element of a git graph | Name | Example |
| --- | --- | --- |
| A branch, with its lane and its label | Its name. Each commit on it has it as its parent. | `feature` |
| A commit | Its id, or the id of Mermaid for a commit without an `id` | `deck` for `commit id: "deck"` |
| The line from a parent to a commit | The parent, `--` and the commit | `deck--chart` |

Give each commit an `id`. Mermaid makes a random id for a commit without one, so a part
cannot name that commit.

A Gantt chart draws no line between two tasks, so each task is a node with no edges:

| Element of a Gantt chart | Name | Example |
| --- | --- | --- |
| A task or a milestone | Its id, or the id of Mermaid for a task without an id, such as `task1` | `write` for `Write the deck :write, 2026-01-05, 5d` |
| The label of a section | The name of the section | `Build` |

A timeline has no edges. A section and a period are containers, so a part of a period shows
its events too:

| Element of a timeline | Name | Example |
| --- | --- | --- |
| A section | Its name | `Early` |
| A period, with its line and its dot | Its text. It has its section as its parent. | `2025` |
| An event | The period, `/` and the number of the event in the period, from 1 | `2025/2` for `Diagrams` in `2025 : Charts : Diagrams` |

A user journey has no edges. A section is a container:

| Element of a user journey | Name | Example |
| --- | --- | --- |
| A section | Its name | `Before` |
| A task | Its text. It has its section as its parent. | `Write the deck` |
| An item in the legend of the actors | The name of the actor | `Presenter` |

The line of the scores and the faces on it show at each step.

A pie has no edges. Each slice is a node:

| Element of a pie | Name | Example |
| --- | --- | --- |
| A slice, with its item of the legend | Its label | `Slides` for `"Slides" : 40` |

The labels of the percentages show at each step.

An XY chart has no edges. Each series is a node, with its bars or its line and points:

| Element of an XY chart | Name | Example |
| --- | --- | --- |
| A series with a title | Its title | `Shop` for `bar "Shop" [30, 60, 80]` |
| A series without a title | Its type and its number among the series of that type, from 1 | `line1` for the first `line`, `bar2` for the second `bar` |

The axes and the grid show at each step.

A quadrant chart has no edges. Each quadrant and each point is a node:

| Element of a quadrant chart | Name | Example |
| --- | --- | --- |
| A quadrant | `quadrant-` and its number, as the source names it | `quadrant-2` |
| A point, with its label | Its text | `Charts` for `Charts: [0.3, 0.8]` |

The axes show at each step.

A radar chart has no edges. Each curve and the label of each axis is a node:

| Element of a radar chart | Name | Example |
| --- | --- | --- |
| A curve, with its item of the legend | Its name in the source | `x` for `curve x["Expresso"]{4, 3, 5}` |
| The label of an axis | `axis-` and the name of the axis | `axis-a` for `axis a["Speed"]` |

The grid and the lines of the axes show at each step.

A sankey diagram names a link by its source and its target:

| Element of a sankey diagram | Name | Example |
| --- | --- | --- |
| A node, with its label | Its name | `Revenue` |
| A link | The source, `->` and the target. The value of the link is its label. | `Sales->Revenue` for `Sales,Revenue,60` |

A treemap has no edges. A section is a container:

| Element of a treemap | Name | Example |
| --- | --- | --- |
| A section | Its name. It has the section around it as its parent. | `Code` |
| A leaf | Its name. It has its section as its parent. | `Elixir` for `"Elixir": 70` |

Two leaves with the same name in two sections get the same name, so a part shows both.

A tree view has no edges. A directory is a container:

| Element of a tree view | Name | Example |
| --- | --- | --- |
| A directory | Its name without the `/`. It has the directory around it as its parent. | `lib` for `lib/` |
| A file | Its name. It has its directory as its parent. | `mix.exs` |

Two files with the same name in two directories get the same name, so a part shows both.

A packet diagram has no edges. Each field is a node:

| Element of a packet diagram | Name | Example |
| --- | --- | --- |
| A field | Its first bit, `-` and its last bit | `0-15` for `0-15: "Source Port"` |
| A field that wraps to the next row | One name for each row | `16-31` and `32-47` for `16-47: "Data"` |

The name is the range of bits, because two fields can have the same label, such as
`Reserved`.

A Venn diagram has no edges. A set, an intersection and a text are nodes:

| Element of a Venn diagram | Name | Example |
| --- | --- | --- |
| A set, with its circle and its label | Its name | `Desirable` |
| The label of an intersection | The sets, with `\|` between them | `Desirable\|Feasible` for `union Desirable,Feasible["Buildable"]` |
| A text in a set | Its id | `D1` for `text D1["Users ask"]` |

An intersection has no shape of its own, so its part shows its label.

An Ishikawa diagram has no edges. The head and each category are nodes:

| Element of an Ishikawa diagram | Name | Example |
| --- | --- | --- |
| The head, the effect | Its text | `A slow deck` |
| A category, with its bone and its causes | Its text | `Assets` |

A cause has no part of its own, so it shows with its category. The spine shows at each step.

An event model names a box by the id of its time frame, because two time frames can show
the same entity. A lane is a container:

| Element of an event model | Name | Example |
| --- | --- | --- |
| A lane | Its label | `Events`, `UI/Automation` |
| A box of a time frame | The id of its time frame. It has its lane as its parent. | `02` for `timeframe 02 command AddSlide` |
| A relation | The source, `->` and the target | `01->02` |

A Cynefin diagram names a transition by its two domains. A domain is a container:

| Element of a Cynefin diagram | Name | Example |
| --- | --- | --- |
| A domain, with its region and its label | Its name | `complex`, `confusion` |
| An item | Its label. It has its domain as its parent. | `User research` |
| A transition | The two domains and `->` | `complex->complicated` |

Each of the five domains is a part, and a domain with no items is a part too.

A railroad diagram has no edges. A rule is a container:

| Element of a railroad diagram | Name | Example |
| --- | --- | --- |
| A rule, with its track | Its name | `heading` for `heading = "#" "words" ;` |
| A reference to a rule | The name of the rule, `/` and the number of the reference, from 1, in the order of the rules and of their definitions. It has its rule as its parent. | `heading/2` |

A terminal, such as `"#"`, shows with its rule.

A Wardley map names a link by its source and its target:

| Element of a Wardley map | Name | Example |
| --- | --- | --- |
| An anchor or a component, with the arrow of its evolution | Its name | `Renderer` for `component Renderer [0.50, 0.40]` |
| A link | The source, `->` and the target | `Deck->Renderer` for `Deck -> Renderer` |

The frame, the stages and the notes show at each step.

A kanban board has no edges. A column is a container:

| Element of a kanban board | Name | Example |
| --- | --- | --- |
| A column | Its id | `todo` for `todo[To do]` |
| A card | Its id, or its text for a card without an id. It has its column as its parent. | `charts` for `charts[Add the charts]` |

Pele draws the 32 diagram types of Mermaid 12.1, and each type has a table on this page. A type
that a later version of Pele adds keeps the `data-id` of Pele as the name of each part, with no
marks. Each part of that type can take steps.

Pele is a library in JavaScript, and Expresso holds a copy of it. The render runs it with
the program `node` on the `PATH`, and the variable `EXPRESSO_NODE` gives a different path.
A deck without a Mermaid diagram needs no Node.

## Colors and font of a graph

A graph gets the colors of the theme, so it changes with the theme and with the dark variant
of a theme. With `colors :tool`, the graph keeps the colors of the tool. Use `:tool` for a
graph with colors that have a meaning.

| Tool | The colors of the theme |
| --- | --- |
| Graphviz | The lines and the text take the color `--text`, and the white background goes away. A color that the source gives, such as `color=red`, stays. |
| D2 | Each class of the D2 palette takes a custom property, such as `--graph-B4` for the fill of a shape. The table below gives the default of each property. The background goes away. |
| Pele | Pele writes each color as a custom property, such as `--pele-fg`, and the theme sets each one. The text and the lines take `--text`. The shapes take a tint of `--accent` with a border of `--accent`. The series of a chart take `--chart-1` to `--chart-8`. |

| Properties | D2 uses them for | Default |
| --- | --- | --- |
| `--graph-N1` | The text | `--text` |
| `--graph-N2`, `--graph-N3` | The text of less importance | `--muted` |
| `--graph-N4` to `--graph-N6` | The lines of less importance and the fills | A mix of `--muted` and `--background` |
| `--graph-N7` | The background | `--background` |
| `--graph-B1`, `--graph-B2` | The lines of the shapes and the connections | `--accent` |
| `--graph-B3` to `--graph-B6` | The fills of the shapes and the containers | A mix of `--accent` and `--background` |
| `--graph-AA2` to `--graph-AA5` | The second colors, such as a cylinder | `--chart-2`, and a mix of it with `--background` |
| `--graph-AB4`, `--graph-AB5` | The third colors | A mix of `--chart-3` and `--background` |

The [css option](css-option.md) can change each property, such as
`.diagram-d2 { --graph-B4: var(--chart-4); }`.

The text of a graph gets the font of the slide. The render gives the font to the tool, so the
tool calculates the size of each box for the text in that font. The default is Atkinson
Hyperlegible, the font of the built-in theme. A deck with a different font gives its TTF files
with the `font` option:

```elixir
slide "the system" do
  diagram "system.d2" do
    font "fonts/inter"
  end
end
```

The directory holds a TTF file for each style: regular, bold, italic and bold italic. The
render reads the family and the style from each file. A style without a file takes the
regular file. In Graphviz, a `fontname` of the source still applies to its element. For
Mermaid, the render reads the advance width of each character from the files, and Pele
calculates the size of each box from those widths. A monospace text in a Mermaid diagram takes
a fixed width of 0.6 times the size for each character.

## A graph and a screen reader

A screen reader reads the text of an SVG in the order of the file, and that order is not the
order of the graph. Therefore a graph without the `alt` option gets a nested list for a
screen reader, and the screen reader reads only the links of its SVG. See
[A link in a graph](#a-link-in-a-graph). The screen and paper do not show the list.

The list holds each container with its nodes, and each node with the edges that leave it.
For the graph of the examples above, a screen reader reads this list:

- App
  - web, to api
  - api, to db, to db (replica)
- db

An edge with a label gets the label in parentheses. For an edge with no direction, such as
`a -- b`, a screen reader reads "with b". The label of a node is the text that it shows, or its
name when it shows no text. With the `alt` option, the diagram is one image with that name, and
it gets no list.

The title of a Mermaid diagram is the name of the list. An `accTitle` in the source replaces
it. The list of a diagram with no title has the name "Graph". The list also holds the values of
these Mermaid diagrams:

| Diagram | The text of an item | Example |
| --- | --- | --- |
| A pie | The label of a part and its percentage. With `showData`, the number of the source comes after it. | "Slides, 40%", or "Slides, 40% (40)" |
| An XY chart | The title of a series, the names of the axes, and each category with its value | "Shop, Orders by Month, jan: 30, feb: 60" |
| A quadrant chart | A point and its place on each axis, from 0 to 1 | "Charts, Low effort to High effort: 0.3, Low value to High value: 0.8" |
| A radar chart | The label of a curve, and each axis with its value | "Expresso, Speed: 4, Memory: 3" |
| A user journey | A task, its score and its actors | "Check the slides, score 4, Presenter, Reviewer" |
| A packet diagram | A field and its bits | "Source Port, bits 0 to 15" |

A series of an XY chart without a title gets the text "Bars" or "Line". Its number comes after
that text when the chart has more than one series of that type, such as "Bars 2". A part of a pie
below 1% gets "less than 1%", because Pele draws no slice for it.

The list holds one item for two parts with the same name, such as two tasks of a user journey
with the same text. Give each part a different text.

The list of two other Mermaid diagrams does not hold their values. Give such a diagram an `alt`
option when the values are important:

- The list of a Gantt chart holds the tasks, and not the sections or the dates.
- The list of a Wardley map holds the components and the links, and not the place of a component
  on the axes.

A graph with no node and no container gets no list, and a screen reader reads the text of its
SVG. [The `--check` option](check-option.md#checks-with-no-tool) gives a note for a diagram with
no list and no `alt` option. It gives no note for a graph with a list.

## A link in a graph

Each tool can put a link on a node:

| Tool | Source |
| --- | --- |
| Graphviz | `web [URL="https://example.com"]` |
| D2 | `web: {link: https://example.com}` |
| Mermaid, in a flowchart | `click web "https://example.com"` |

A click on the node opens the link. The `Tab` key goes to each link that shows at the current
step, the browser shows the focus on the node, and `Enter` opens the link.

A screen reader reads the links before the list of the graph. The name of a link is the text
of its node. A link with no text, such as a link on the line of an edge, gets its name from
the list, such as "web to api". A screen reader does not read the tooltip of a link, such as
the attribute `tooltip` of Graphviz, so do not put important text there only.

Graphviz writes one link on the line of an edge and one on its label. The `Tab` key goes to
the link on the label only.

Do not give the `alt` option to a graph with a link. The graph is then one image, and an image
must not hold a link. `--check=a11y` gives the problem `nested-interactive` for a link with an
`href` attribute.

## A decorative diagram

A diagram with an empty `alt` option is decorative, as an image with an empty `alt` is. A
screen reader skips the diagram:

```elixir
slide "the flow" do
  diagram "flow.svg" do
    alt ""
  end
end
```

The root tag of the diagram has `aria-hidden="true"`, and it has no role. A graph gets no list.
An `alt` that holds only spaces has the same effect.

Use an empty `alt` only for a diagram that gives no information, or when the text of the slide
gives the same information. [The `--check` option](check-option.md#checks-with-no-tool) gives a
note for such a diagram, so you can make sure that each one is decorative.

An image and a diagram are different when they have no `alt` option. An image is then
decorative, and a screen reader reads the text or the list of a diagram.

Do not give an empty `alt` to a diagram with a link. The `Tab` key still goes to the link, and
a screen reader gets no name for it. `--check=a11y` gives the problem `aria-hidden-focus` for a
link with an `href` attribute. It finds no problem in a link with `xlink:href`, which Graphviz
writes.

## Edges of a graph

An edge of a graph joins two nodes. With `edges :follow`, the default, an edge without its
own part shows from the step where both of its ends show:

```elixir
slide "the steps of a graph" do
  diagram "system.dot" do
    part "api", at: [from: 2]
    part "store", at: [from: 3]
  end
end
```

| Edge | Ends | Steps |
| --- | --- | --- |
| `web->api` | `web` shows at each step, and `api` from step 2 | From step 2 |
| `api->db` | `api` from step 2, and `store` from step 3 | From step 3 |

An end is a node or a container with its own part. An end without a part, or with a part
without `at`, shows at each step. An edge with two such ends shows at each step. An end of
an edge in Graphviz is the `id` of its node, so the node `db [id="store"]` is the end
`store`.

An edge with its own part keeps the steps of that part, so an edge can show later than its
ends. With `edges :own`, an edge without a part shows at each step, as an element of an SVG
file does.

## Errors

The render gives an error for these:

- a file that it cannot read, or that is not UTF-8;
- a part with an `id` that the file does not have;
- a `move_to` with an `id` that the file does not have, or with an element that has no shape;
- a `.dot` or a `.gv` file when the render does not find Graphviz, and a `.d2` file when
  the render does not find D2;
- a source that the tool cannot draw, such as a source with a syntax error. The message
  gives the message of the tool;
- a source that holds no graph, such as an empty file or a file with only a comment. The
  message names the source. A graph with no node, such as `digraph {}`, is not an error;
- a source of D2 with more than one board. A board is one drawing, and `layers`,
  `scenarios` and `steps` add boards to a source. Put each board into a file of its own.

The DSL and `Expresso.Builder` give an error for the options `layout`, `edges`, `colors` and
`font` of an `.svg` file. They also give an error for a layout of a different tool. The render
gives an error for a font directory without a TTF file, without a regular file, or with more
than one family.

## Theme and SVG file

The document holds the SVG as elements, and not as a picture. The rules of the theme and
of [the css option](css-option.md) thus apply to the parts of the diagram.

The render removes the XML declaration and the DOCTYPE at the start of the file, because
an HTML document cannot hold them. A file from Graphviz, Inkscape or Illustrator thus
works as the tool writes it.

Each view gets its own copy of the file, with its own `id` values. A gradient or a marker
thus works in each view. An `id` in the document is therefore not the same as the `id` in
the file. Write a rule of the css option with a class of the file, and not with an `id`.

A `<style>` element of the file applies only to its copy. Two files with the same class
names, such as two exports of Adobe Illustrator with `.st0`, thus keep their own colors.
An `#id` selector in the `<style>` element gets the `id` of the copy, so a file from
mermaid-cli keeps its colors. The rules of `@keyframes` and `@font-face` stay as they are.

The `id` of a part can hold a point, a colon or a space, such as `step.1`.

## A part that moves

A part with an `on` entity, or with an effect that moves it, goes into a `g` element with
the class `diagram-part`. The theme moves the `g` element, so the part keeps its own
`transform` attribute. A distance in `set: [x: ..., y: ...]` is in the units of the file.

A part inside a `text` element of the file, such as a `tspan`, can fade, dim and change
its color. It cannot move or get an outline.

## Watch mode

The watch mode renders the deck again after a change to the SVG file, or to the source of a
graph. It runs the tool of a graph again only after a change that changes the graph. See
[A graph from Graphviz](#a-graph-from-graphviz).
