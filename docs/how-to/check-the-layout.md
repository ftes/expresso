# Check that a deck fits the screen

This guide shows how to find the parts of a deck that do not fit the screen of the talk.
Such a part can be an element that goes past an edge, or a line of code that breaks. It can
also be an element under the slide number, or a chart, a diagram or a tree with text that
is too small to read. The layout check
of the presenter finds these parts at each step. For each value of the check, see
[The layout check](../reference/layout-check.md).

## Check a deck in a browser

1. Render the deck:

   ```sh
   mix expresso deck.exs deck.html
   ```

2. Open `deck.html?check` in the browser.
3. Make the window the same size as the screen of the talk, such as 1920 × 1080. The size of
   the window changes the layout. A full screen with the key `f` gives the size of the screen.
4. Reload the page. The check runs after the load.
5. Read the report in the lower right corner. The first line gives the size of the window
   and the number of problems.
6. Click a problem. The presenter goes to its slide and its step.
7. Correct the deck. Then do the steps again until the report gives no problems.

The console of the browser gets the same lines as the report.

## Read a report

This deck has two problems. The code of slide 1 has a line that is too long, and the box of
slide 2 moves too far at step 2:

```elixir
defmodule Examples.LayoutCheck do
  use Expresso

  slide "a long line" do
    heading "A long line"

    code "elixir" do
      text ~S"""
      def total(orders), do: orders |> Enum.filter(&paid?/1) |> Enum.map(& &1.amount) |> Enum.sum()
      """
    end
  end

  slide "a long move" do
    heading "A long move"

    text_box do
      on 2, set: [x: "12rem"]
      text_area(text: "This box moves past the right edge at step 2")
    end
  end
end

Examples.LayoutCheck
```

The check gives one line for each problem, with the slide and the step:

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/layout-check-dark.png">
  <img alt="The report in the lower right corner gives a line of code that breaks on slide 1, and a text that goes 407 px past the right edge at step 2 of slide 2" src="https://raw.githubusercontent.com/rellen/expresso/media/layout-check.png">
</picture>

To correct the deck, put a line break into the code. Also give the box a smaller distance,
such as `x: "4rem"`. The next two sections give more ways.

## Correct a line of code that breaks

A line breaks when it is longer than the width of its code element. Do one of these:

- Put a line break into the line. Two short lines are easier to read than one long line.
- Give the code element more width. Remove the `columns`, or put the code element in a
  wider `column`.
- Make the code smaller for the whole deck with the `css` option:

  ```elixir
  css ~S"""
  .code pre {
    font-size: 0.46rem;
  }
  """
  ```

## Correct an element that goes past an edge

The report names the innermost element that goes past the edge, such as a formula in a
column. Do one of these:

- Give an image or a diagram a `width` option, such as `width "70%"`.
- Move the element out of a `columns` element, so it gets the full width of the slide.
- Give a smaller distance to an element that moves with `set: [x: ...]` or `set: [y: ...]`.
  The check measures the text of the element, so the distance can be as large as the space
  next to the text.
- Put fewer elements on the slide, or divide the slide into two slides.
- Give a wide formula a smaller size of text. Give the `math` element a class, such as
  `class "small"`. Give the `css` option of the deck a rule, such as
  `.small { font-size: 0.9rem; }`. A derivation with `reveal true` keeps the space of each
  line from its first step, so the check reports a long line at the first step.

## Correct an element under the slide number

The number of the slide covers a part of the element, and the audience cannot read one of
the two. The report names the element, such as
`the shape “Report of 2025” goes under the slide number`. Do one of these:

- Move the element away from the corner. For a shape, give a smaller `x` or `y`.
- For a rectangle or an ellipse with no text, you can also make a frame. Give the shape a
  place and a size that put the whole number inside its border.
- Make the element smaller, such as with the `width` option of an image or a diagram.
- Move the number of each slide with the `css` option of the deck:

  ```elixir
  css ":root { --slide-number-right: 0.2rem; --slide-number-bottom: 0.1rem; }"
  ```

- For a picture behind the full slide, use
  [the `background` option](../reference/background-option.md), which the check does not
  report.

## Correct a chart, a diagram or a tree with small text

A chart, a diagram or a tree takes the height that is left in the slide, and its text
becomes smaller with it. The report gives the size of the smallest text, such as
`the text in the chart “Energy” is 10.2 px, less than 1/60 of the window height (12 px)`.
Do one of these:

- Make the heading shorter. At 1280 × 720, a heading of three lines takes approximately one
  half of the window.
- Move the other elements of the slide, such as a text area or a footnote, to a different
  slide.
- Move the element out of a `columns` element, so it gets the full width of the slide.
- For a diagram, give its text a larger font size in its SVG file.
- For a tree, put fewer nodes in its widest level, such as with the `limit` or the `layout`
  option.

## Check a deck for a phone

A window that is smaller than 1280 × 720 shows a slide at a smaller scale. Therefore, a slide
that fits a projector usually fits a phone. Three things do not change with the scale. They
are a length in pixels in the `css` option, the text of an SVG file, and an image with a small
natural size.

1. Run the check with the size of a phone in each direction:

   ```sh
   mix expresso deck.exs --check=layout --size 390x844 --size 844x390
   ```

2. Read each line with `(390 × 844)` or `(844 × 390)`.
3. For a rule of the `css` option that gives a length in pixels, write the length in
   `rem`. 48 pixels are 1rem.

See [The size of a slide](../reference/slide-size.md).

## Check a deck with no window

`mix expresso deck.exs --check=layout` runs the check in a headless browser at
1920 × 1080, writes the problems, and exits with the status 1 for a problem. A continuous
integration job can run it. See [Check a deck before the talk](check-a-deck.md).
