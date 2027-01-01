# Color preferences of a user, and new criteria of WCAG 2.2

This document records an investigation of a deck in forced colors, with the preference
for more contrast, and against three criteria that WCAG 2.2 added. Issue #571 asked for
it. The document gives the state on 2026-11-15, a proposal for each defect, and two
questions for the maintainer. No code changed.

## Method

The browser was Chromium 159 (headless shell), with a window of 1280 by 720 pixels.
Playwright gave the browser the preference with the context option `forcedColors`, and
the color scheme `light` or `dark`. In forced colors with the light scheme, the canvas is
white and the text is black. With the dark scheme, the canvas is black and the text is
white.

The investigation used 24 decks:

- `examples/dsl_deck.exs` and `examples/demo.exs`,
- 18 decks of `examples/animations/`: a callout, five charts, two decks with code, the dim
  state, a footnote, an icon, a stat, a tree, the typewriter effect, a background, a QR
  code, a formula and a video,
- three decks with a diagram: one from an SVG file, one from Graphviz and one from
  Mermaid,
- `chart.exs` with the theme `:dracula`.

The numbers of the tables come from the first 20 decks, unless a row names a different
deck.

A script went through each step of each deck in three modes. It read the color of each
text and of each SVG shape, and it calculated the contrast with the background behind the
element. It made a picture of the first 12 steps of each deck in each mode. A second
script looked at the parts that the presenter script draws, and a third script measured
each control of each view.

The method has these limits:

- The browser gives only a white canvas or a black canvas. A high contrast theme of
  Windows can have different colors, such as yellow on black.
- Nobody used a screen reader. The session has no NVDA and no VoiceOver.
- The script measures a text inside an SVG shape against the slide, and not against the
  shape. The pictures gave the answer for such a text.
- Firefox and Safari are not in this first investigation. The last section gives a measurement
  in Firefox. Safari is still not measured.

## Forced colors

### What the browser changes

In forced colors, the browser replaces the color, the background color, the border color
and the outline color of each HTML element with a color of the system. It removes each
`box-shadow`, each `text-shadow` and each gradient of a background. It does not change the
`fill` and the `stroke` of an SVG element, and it does not change an image.

`assets/style.css` has no rule for forced colors, so a deck gets these changes with no
correction.

### What stays correct

| Part | Result |
| --- | --- |
| The text of a slide | Each of the 921 HTML texts has 21:1, in the two schemes. |
| A callout | The kind color and the tint go away. The icon and the title still tell the kind. |
| The `alert` state | Its outline uses `currentColor`, so it shows. |
| The selected step of the menu | It keeps its outline and its bold text. |
| The selected slide of the overview | It keeps its outline. |
| A tree, a stat, a footnote, an icon | Each text and each line shows. |
| A QR code | It keeps its black modules on its white square. |

### Defects

| Number | Part | What happens | Measurement |
| --- | --- | --- | --- |
| F1 | The text of a chart | The names of the series and the values do not show when the canvas has the tone of the text of the theme. The labels of the axes are weak. | Light theme, dark scheme: 127 of 1056 texts are under the minimum. 73 have 1:1 and 54 have 3:1, and each one is a text of a chart. Theme `:dracula`, light scheme: 19 of the 35 texts of the chart are under the minimum, with 1.07:1 or 1.97:1. |
| F2 | A diagram of Mermaid | The arrow from `Test` to `Release` is black on the black canvas, so its part outside the group does not show. The label `CI` of the group is weak. | `mermaid_flowchart.exs`, dark scheme, from the picture. The diagram from an SVG file and the diagram of Graphviz had no defect. |
| F3 | The progress bar | It does not show. | Its background color is `rgb(0, 0, 0)` on the canvas `rgb(0, 0, 0)`. In the usual mode it is `rgb(52, 101, 164)`. |
| F4 | The laser pointer | It does not show. | Its background color is the canvas color, and its `box-shadow` is `none`. |
| F5 | The pen of the drawing | The line is weak on a black canvas. | `rgb(164, 0, 0)` has 2.6:1 on black. On white it has 8.1:1. |
| F6 | The dim state | A dimmed element looks the same as the current element. | `dim_contrast.exs`, step 2: 9 different text colors in the usual mode, and 1 in forced colors. |
| F7 | A color with a meaning | The colors of code go away, and so does the color of a part of a formula. | `code_config.exs`: 11 text colors become 1. `math_parts.exs`: 3 become 1. |
| F8 | The background of a slide | A gradient goes away. The text stays readable, because the browser sets the two colors. | `background.exs`: 1 element with a background image becomes 0. |

F1 and F2 have the same cause: the browser does not change the `fill` or the `stroke` of
an SVG element. A chart and a diagram keep the text color of the theme, and the canvas
takes the color of the system.

F3 and F4 have the same cause: the part is a box with only a background color.

The rule that removes the `box-shadow` of the laser pointer also applies to the
underline of the `highlight` state and to the cursor of the typewriter effect. The
investigation did not measure these two.

### Alternatives for the content of a slide

| Alternative | Effect | Cost |
| --- | --- | --- |
| A. The slide keeps its colors, with `forced-color-adjust: none` on each slide. | F1, F2, F6, F7 and F8 go away, because the slide shows as its author made it. Each built-in theme has the contrast minimums of WCAG. | The user does not get the colors that the user selected. |
| B. Each part takes the colors of the system. | The user gets the colors of the system in each part. | A chart, a diagram and a formula need a rule for each kind. A diagram from a file of the user cannot get a rule. The dim state needs a mark that is not a color. |
| C. The text takes the colors of the system, and each graphic keeps its colors on a plate with the background color of the theme. | The text obeys the user. A chart, a diagram, a formula with colors and an image show as their author made them, as a photograph does. | F6 and F7 for code still need a mark that is not a color. |

The proposal is alternative C. It is the usual rule for a picture in forced colors, and it
does not need a rule for each kind of chart.

F3, F4 and F5 do not depend on the alternative. The progress bar, the laser pointer and
the pen are parts of the presenter. They can use a color of the system, such as
`Highlight` or `CanvasText`.

**Question 1 for the maintainer:** alternative A, B or C?

## Preference for more contrast

`assets/style.css` has no rule for `prefers-contrast: more`, so the preference changes
nothing.

These are the contrasts of the roles with the background of the theme:

| Role | Default theme | `:dracula` | Minimum for more contrast (WCAG level AAA) |
| --- | --- | --- | --- |
| `--text` | 21:1 | 13.4:1 | 7:1 |
| `--muted` | 7.0:1 | 7.2:1 | 7:1 |
| `--accent` | 5.9:1 | 7.2:1 | 7:1 |
| `--text-dim`, with the default `dim_contrast` of 3 | 3.4:1 | 4.0:1 | 7:1 |
| `--code-text-dim` | 3.5:1 | 3.7:1 | 7:1 |

The text and the muted text have the minimum. The accent of the default theme and the
dimmed roles do not.

The proposal has three parts:

1. For `prefers-contrast: more`, the document gives the dimmed roles the values of
   `dim_contrast 7`. The renderer calculates the dimmed roles for each deck, so it must
   write a second set of values in a media query.
2. A text with the accent color takes the text color.
3. The outline of the focus and of a selected element becomes 3 pixels wide.

**Question 2 for the maintainer:** is this proposal correct, or does the preference stay
with no effect?

## New criteria of WCAG 2.2

| Criterion | Result | Measurement |
| --- | --- | --- |
| 2.4.11 Focus Not Obscured (Minimum) | No defect found. | The Tab key went through the present view, the menu, the list of keys, the overview, the handout view, the speaker view and the dialog of the times. No element covered a control with the focus. |
| 2.5.7 Dragging Movements | No defect found. | The script reads a drag for the drawing only, where the drag is the function. A swipe has a key and a tap as alternatives. The laser pointer and the zoom use no drag. |
| 2.5.8 Target Size (Minimum) | Two controls are 1 pixel too low. | A step row of the menu is 521 by 23 pixels: 10 of the 14 options of `dsl_deck.exs`. The search field of the list of keys is 778 by 23 pixels. The minimum is 24 by 24. |

The sizes come from a window of 1280 by 720 pixels. The font size of the document was 48
pixels in each window at that time, so a different window gave the same sizes. The proposal is a
minimum height of 24 pixels for the two controls.

The present view, the overview, the handout view and the speaker view have no control
that takes the focus. The presenter script reads each key from the document.

The investigation also found two facts that are not new criteria of WCAG 2.2:

- The search field of the list of keys has no outline when it has the focus. It shows
  only its text cursor.
- A slide of the overview is not an element that the Tab key reaches. The arrow keys
  select a slide.

## What the investigation did not do

- A pass with a screen reader.
- A test with a high contrast theme of Windows, with Firefox or with Safari.
- A measurement of the `highlight` state, of the cursor of the typewriter effect, and of
  the bar that marks the code line in focus.
- A test of each element. The 24 decks have no `embed`, no `audio`, no table and no
  speaker notes in forced colors.

The last section of this document gives the results of issue #603 for the last two items,
and for Firefox.

## Plan for the tests

The browser tests can keep the state known:

1. `Expresso.E2E` gets a helper that opens a page with forced colors. The Playwright
   driver takes the option `forcedColors` for a context.
2. A test for each corrected defect: the text of a chart has 4.5:1 or more in the two
   schemes, the progress bar and the laser pointer do not have the canvas color, and a
   dimmed element is different from the current element.
3. A test for the two controls of criterion 2.5.8 at the window size of the tests.

## Issues

The investigation gives four issues. Two of them wait for an answer to a question:

| Issue | Defects | Waits for |
| --- | --- | --- |
| Show the progress bar, the laser pointer and the pen in forced colors | F3, F4, F5 | Nothing. |
| Give the step rows of the menu and the search field a height of 24 pixels | Criterion 2.5.8 | Nothing. |
| Make the content of a slide readable in forced colors | F1, F2, F6, F7, F8 | Question 1. |
| Give more contrast for `prefers-contrast: more` | The table of the roles | Question 2. |

## Result

The maintainer answered the two questions on 2026-11-15:

1. **Question 1:** alternative C. The text takes the colors of the system, and each graphic
   keeps its colors on a plate with the background color of the theme.
2. **Question 2:** the proposal. The preference for more contrast gives the dimmed roles
   7:1, gives a text with the accent color the text color, and makes the outlines wider.

The code changed in one pull request for each issue:

| Issue | Change |
| --- | --- |
| #580 | A step row of the menu and the search field of the list of keys have a minimum height of 24 pixels, in pixels and not in a unit of the font size. A browser test measures them in three window sizes. |
| #579 | In forced colors, the progress bar and a line of the pen have the color `CanvasText`, and the dot of the laser pointer and a line of the highlighter have the color `Highlight`. The dot has a ring of `CanvasText`. The progress bar and the pen then have 21:1 on the canvas, and the dot has 8.7:1 or more. A line of the highlighter has 2.1:1 with its opacity of 0.4, and 1.75:1 in the usual mode. |
| #581 | In forced colors, a chart, a diagram, a formula with a part and an image keep their colors on a plate with the background color of the theme (F1, F2, and F7 for a formula). A dimmed element has an opacity of 0.6 (F6), and a code token in focus has a bar in the color `CanvasText`. The colors of code (F7) and a color or a gradient behind a slide (F8) go away, and the reference tells the user so. An image behind a slide stays, and the browser puts a box with the canvas color behind each text. A table dims with the same opacity. |
| #582 | For `prefers-contrast: more`, each role of text of the theme has 7:1 or more, each dimmed role keeps 7:1, and the outlines of the menu and of the search field are 3 pixels wide. |

The change for #582 is different from the proposal in one part. The proposal gave a text
with the accent color the text color. A measurement of the 27 built-in themes showed that
15 of them have more roles under 7:1, such as the colors of code, and `:solarized_light`
has 5.0:1 for its text. Each role of text with less than 7:1 therefore becomes darker or
lighter until it has 7:1, and it keeps its hue. The accent is one of these roles.

Issue #582 had two more questions, with these answers:

1. The dim state gets no mark that is not a color. A role near 7:1 does not dim, so
   the state `dim` shows less for this user, and the documents tell the user so. The bar
   of the `highlight` option still shows the lines in focus.
2. The preference replaces the `dim_contrast` option of the deck, because 7 is the
   highest value of the option.


The first text of this document told that the font size depends on the window. That was
not correct. A measurement for issue #566 gave 48 pixels for the `html` element, and 22.8
pixels for a step row, in windows from 320 to 1920 pixels wide. The section about
criterion 2.5.8 has the correct text now. The change for issue #590 made the text of a
slide smaller in a small window, and the parts of the presenter kept their size.

Issue #609 settled the controls of a video in forced colors, which the section "Parts
that stay open" gives. The maintainer selected the documents, and not a change of the
code. See "Controls in forced colors" in `docs/reference/video-element.md`, and "A
video in forced colors" in `docs/reference/accessibility.md`.

Issue #607 gave the state `highlight` from an `on` entity a mark. The theme draws a bar in
the accent color at the left of the element, as for a line of code in focus. In forced
colors, the bar has the color `CanvasText`, so it has 21:1 on the canvas. A part of a
diagram, a part of a formula and a series of a chart get no bar, because a pseudo-element
does not show in an SVG or in MathML. `docs/dim-state.md` gives the design.

## Parts that the first investigation did not measure

Issue #603 asked for a measurement of the parts that the first investigation left out. This
section gives the state on 2026-11-16, before and after the change for the issue.

### Method of the second measurement

The browser was Chromium 159 (headless shell), with a window of 1280 by 720 pixels, in four
modes: the usual mode, forced colors with the light scheme, forced colors with the dark
scheme, and `prefers-contrast: more`. A deck had a slide for each part. A script read the
computed styles at each step and made a picture of each part in each mode. The pictures of
the cursor of the typewriter effect come from a run with motion, during the typing.

The default theme is light. Two parts also used the theme `:dracula`, because a dark theme
on a white canvas can give a different defect.

### Results

| Part | Forced colors, light scheme | Forced colors, dark scheme | `prefers-contrast: more` |
| --- | --- | --- | --- |
| The state `highlight` from an `on` entity | No mark. | No mark. | No mark. |
| A code token in focus | A border of 3 pixels in `CanvasText`, from #581. | The same. | A bar in the accent color, with 7.1:1 on the white slide. |
| A line of code in focus | No bar. The dimmed lines have an opacity of 0.6, so the focus shows only while the other lines dim. | The same. | A bar in the accent color, with 7.1:1 on the white slide. |
| A box of a tree in focus, from the `highlight` option | Each box looks the same as the box in focus. | The same. | A dimmed box has a text with 7:1, and the box in focus has 21:1. The dimming shows less, as #582 records. |
| The cursor of the typewriter effect | No cursor. The text still types. | The same. | A cursor in the color of the text, with 21:1. |
| An `embed` of a local HTML file | The page in the frame takes the colors of the system too, and its text has 21:1. The edge of the frame does not show. | The same. | No change. The page keeps the colors of its author. |
| An `audio` element with controls | With a dark theme, the icons of the buttons are white on the white canvas. | With a light theme, the icons of the play button, the volume button and the menu button are black on the black canvas. The pause icon shows. | No change. |
| A `video` element with controls | The browser draws the controls on a white panel under the picture. | The same white panel. The time and the track of the controls do not show. | No change. |
| A table | Each text has 21:1. The lines between the rows have the color `CanvasText`. | The same. | The caption has 7:1, and each other text has 21:1. |
| The notes of the speaker view | Each text has 21:1. A link has `LinkText` with 14:1, and an underline. | Each text has 21:1. A link has 19.6:1. | Each text has 21:1. |
| Firefox | Not measured here. See "Firefox" at the end of this document. | The same. | The same. |

These results need an explanation:

- **The state `highlight`.** Only a line and a token of a code element read
  `--highlight`, and the compiler registers each state with no inheritance. An `on`
  entity can give the state to each element, but the style sheet draws no mark for it,
  also in the usual mode. Forced colors therefore remove nothing. The reference of the
  overlay options gives only `alert` and `dim` for an `on` entity.
- **A line of code in focus.** The key `d` turns off the dimming until the next step. A
  code element where each line is in focus has no dimmed line. In these two cases, the line
  in focus had no mark.
- **A box of a tree.** The `highlight` option of a tree dims a box with the property
  `--dimmed`, and not with the state `dim`. The rule of #581 for a dimmed element reads
  `--dim`, so it did not apply. A box with the state `dim`, from `dim true`, had the
  opacity.
- **An audio element.** The browser draws the controls in the color scheme of the
  document, which is the scheme of the theme. The canvas has the scheme of the system.
- **A video element.** A page with no style sheet gives the same white panel in Chromium,
  so the defect is in the browser. Neither `color-scheme` nor `forced-color-adjust` on the
  `video` element changes it. A video without controls has no panel.
- **Firefox.** This session had only Chromium, and the task did not allow an install. Issue
  #610 later measured Firefox. See "Firefox" at the end of this document.

### Change

| Part | Change |
| --- | --- |
| A line of code in focus | In forced colors, a pseudo-element in the color `CanvasText` is the bar. It has the place and the width of the shadow, so the text does not move. The bar has 21:1. |
| A box of a tree in focus | In forced colors, a box that the `highlight` option dims has an opacity of 0.6, as a dimmed element has. A box inside a dimmed element does not get the opacity two times. |
| The cursor of the typewriter effect | In forced colors, the cursor is a border in the color of the text. A negative margin of the same width keeps the place of each character. The cursor has 21:1. `--type-cursor-color` does not apply in this mode. |
| An audio element | In forced colors, the element has `color-scheme: light dark`, so the browser draws its controls in the scheme of the system. |
| An `embed` | Issue #608 added this change later. In forced colors, the box of the frame has an outline of 1 pixel in the color `CanvasText`, so its edge has 21:1 on the canvas. The maintainer selected the outline, and not a plate, because the page in the frame takes the colors of the system. |

A browser test for each change is in `test/e2e/forced_colors_test.exs`, and it fails
without the change.

### Parts that stay open

- **The controls of a video in forced colors.** The defect is in Chromium. A follow-up can
  report it to Chromium, or a deck can show its video without controls. Issue #609 settled
  it with the documents. See "Result".
- **The edge of an embed in forced colors.** The text of the page is readable, but the
  reader cannot see the area of the frame. A plate, as for an image, or an outline needs a
  decision, because the page in the frame takes the colors of the system. Issue #608 later
  gave the frame an outline. See "Change".
- **The state `highlight` from an `on` entity.** The compiler accepts it, and it has no
  effect in each mode. Issue #607 later gave it a bar. See "Result".
- **Firefox.** Issue #610 measured it. See "Firefox" at the end of this document.

## Native theme and the audio controls

This section gives the state on 2026-11-27. The two browser tests of the audio buttons
failed on a Mac in some runs, and this measurement found the cause. Only the tests and
the documents changed.

### Method of the third measurement

The browsers were Chromium 159 (headless shell) and Chromium 151 (full), on macOS, with the
Playwright option `forcedColors`. Each measurement used a new page. A script counted the
pixels of the play button, of the volume button and of the menu button that have a contrast
of 3:1 or more with the color behind them.

The native theme of Chromium is not the color scheme of the page. On macOS, it is the
appearance of the system. The browser argument `--force-dark-mode` makes it dark on each
computer, and no argument makes it light. Playwright sets the color scheme of the page,
but not the native theme.

### Results of the third measurement

In forced colors, Chromium inverts the icons of the audio controls when its native theme
is dark. The two browsers agree.

| Native theme | Scheme of the user | Icons with `color-scheme: light dark` | Icons with `color-scheme: only light` and `forced-color-adjust: none` |
| --- | --- | --- | --- |
| Light | Light | They show. | They show. |
| Light | Dark | They show. | They have the color of the canvas. |
| Dark | Light | They have the color of the canvas. | They have the color of the canvas. |
| Dark | Dark | They have the color of the canvas. | They show. |

- The rule of the change for #603, `color-scheme: light dark`, is correct only for a light
  native theme. The measurement for #603 used only a light native theme.
- No rule of the style sheet made the icons show in each of the four combinations.
- A `background-image` behind the buttons has no effect. A `background-color` with
  `forced-color-adjust: none` also has no effect. The area of the controls keeps the color
  of the canvas.
- The time of the audio element shows in each combination.
- Without forced colors, the native theme has no effect on the icons.

### What the measurement does not tell

Each measurement used the Playwright option `forcedColors`, which only imitates the mode.
For a real user, Chromium turns on forced colors only on Windows, when the user selects a
high contrast theme. macOS and Linux have no such mode in Chromium. Thus a user of
Chromium or Edge on Windows is the reader that this defect can affect, and nobody measured
that system.

It is not known which of the four combinations that user can have. If the theme of the
Windows apps and the high contrast theme are independent, each combination is possible. A
user with a dark native theme then cannot see the icons of the buttons.

### Change to the tests

The two tests of the audio buttons in `test/e2e/forced_colors_test.exs` do not run while
macOS is in the dark appearance. `Expresso.E2E.dark_native_theme/0` returns the reason, and
the result of the run shows the two tests as skipped. The style sheet did not change.
"Native theme of the browser" in `docs/development/browser-tests.md` tells how to run them.

## Firefox

Issue #610 asked for the measurements of the first investigation and of issue #603 in
Firefox. This section gives the state on 2026-12-16. Only this document changed.

### Method of the Firefox measurement

The browser was Firefox 159, which Playwright 1.65.2 starts, on macOS. The window was 1280
by 720 pixels. Each measurement used a new page.

First, a test page found out if the context option `forcedColors` has an effect in Firefox.
It has an effect:

- `matchMedia('(forced-colors: active)').matches` is true.
- The computed color of a text with the color `rgb(255, 204, 0)` becomes `rgb(0, 0, 0)`.
- The background color `rgb(51, 102, 153)` of the page becomes `rgb(255, 255, 255)`.
- A `box-shadow` becomes `none`, and a border color becomes `rgb(0, 0, 0)`.

The option `colorScheme` has no effect on these colors in Firefox. With `dark`, the canvas
is still white and the text is still black. Chromium gives a black canvas and white text.
Thus the two schemes of the Playwright option give one measurement in Firefox, and the
columns for the light and the dark scheme below are the same.

The measurements used five modes: the usual mode, forced colors with the light scheme,
forced colors with the dark scheme, `prefers-contrast: more`, and the two options together.
A script went through each step of 10 decks and read the color of each text and the
background behind it. The decks were `examples/dsl_deck.exs`, `examples/demo.exs`, and
eight decks of `examples/animations/`: a chart, the dim state, the colors of code, a
formula with parts, a Mermaid diagram, a background, the typewriter effect and speaker
notes. A second script measured each part of the list of issue #603 with the same
selectors as `test/e2e/forced_colors_test.exs`. It also made a picture of each part.

### Results of the Firefox measurement

In forced colors, the results are the same with the light and the dark scheme.

| Part | Result in Firefox |
| --- | --- |
| The contrast of each text | No text of the 10 decks is under 4.5:1. Each text of `dsl_deck.exs` and `demo.exs` has 21:1. The lowest value is 5.93:1, in the deck of a formula with parts, and the usual mode gives the same value. The picture of the Mermaid diagram shows each box, each label and each arrow. |
| A chart | The chart has a white plate and `forced-color-adjust: none`. Its 13 texts have 7.0:1 or more. With the theme `:dracula`, the plate has the background color of the theme and the 13 texts have 7.2:1 or more. |
| A diagram, an image and a formula with a part | Each one has a white plate and `forced-color-adjust: none`. |
| The dim state | A dimmed line of code and a dimmed box of a tree have an opacity of 0.6. The line and the box in focus have an opacity of 1. |
| The progress bar | It has the color `CanvasText`, with 21:1 on the canvas. |
| The laser pointer | The dot has the system color `Highlight`, which is `rgb(51, 153, 255)` in Firefox, with 2.9:1 on the canvas. Its ring of 2 pixels has the color `CanvasText`, with 21:1. The ring marks the edge, so the dot shows. |
| The drawing | A line of the pen has 21:1. A line of the highlighter has the color `Highlight` and an opacity of 0.4, with 1.5:1. Chromium gives 2.1:1, and the usual mode gives 1.75:1. A highlighter lets the text under it show, so it needs no higher value. |
| The bar of a code line in focus | The line in focus has a bar of 7.2 pixels in the color `CanvasText`. The other lines have a bar with an opacity of 0, and they dim. |
| The state `highlight` from an `on` entity | Each of the text, the item, the row of a table, the code and the footnote has the bar in the color `CanvasText` at its step. |
| The cursor of the typewriter effect | The last shown character has a border of 3 pixels in `CanvasText`, and a margin of -3 pixels. No other character has a border. |
| An `audio` element with controls | The icons of the play button, the volume button and the menu button show, with the light theme and with the theme `:dracula`. The picture shows them in black on white. |
| A `video` element with controls | Firefox draws the controls on a light, translucent panel at the bottom of the picture, and its icons and its track show. The defect that Chromium has, from issue #609, is not in Firefox. |
| An `embed` | The frame has an outline of 1 pixel in `CanvasText`. |
| A table | Each of the 10 texts has 21:1. The lines between the rows have the color `CanvasText`. |
| The speaker view | Each text has 21:1. |
| `prefers-contrast: more` | The query is true in Firefox. Each text of the 10 decks has 7.0:1 or more, and the progress bar has 7.1:1. |
| `prefers-contrast: more` with forced colors | The forced colors win, and the results are the same as for forced colors alone. |

### Defects

The measurement found no defect of the deck in Firefox. It opened no issue.

### What the measurement does not tell

- The Playwright option imitates the mode. A user of Firefox on Windows gets forced colors
  from a high contrast theme, with the colors of that theme. A theme can have colors such
  as yellow on black. A person with such a system must test this case.
- Firefox on macOS and on Linux has forced colors only if the user sets the option of
  colors of the page to always use the colors of the system. Nobody tested that path.
- The measurement did not change the appearance of macOS. The test of the audio controls
  in Chromium depends on it, as "Native theme and the audio controls" tells. Firefox draws
  its own controls, and the measurement found no such dependence, but it tried only one
  appearance.
- The measurement used no screen reader and no Safari. Issue #604 holds these parts.

## Safari

Issue #604 asks for four examinations. This section gives the result of one part only:
step 3, "Safari with no screen reader". It gives the state on 2026-12-16. Only this document
changed.

### What the examination used

The examination did not use Safari. It used the WebKit browser of Playwright 1.65.2 (WebKit
27.2) on macOS. This browser has the engine of Safari, but it is not Safari. It has no
user interface of Safari, no setting of Safari, no setting of macOS for the user, and no
VoiceOver. Thus a result here tells what the engine does. It does not tell what Safari does.

The window was 1280 by 720 pixels. The same script ran in Chromium 159, and the pictures
of the two browsers were compared. A second script paused the animations of a view
transition at a known time and read the computed styles of its parts.

The decks were `examples/dsl_deck.exs` and `examples/demo.exs`. Neither deck has a morph
or a video. Thus the examination also used these decks of `examples/animations/`: `morph`,
`morph_code`, `morph_key`, `transition_fade`, `transition_slide`, `transition_zoom`,
`transition_none`, `transition_custom`, `transition_override`, `speaker_notes`, `video`,
`video_controls`, `video_captions`, `video_external` and `video_at`.

### Results of the Safari examination

| Part | Result in WebKit |
| --- | --- |
| Each step of the two decks | The presenter goes through the 31 steps of `dsl_deck.exs` and the 5 steps of `demo.exs`, in the same sequence as in Chromium. The page has no error and no warning in the console. After each change has ended, each picture differs from the picture of Chromium by 2 to 4 percent of the pixel values, because of the fonts and the anti-aliasing. One difference is in the next row. |
| A table that shows its rows one by one | At the step before the first row, Chromium and Firefox draw the lines between the rows that are not shown. WebKit does not draw them. The computed styles of the rows are the same in the three browsers. Defect 1 below, issue #770. |
| The transitions `fade`, `slide`, `zoom`, a custom transition and `none` | `document.startViewTransition` exists, and each transition runs 400 ms. The computed opacity, transform and clip path of `::view-transition-old(slide)` and of `::view-transition-new(slide)` at 100 ms are the same as in Chromium, to the fourth digit. A transition set for one slide overrides the transition of the deck, as in Chromium. |
| The pictures of a transition before its end | They differ from Chromium. In WebKit, a picture of a paused `slide` transition shows the new slide in the middle of the page and not outside it. A page of three lines, with no part of Expresso, shows a difference in the same direction. Thus the cause is probably the engine or the screenshot, not the deck. The examination cannot tell what a user sees in Safari. A person must watch it. |
| The morph | The presenter names the same groups as in Chromium: 2 for `morph`, 1 for `morph_key` and 11 for `morph_code`. The end state is the same as in Chromium. The same remark applies to the pictures of the movement. |
| A video | The browser plays the WebM clip with the codecs VP8 and VP9. A video with the data in the document and a video with `external true` both play, and the time advances. A video with `at 2` is hidden and paused before its step, plays at its step, pauses when the user goes back, and plays again. These states are the same as in Chromium. The controls of WebKit show, and the captions of `video_captions` show above them. |
| The speaker view | The key `s` opens the second window, and the two windows keep the same step in both directions, for each of 3 decks. The window shows the notes, the time and the position as in Chromium. The two pictures differ by 3 percent of the pixel values. |
| Print | With `emulateMedia({ media: "print" })`, the three browsers give the same pages: one page of 1280 by 720 pixels for each step, no progress bar, and the poster in place of a video. Each picture differs by 2 to 4 percent. |

### Defects

The examination found one defect of low priority, and no other defect.

1. Before its first row shows, a table in Chromium and in Firefox draws the lines of the
   rows that are not shown. A viewer sees empty rows. WebKit does not draw these lines.
   Issue #770 holds this defect.

### What the examination does not tell

- Playwright WebKit is not Safari. Safari has other defaults for the pop-up window of the
  speaker view, for the autoplay of a video, and for a document that opens with a `file:`
  address. The examination could not test these.
- The pictures of a view transition in WebKit do not show a movement. A person must watch
  the transitions and the morph in Safari.
- `page.pdf` works in Chromium only. The examination of the print used the print media and
  screenshots. It did not use the print dialog or the PDF of Safari. The breaks of the
  pages, and the sizes of the page and the margin, are not tested.
- The examination used no screen reader. The two parts with VoiceOver and with NVDA of issue
  #604 stay open.
- The examination did not use a high contrast theme of Windows. That part of issue #604
  stays open.
