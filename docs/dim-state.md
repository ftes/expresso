# A dim state with a color for each role

This document gives a plan for the state `dim`, and the record of its result. The code
contains this plan. The plan depends on pull request #128, which adds the APCA minimums to
each theme. The document ends with five decisions, and each is settled. "Result"
gives the five places where the code is different from the plan.

## Problem

The state `dim` gives an element a filter with one opacity, the dim opacity of the theme.
The filter applies that opacity to each color of the element. After #128, the dim opacity
is the smallest multiple of 0.05 that keeps each role of text at 3:1 and at Lc 30 on its
background. "Contrast of a theme" in `docs/architecture.md` gives the formulas.

Each role is near its own minimum, because the palette adjusts a role only until it meets
the minimum. Thus the role with the lowest contrast sets the opacity for all the roles. A
dimmed list item has only the color of the text, but it dims as little as a dimmed comment
can dim.

This table gives the shared opacity of #128, and the opacity that each role could take
alone at the same minimums. A lower value dims more.

| Theme | Shared | `text` | `muted` | `accent` | `code_text` | `code_comment` | `code_keyword` | `code_string` |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `:default` | 0.8 | 0.45 | 0.65 | 0.7 | 0.45 | 0.7 | 0.6 | 0.8 |
| `:github` | 0.8 | 0.6 | 0.8 | 0.75 | 0.6 | 0.8 | 0.65 | 0.55 |
| `:solarized_light` | 0.8 | 0.75 | 0.8 | 0.75 | 0.8 | 0.8 | 0.8 | 0.8 |
| `:tokyo_night_light` | 0.75 | 0.65 | 0.7 | 0.75 | 0.65 | 0.75 | 0.75 | 0.75 |
| `:dracula` | 0.65 | 0.45 | 0.6 | 0.6 | 0.45 | 0.65 | 0.65 | 0.5 |
| `:catppuccin_mocha` | 0.65 | 0.5 | 0.65 | 0.65 | 0.55 | 0.65 | 0.65 | 0.55 |
| `:gruvbox_dark_hard` | 0.65 | 0.55 | 0.65 | 0.65 | 0.55 | 0.6 | 0.6 | 0.6 |
| `:solarized_dark` | 0.65 | 0.65 | 0.65 | 0.6 | 0.6 | 0.6 | 0.6 | 0.6 |
| `:tokyo_night_storm` | 0.65 | 0.6 | 0.6 | 0.6 | 0.65 | 0.65 | 0.65 | 0.6 |

The text of `:default` and `:dracula` could dim to 0.45, in place of 0.8 and 0.65. The gain
is small for a theme with a text of low contrast, such as `:solarized_light`.

## Constraints

- Each dimmed color stays at 3:1 and at Lc 30 on its background, the minimums of #128.
- The output stays one HTML file. CSS cannot calculate a contrast, so `Expresso.Palette`
  calculates each dimmed color at compile time.
- The change of the state animates, as the filter animates today.
- The `css` option of a deck can replace a role, such as `--text`. A deck that does this
  must still dim.

## Plan

1. `Expresso.Palette` calculates a dimmed color for each role of text. The dimmed color is
   the blend of the role and its background at the smallest multiple of 0.05 that keeps
   the role at 3:1 and at Lc 30. The struct gets a field `dimmed`, a map from each role to
   its dimmed color.
2. `Palette.declarations/1` writes one custom property for each dimmed color, such as
   `--text-dim` and `--code-comment-dim`.
3. The renderer writes `--dimmed: 1` next to `--dim: 1` in the rule of each `on` entity with
   the state `dim`. `--dimmed` is a registered number that inherits, so each element inside
   a dimmed element is dimmed too. An element inside the dimmed element that has its own
   `on` entity does not reset it.
4. `assets/style.css` reads each role through a mix of the role and its dimmed color:
   `color-mix(in srgb, var(--text-dim) calc(var(--dimmed, 0) * 100%), var(--text))`. The
   style sheet reads a role of text in 16 places, and the highlight rules of
   `Expresso.Highlight` read the roles of code. Each place gets the mix.
5. The filter of `[data-el]` keeps `--opacity` and the blur of an effect, and it loses the
   term of `--dim`. The transition of `--dimmed` animates the change.
6. The tests make sure that each dimmed role meets its minimums, and that the next step of
   0.05 fails. An e2e test reads the computed color of a dimmed item and of a dimmed
   comment, and it compares them with the dimmed colors of the palette.
7. The documents change: "Contrast of a theme" in `docs/architecture.md`, the table of
   `docs/reference/theme-option.md`, the state `dim` in
   `docs/reference/overlay-options.md` and the custom properties in
   `docs/reference/css-option.md`.
8. A sweep of each step of the Line 4 deck, on a dark theme and on a light theme, measures
   each dimmed text in a browser. The stills of the gallery change on the next push to
   `main`.

## Alternatives

| Alternative | Result | Why the plan does not use it |
| --- | --- | --- |
| A dimmed element shows each color of code in the color of the code text, and it dims with the opacity of the text | A dimmed line dims to 0.45 on `:default`. The CSS is one rule. | The dimmed line loses its syntax colors. |
| Lower minimums for a dimmed element | Each theme dims more. | A dimmed element must stay readable. #128 sets the minimums. |
| A blur or a lighter weight of the font | The element looks less important. | A blur makes the text less readable. A different weight changes the width of the text and moves the layout. |

## Decisions

Each decision is settled.

1. **A color for each role.** Each role gets its own dimmed color, so a dimmed line of code
   keeps its syntax colors. The alternative gives all the code of a dimmed element one
   color. It is simpler, and it loses the syntax colors.
2. **A mix in sRGB.** `Color.blend/3` calculates in sRGB, so the color of the browser
   agrees with the color that the palette measured. A mix in OKLab looks smoother, but the
   palette must then calculate in OKLab too, and the two calculations can disagree.
3. **`--dim-opacity` stays.** The plan kept it for one release, and the style sheet did
   not read it. The result changes this decision: an image, an SVG file and an embed dim
   with `--dim-opacity`, so the property stays, and it is not deprecated. "Result"
   tells why.
4. **A nested dimmed element does not dim two times.** The inherited property `--dimmed`
   carries the state to each element inside a dimmed element. A nested element with the
   state `dim` stays at the dimmed colors. The dimmed colors are the minimums, so a second
   multiplication would make the text unreadable.
5. **A deck can give a graphic an opacity of its own.** Issue #358 asked for this decision.
   `--dim-opacity` comes from the weakest role of text. At a `dim_contrast` of 4.5, each
   light built-in theme has a role near 4.5:1, so the opacity is 1.0 and no graphic dims.
   The `dim_contrast` option gives a minimum for text, and a graphic has no contrast of
   text that the option can measure. We compared three designs:

   | Design | Effect | Cost |
   | --- | --- | --- |
   | A. No change | A graphic dims only when each role of text dims. | Graphics do not dim with a light theme at 4.5. |
   | B. A value in each theme | A theme gives a fixed opacity for graphics. | Each deck changes, and a graphic with text in it can fall below the minimum. |
   | C. An option of the deck | `dim_graphic_opacity 0.5` gives the opacity. | One more option. |

   We selected design C. A deck without the option renders as before, and the user who
   gives the option accepts the opacity for the text in a graphic.

## Result

The code follows the plan, with five changes:

1. **The state also reads `--dim`.** The color of a dimmed element mixes with
   `max(var(--dim, 0), var(--dimmed))`. Without a rule that reads `--dim`, the verifier of
   the properties warns that the theme does not use the state `dim`.
2. **A `dim` key of `set` also sets `--dimmed`.** `set: [dim: 0.3]` dims part of the way,
   and the renderer writes `--dimmed: 0.3` with it. The colors then move 30% of the way to
   their dimmed colors.
3. **The text of code has its own dimmed color.** A line of code takes the dimmed color of
   `--code-text`, and not of `--text`, because the background of the code is different.
   The property `--dim-color` gives the dimmed color to the element, and `.highlight`
   sets it to `--code-text-dim`.
4. **A graphic dims with one opacity.** An image, an SVG file, an embed and a video have
   colors that the palette does not know. Also, an SVG draws with `fill` and not with
   `color`. Such a graphic inside a dimmed element dims with `filter: opacity(...)` and
   `--dim-opacity`, as before. The rule applies on a slide, on a page of the handout view
   and on a copy of a slide in the menu. A part of a diagram dims in the same way with its
   own state. Thus decision 3 changes, and `--dim-opacity` stays.

   An icon, the icon of a callout and a line of the `shape` element draw with
   `currentColor`. They take the dimmed color of their role, and the opacity rule does
   not apply to them, so they do not dim two times. The rule has no specificity, so the
   filter of an element with an `on` entity replaces it on the root of an element.

5. **`--dim-graphic-opacity` replaces `--dim-opacity` for a graphic.** The renderer writes
   the `dim_graphic_opacity` option as one `:root` rule after the rules of the theme. The
   rule of a graphic and the rule of a part of a diagram read
   `var(--dim-graphic-opacity, var(--dim-opacity))`. The rule applies to each variant of the
   theme and to paper. The warning for a theme that does not dim then names only the roles
   of text. `docs/reference/dim-graphic-opacity-option.md` gives the option.

A rule of a deck that gives a color to text does not dim by itself. "Make a color of your
own dim" in `docs/how-to/style-one-slide.md` gives the steps for such a rule.

### A later change: a bar for the state `highlight`

Issue #607 gave the state `highlight` a mark on each element. Before the change, only a
line and a token of a code element read `--highlight`, so the state had no effect on a
different element. The maintainer selected a mark, and not a warning of the compiler.

- The theme draws a bar in the accent color at the left of the element. It has the place
  and the width of the bar of a line of code in focus.
- The bar is a `::before` pseudo-element with an absolute position, so the content of the
  element does not move. The filter and the transform of an element with an identity make
  the element the containing block of the bar.
- The bar of a row of a table is a pseudo-element of the first cell, and not of the `tr`.
  CSS puts each child of a `tr` that is not a cell into an anonymous cell, also with an
  absolute position. In issue #834, that cell took the first column and each cell of a row
  with an `on` entity moved. The first cell has `position: relative`, because WebKit does
  not make a `tr` a containing block from its filter or its transform.
- The compiler registers `--highlight` with no inheritance. The element copies the value
  into `--highlight-bar`, which the pseudo-element reads.
- The bar is a background color, and not a `box-shadow`. In forced colors, it has the
  color `CanvasText`. On paper, it asks for its exact color.
- A box of a tree is in an SVG, so its bar is a `rect` and not a pseudo-element. The bar is
  inside the box. The bar of an item and of a footnote is at the left of the marker.
- A pseudo-element does not show in an SVG or in MathML. Thus a part of a diagram, a part
  of a formula and a series of a chart get no bar, and the reference tells the user so.
