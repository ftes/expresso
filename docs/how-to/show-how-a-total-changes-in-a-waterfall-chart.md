# Show how a total changes in a waterfall chart

This guide shows how to explain how one number becomes another number with a waterfall chart.
It shows how to build the total from its changes step by step and how to compare a plan with
the actual result. It also shows how to move the chart from one year to the next. For each
option, see [a waterfall chart](../reference/chart-element.md#a-waterfall-chart).

## Build a total from its changes

Write a `chart :waterfall` with one series. The first value is the start, each other number
is a change, and `:total` marks a total column. The chart calculates each total, so you write
no total two times. To make sure of the data, write `{:total, value}`. The compiler then
refuses the chart when the sum before the total is different.

`reveal true` shows the start and the totals at the first step, and each change at its own
step after it. Each total grows or shrinks with each change, and its value counts. `spans
true` draws an arrow from each total to the next total with the sum of the changes between
them. The effect `:grow` grows each change from its base:

```elixir
defmodule Examples.WaterfallCash do
  use Expresso

  slide "cash" do
    heading "Where the cash went"

    chart :waterfall do
      title "Cash in 2025, in thousands of dollars"
      value_label "Cash (k$)"
      categories ["Start", "Sales", "Services", "Mid year", "Grants", "Interest", "Costs", "End"]
      series "Cash", [50, 40, 30, :total, 10, 20, -50, {:total, 100}]
      reveal true
      spans true
      effect :grow
    end
  end
end

Examples.WaterfallCash
```

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/waterfall-cash-dark.gif">
  <img alt="A waterfall chart of the cash in 2025: the start and the two totals show first, then each change grows from the column before it, and the totals grow with it" src="https://raw.githubusercontent.com/rellen/expresso/media/waterfall-cash.gif">
</picture>

To show each later total only when its last change shows, write `totals :complete`.

## Show the heading before the chart

A chart with no `at` option shows when its slide opens. To open the slide with its heading
only, write `at from: 2` in the chart. The chart then shows at step 2 with its start and its
totals, and each change shows at its own step after it:

```elixir
slide "cash" do
  heading "Where the cash went"

  chart :waterfall do
    title "Cash in 2025, in thousands of dollars"
    categories ["Start", "Sales", "Services", "End"]
    series "Cash", [50, 40, 30, :total]
    at from: 2
    reveal true
  end
end
```

| Step | The slide shows |
| --- | --- |
| 1 | The heading |
| 2 | The chart, with the start and the total |
| 3 | The change of the sales |
| 4 | The change of the services |

`pause()` in front of the chart does not do this. It adds 1 to the counter of the slide, but
the chart has no `at` option, so it still shows when the slide opens. For each form of the
`at` option, see [the overlay options](../reference/overlay-options.md).

## Compare a plan with the actual result

When the changes are small and the total is large, cut the value axis with `value_range`. A
break mark then shows that the columns do not start at zero. `direction :horizontal` puts
the categories down the left side, so a long name has space. `highlight` puts one change, or
the plan and the actual result, in focus at each step:

```elixir
defmodule Examples.WaterfallBudget do
  use Expresso

  slide "budget" do
    heading "Plan and actual"

    chart :waterfall do
      title "The budget of the platform team, in thousands of dollars"
      value_label "Budget (k$)"

      categories [
        "Plan for the year",
        "Two new engineers",
        "Travel to customers",
        "Cloud discount",
        "Actual spend"
      ]

      series "Budget", [900, 60, -30, 4, {:total, 934}]
      direction :horizontal
      value_range {800, 1000}
      highlight ["Two new engineers", ["Plan for the year", "Actual spend"]]
    end
  end
end

Examples.WaterfallBudget
```

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/waterfall-budget-dark.gif">
  <img alt="A horizontal waterfall chart of a budget from 800 to 1000: the two new engineers are in focus, then the plan and the actual spend" src="https://raw.githubusercontent.com/rellen/expresso/media/waterfall-budget.gif">
</picture>

## Move the chart from one year to the next

Put each year into a frame. A CSV file can hold the frames. The `frames` option names the
column of the year, the next column holds the category, and the last column holds the values.
A cell holds a change, `total`, or `total` and the value that the sum must agree with. The
`root` option of the deck makes the path of the file relative to the deck:

```
year,Quarter,Cash
2024,Start,50
2024,Sales,40
2024,Services,30
2024,Costs,-60
2024,End,total
2025,Start,60
2025,Sales,55
2025,Services,20
2025,Costs,-45
2025,End,total 90
```

```elixir
defmodule Examples.WaterfallYears do
  use Expresso

  root __DIR__

  slide "years" do
    heading "Two years of cash"

    chart :waterfall do
      title "Cash in 2024 and 2025, in thousands of dollars"
      src "waterfall_years.csv"
      frames "year"
      value_label "Cash (k$)"
    end
  end
end

Examples.WaterfallYears
```

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/waterfall-years-dark.gif">
  <img alt="A waterfall chart that moves from 2024 to 2025: each column moves to its new place, and the totals count to their new values" src="https://raw.githubusercontent.com/rellen/expresso/media/waterfall-years.gif">
</picture>

At the step of each later frame, each column moves to its place in that frame, and the
totals count to their new values. Each frame has its totals at the same categories.

## Change the colors

A total takes `--waterfall-total`, an increase takes `--waterfall-up` and a decrease takes
`--waterfall-down`. Set them in [the css option](../reference/css-option.md) of the deck:

```elixir
css ".chart-waterfall { --waterfall-total: var(--chart-3); --waterfall-down: var(--warning); }"
```
