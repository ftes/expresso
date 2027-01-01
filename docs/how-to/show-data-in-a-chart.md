# Show data in a chart

This guide shows how to draw a bar chart, a line chart and a pie chart. It also shows how to
show the series of a chart one at a time, and how to read the file of a spreadsheet. For each
option, see [The chart element](../reference/chart-element.md).

## Draw a bar chart and show each series at a step

Write a `chart` element with the kind `:bar`, a `title`, the `categories` and a `series`
for each set of numbers. The `reveal` option shows each series at its own step. The slide opens
at step 0 with the axes and no series:

```elixir
defmodule Examples.Chart do
  use Expresso

  slide "orders" do
    heading "Orders each year"

    chart :bar do
      title "Orders and returns each year"
      categories ["2022", "2023", "2024", "2025"]
      reveal true
      series "Orders", [120, 180, 240, 310]
      series "Returns", [14, 22, 19, 25]
    end
  end
end

Examples.Chart
```

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/chart-dark.gif">
  <img alt="The bars of the orders show at step 1, and the bars of the returns show at step 2" src="https://raw.githubusercontent.com/rellen/expresso/media/chart.gif">
</picture>

The `title` names the chart for a screen reader. The document also holds a table of the
values for a screen reader.

## Draw a line chart from a CSV file

Put the numbers into a CSV file. Put the names of the series in the first row and a category
in each other row:

```
Month,Web,Phone,Shop
Jan,420,310,150
Feb,450,360,140
Mar,520,410,160
Apr,610,500,155
May,680,590,170
Jun,720,680,165
```

Give the path of the file in the `src` option. The `dim` option dims each line when the
next line shows, so the audience looks at the new line:

```elixir
defmodule Examples.ChartLine do
  use Expresso

  root __DIR__

  slide "visitors" do
    heading "Visitors each month"

    chart :line do
      title "Visitors each month on the web, by phone and in the shop"
      src "visitors.csv"
      reveal true
      dim true
    end
  end
end

Examples.ChartLine
```

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/chart-line-dark.gif">
  <img alt="The line of the web shows first, then the phone and the shop, and the earlier lines dim" src="https://raw.githubusercontent.com/rellen/expresso/media/chart-line.gif">
</picture>

## Name the axes

A chart from a CSV file takes the first heading of the file, such as `Month`, as the name of
its categories. The name goes under the axis of the categories. Give the `value_label`
option to name the values beside their axis:

```elixir
defmodule Examples.ChartLabels do
  use Expresso

  root __DIR__

  slide "visitors" do
    heading "Visitors each month"

    chart :line do
      title "Visitors each month on the web, by phone and in the shop"
      src "visitors.csv"
      value_label "Visitors"
    end
  end
end

Examples.ChartLabels
```

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/chart-labels-dark.png">
  <img alt="A line chart with &quot;Visitors&quot; beside the axis of the values and &quot;Month&quot; under the months" src="https://raw.githubusercontent.com/rellen/expresso/media/chart-labels.png">
</picture>

A chart with `categories` in the deck has no name for them. Give the `category_label`
option, such as `category_label "Year"`. The option also replaces the heading of a file. A
screen reader reads both names in the table of the chart.

## Draw a chart from a file of a spreadsheet

A spreadsheet can save its table as a CSV file or as a TSV file. You can also copy the cells
and paste them into a text file, which then has a tab between two cells. Give a TSV file a name
that ends in `.tsv`. The chart then reads a tab between two cells:

```
Plant	Orders	Returns
Leeds, Line 4	1,250	84
Leeds, Line 7	980	61
York	1,420	95
Hull	760	40
```

The commas in a category and between the groups of three digits in a number need no change:

```elixir
defmodule Examples.ChartTsv do
  use Expresso

  root __DIR__

  slide "plants" do
    heading "Orders at each plant"

    chart :bar do
      title "Orders and returns at each plant this year"
      src "orders_by_plant.tsv"
    end
  end
end

Examples.ChartTsv
```

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/chart-tsv-dark.png">
  <img alt="A bar chart of the orders and the returns at four plants" src="https://raw.githubusercontent.com/rellen/expresso/media/chart-tsv.png">
</picture>

A spreadsheet puts a cell in double quotes when the cell holds the delimiter. The chart reads
these quotes, so a CSV file can hold the same table:

```
Plant,Orders,Returns
"Leeds, Line 4","1,250",84
```

A spreadsheet with a comma as the decimal mark puts a semicolon between two cells. Give the
`delimiter` option for that file, or for a file with a different character:

```elixir
chart :bar do
  title "Orders and returns at each plant this year"
  src "orders_by_plant.csv"
  delimiter ";"
end
```

The chart does not read a comma as a decimal mark. Before you give such a file to the chart,
change each decimal mark to a period, such as `12.5`.

## Draw a pie chart

A pie has one series, and each category is a slice. The legend gives each slice in
percent:

```elixir
defmodule Examples.ChartPie do
  use Expresso

  slide "hours" do
    heading "Where the hours go"

    chart :pie do
      title "The hours of a week of the line, by machine"
      categories ["Press", "Paint", "Pack", "Stops"]
      series "Hours", [62, 48, 30, 12]
    end
  end
end

Examples.ChartPie
```

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/chart-pie-dark.png">
  <img alt="A pie of four slices, with the name and the part in percent of each slice" src="https://raw.githubusercontent.com/rellen/expresso/media/chart-pie.png">
</picture>

A pie shows parts of one whole. To compare values that are close, use a bar chart. The audience
compares the lengths of bars better than the angles of slices.

You can move the bars, the lines or the slices of a chart from one point in time to the next.
See [Show a change over time in a chart](show-a-change-over-time-in-a-chart.md).

To show the parts of a whole in groups, see
[Show the parts of a whole in a treemap or a sunburst](show-parts-of-a-whole-in-a-treemap-or-a-sunburst.md).

To show how an amount goes from sources to targets, see
[Show flows between nodes in a chart](show-flows-between-nodes-in-a-chart.md).

To compare many items on two measures, with a symbol, a color and a size for each item, see
[Show points in a scatter plot](show-points-in-a-scatter-plot.md).

To show how a start value becomes a total through increases and decreases, see
[Show how a total changes in a waterfall chart](show-how-a-total-changes-in-a-waterfall-chart.md).
