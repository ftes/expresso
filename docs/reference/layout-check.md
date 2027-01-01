# Layout check

The layout check finds the parts of a deck that do not fit the window. `?check` at the
end of the present view's address starts it, such as `deck.html?check`. The speaker
view does not run it.

For the steps of a check, see [Check that a deck fits the screen](../how-to/check-the-layout.md).
To run the check with no window, use [the check option](check-option.md).

## When it runs

The check runs one time, after the load of the document and of its fonts. It shows each
step of each slide in sequence, with the time of each animation at zero, and it measures
the slide at that step. Then the presenter shows the step of the address again.

A browser loads a font only when a slide that shows needs it. The check thus loads each
font of the document first, such as the math font of a formula on a later slide and each
font of the `css` option. Then it measures each step with its real font.

The check measures the window at that time. A change to the size of the window after the
check does not change the report. Reload the page for a new check.

A number that counts, in a stat or in a chart with `count true`, gets its text for the step
at once. Thus the check measures the end value of the count, which is usually the widest
text.

## Problems

| Problem | When | The report gives |
| --- | --- | --- |
| Past an edge | The box of an element goes more than 1 pixel past the left, top, right or bottom edge of the window. | The edge, and the distance in pixels. For two or more edges, the edge with the largest distance. |
| A line breaks | A line of a code element is more than 1.5 times the line height of the element. A code element with `wrap true` breaks its lines on purpose, and the check does not measure them. | The number of lines that break in the code element. |
| Under the slide number | A text, an image, a drawing or a shape goes more than 1 pixel under the number of [the `slide_numbers` option](presenter.md#slide-numbers). | The element. |
| Small text | The smallest text that shows in a chart, a diagram or a tree is smaller than 1/60 of the window height. This limit is 12 pixels at 1280 × 720, and 18 pixels at 1920 × 1080. | The size of that text in pixels, rounded down to a tenth, and the limit in pixels. |

The check measures these elements, and the content of each:

- the heading of the slide,
- each element of a slide: a text box, a text area, an image, a list, a table, a
  quotation, a code element, a formula, a diagram, a video, an embed, a sound, a QR code,
  a shape, a chart, a callout, a table of contents, a stat, an icon, a `columns` element,
  a `column` and a footnote,
- the content of an element: a `math` element, an `img` element, an `svg` element, a
  `pre` element, an `iframe` element and a `table` element.

A line or an arrow of [the shape element](shape-element.md) has an `svg` element that covers
the whole slide. The check therefore measures its `line` element, and not the `svg` element.
The check measures the `svg` element of [the chart element](chart-element.md).

The check does not measure a text that only a screen reader reads. These are the examples:

- the table of a chart,
- the text of [a stat](stat-element.md) for a screen reader,
- the list of [a tree](tree-element.md) and of [a graph](diagram-element.md),
- [a hidden caption](table-element.md) of a table,
- a text with a class of the deck that cuts its box to 1 pixel, or to nothing with
  `clip-path: inset(50%)`.

The check measures what an element shows, and not its box. A tag of the content shows its
box. Each other element shows its text and its content, so the check measures the smallest
box that holds them. A text box is as wide as the slide. Its box thus goes past an edge when
it moves, while its text can stay in the window.

Some boxes cut a long text and end it with an ellipsis, such as the box of a node of
[a tree](tree-element.md) and the bar of [a window](window-option.md). The check measures
only the part of the text inside such a box. A text that the box cuts thus does not go past
an edge when its box stays in the window.

The check does not measure an element that does not show at the step, as an overlay
specifies. It does not measure a part of a diagram, because a part can move past the box of
its diagram.

The check measures the size of text only in the `svg` element of a chart, a diagram or
[a tree](tree-element.md). That `svg` element takes the height that is left in the slide, and
its text becomes smaller with it. Thus a long heading can make the text too small to read,
while the chart stays in the window. The size of a text is its font size times the scale of
the `svg` element on the screen. The check measures each `text` element, and the HTML text
in each `foreignObject` element, such as the boxes of a tree or a formula in a Mermaid
diagram. The check does not measure a text that does not show at the step, such as a frame
of a chart that comes later.

For an edge, an element counts only when no element inside it goes past the same edge. Thus
the report names the innermost element: a formula in a column, and not the column.

The check gives each problem one time, at the first step that has it. Two elements with the
same name give two problems, such as two arrows that go past the right edge.

### Content under the slide number

The check compares the letters of the slide number with the parts of the slide that you
see. It does not use the box of an element, because a box is often as wide as the slide.
These parts count:

- the letters of each text. The empty space over and under the letters does not count, so a
  line of text can be near the number,
- the picture of an image or of a video, and the box of an embed or of the controls of a
  sound. An image that keeps its proportions can leave a part of its box empty, and that
  part does not count,
- each fill and each stroke that shows in the SVG of a diagram, a chart, an icon or a QR
  code, and each box of a tree. The space between them does not count,
- a rectangle or an ellipse of [the shape element](shape-element.md) with a text. The space
  outside the curve of an ellipse does not count,
- a rectangle or an ellipse with no text, when its border goes through the number or covers
  it. The fill of the shape does not change this rule,
- a line or an arrow that goes through the number.

These parts are not a problem, and the check does not report them:

- [the background of a slide](background-option.md),
- a rectangle or an ellipse with no text that holds the whole number inside its border, such
  as a frame around the number or a colored bar at the bottom of the slide,
- the ground of a diagram, which is a rectangle as large as the drawing,
- a fill or a stroke of an SVG that does not show: a transparent color, an opacity of 0, or
  a stroke with the width 0,
- the colored box behind the text of a code element or of a callout,
- a tag that [a template](template-option.md) writes itself, such as a logo in the corner or
  the text of the footer,
- an element that does not show at the step.

The footnotes of a slide keep
[a space for the number](footnote-element.md#space-for-the-slide-number), so a long
footnote is not a problem. The rule works at each size of the window. A slide with no number
gets no such problem.

## Report

The report is an `aside` element with the id `layout-check`, in the lower right corner of
the window. It holds:

- the size of the window, and the number of problems, such as
  `Layout check at 1920 × 1080: 2 problems`,
- one link for each problem, such as
  `Slide 6, step 3: the math “s = o + x” goes 120 px past the right edge` or
  `Slide 2, step 1: the shape “Report of 2025” goes under the slide number`. The link goes
  to the slide and the step of the problem,
- the button `Close`, which removes the report.

The name of an element is its kind and the first 40 characters of its text. An image gives
its `alt` text, a chart gives its title, and a diagram gives the `title` of its SVG. The name
does not hold a text that only a screen reader reads, except when the element has no other
text. It also does not hold these texts:

- the style sheet and the metadata of an SVG,
- the title and the description of a part of an SVG,
- the small copies of a tree with frames, which show on paper.

For small text and for the slide number, a tree gives the `aria-label` of its first list: its
title, and for a tree with frames, also the label of its first frame.

The console of the browser gets one warning for each problem, with the text of its link.
The `body` element gets `data-layout="ok"` for no problem, and `data-layout="problems"`
for one or more problems.

After the report, the page writes the result as JSON into a `script` element with the id
`check-result`, and the `body` element gets `data-check="done"`. The JSON holds the size of
the window and the text of each problem. With `?check=a11y`, and with axe-core in the
document, the page first runs axe-core at each step and in each view. The JSON then also
holds each violation. [The check option](check-option.md) reads this element.

An error can stop the check, such as an error of axe-core. The page then writes the
result with each problem of the layout that it found before the error. The JSON holds no
violation, and its field `error` holds the text of the error.

The report does not show on paper.

## What the check does not find

The check reads the place and the size of each element. It does not find:

- a color with low contrast. The theme option does a check of the colors in a theme. The
  compiler gives a warning for a color of a map under its minimum. See
  [The theme option](theme-option.md). `--check=a11y` runs axe-core, which finds the
  contrast of each text on the slide. See [The check option](check-option.md),
- small text outside a chart, a diagram or a tree, such as the text in an image. Other
  text keeps its size when the window becomes smaller,
- an element that covers another element inside the window. The slide number is the only
  exception, and the check does not read the contrast of the number on a background.
