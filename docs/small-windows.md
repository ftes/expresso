# A slide in a small window

This document gives the design for a slide in a window that is smaller than 1280 by 720
pixels, such as the screen of a phone, and for the viewport tag of the document. Issue
#590 asked for it, and issue #600 continued it for a phone. The section "A large window"
gives the design of the deck option `scale :fit`, which issue #789 asked for. The code
contains this design. The document records 22 decisions, and each is settled. The
sections "Result", "Result for a phone" and "Result for a large window" tell what changed
during the work.

## Problem

The text of a slide had a fixed size: the `html` element had `font-size: 48px` in each
window. A slide thus needed a window of a sufficient width.

- The document had no `meta name="viewport"`. A phone then gave the document a width of
  980 pixels and showed it at a scale of 0.4. Lighthouse 13.6 gave the insight `viewport`
  the score 0.5.
- With the usual tag, `width=device-width, initial-scale=1`, a phone gave the document its
  own width of 390 pixels, and the browser cut each heading at the right edge.
  `docs/document-tags.md` records that test.
- A small window on a computer cut a slide in the same way. `--check=layout` at 390 by 844
  and at 844 by 390 pixels gave 20 problems for `examples/dsl_deck.exs`.

## Plan

1. The font size of the `html` element becomes smaller with a small window. Each size of a
   slide is in `rem`, so the slide becomes smaller as a whole.
2. The parts of the presenter that are not a slide keep their size.
3. A length that a deck gives in pixels becomes smaller with the slide.
4. The document gets the viewport tag.

## Decisions

Each decision is settled.

1. **The text of a slide becomes smaller, and the slide is not a picture at a scale.** The
   alternative was a slide of a fixed size with the `zoom` property. That alternative
   needs a script for the scale, because CSS cannot divide the width of the window by a
   length in each browser. It also changes the coordinates of the laser pointer, of the
   drawing, of the zoom and of the morph in each window. A smaller font size changes only
   a small window, and it needs no script.
2. **The limit is a window of 1280 by 720 pixels.** The rule is
   `font-size: min(48px, 100vw * 48 / 1280, 100vh * 48 / 720)`. A window of that size or
   larger gives 48 pixels, as before, so a deck on a projector does not change. A slide
   has 26.67rem by 15rem or more in each window. 1280 by 720 is the size of the browser
   tests, and it is a usual size of a small projector. This limit is the default, and
   decision 15 gives a deck the option to remove it.
3. **The width and the height are limits.** A phone in the landscape direction has a
   sufficient width and a small height. Without the limit of the height, a slide had 8rem
   of height there.
4. **A slide fills the window, as before.** A phone in the portrait direction shows a tall
   slide, and not a slide of 16:9 with an empty area. A slide is a column with a flexible
   height in each window, and a window of 4:3 on a projector uses the same rule.
5. **The line breaks are those of a window of 1280 pixels.** In a window with less width,
   each line has the same words as in a window of 1280 pixels, because the text and the
   width become smaller together.
6. **The parts of the presenter keep their size.** The menu, the list of keys, the speaker
   view, the table of the times, the typed slide number and the report of the layout
   check are not a slide. Their rules use the custom property `--ui`, which is 48 pixels
   in each window, in place of `rem`. Without this, a window of 960 by 600 pixels gave the
   menu a text of 10.8 pixels, and not 14.4.
7. **A length of the deck in pixels follows the scale.** A deck gives lengths such as
   `width "300px"` and `set: [x: "-200px"]`. The renderer writes one number of pixels as
   that number of the custom property `--px`, which is `calc(1rem / 48)`. The length is
   then the same as before in a window of 1280 by 720 pixels or larger, and it becomes
   smaller with the text in a small window.
8. **A part and a copy keep their pixels.** A pixel of a part of a diagram is a unit of
   its SVG file, and the browser already draws the file at the scale of the slide.
   `move_to` writes such a distance. Decision 13 changed this decision for a part of a
   formula.
9. **The viewport tag is `width=device-width, initial-scale=1`.** It has no
   `maximum-scale` and no `user-scalable`, so the user can still zoom the page, as
   criterion 1.4.4 of WCAG asks.
10. **Paper does not change.** The rules of paper give the `html` element 32 pixels, or 48
    pixels for the export of one page for each slide. They come after the rule of the
    screen.

## Answers to the questions of the issue

1. **Does a slide keep its line breaks in each window?** Yes, for a window with less width
   than 1280 pixels. See decision 5.
2. **Does a phone in the portrait direction show a slide of 16:9?** No. See decision 4.
3. **Does the presenter script need a change for a tap and for a swipe?** No. A browser
   test taps a phone of 390 by 844 pixels, and the deck goes to the next step.

## Result

The code follows the plan, with these changes:

1. **The drawing layer has its box in the style sheet.** The element `drawing` had no
   size until the presenter script put it on the box of the slide. With the viewport tag,
   Lighthouse counted that change as a layout shift of 1, and the performance score went
   from 100 to 75. The layer now has the box of the window from the first paint.
2. **`Expresso.Element.slide_pixels/1` and `slide_length/1` write a length.** Each element
   with a `width` option calls `slide_length/1`: an image, a diagram, a chart, a tree, a
   QR code, an embed and a video. `Expresso.Overlay.Render` calls `slide_pixels/1` for
   each value of `set`, and a column calls it for its width. A later change, for issue
   #804, adds `slide_viewport/1` at the same places, for a length in percent, in `vw`, in
   `vh` or in `svh`.
3. **Only one number of pixels changes.** A value such as `calc(50% + 10px)` goes into the
   document as it is, and so does a rule of the `css` option.

These are the measurements after the change:

| Measurement | Before | After |
| --- | --- | --- |
| `--check=layout` of `examples/dsl_deck.exs` at 390 by 844, 844 by 390 and 1280 by 720 | 20 problems | 1 problem: the text of a diagram is small. |
| The font size of the `html` element at 390 by 844 | 48 px | 14.6 px |
| The font size of the `html` element at 844 by 390 | 48 px | 26 px |
| The font size of the `html` element at 1280 by 720 and at 1920 by 1080 | 48 px | 48 px |
| The text of a step row of the menu at 390 by 844 | 14.4 px | 14.4 px |
| Lighthouse 13.6, `examples/animations/chart.exs`: the insight `viewport` | 0.5 | 1 |
| The same deck: Cumulative Layout Shift, and performance | 0, and 100 | 0, and 100 |
| Lighthouse 13.6, `examples/dsl_deck.exs`: performance | 84 | 84 |

Each of the 434 browser tests from before the change passed with no change to a test.
They use a window of 1280 by 720 pixels or larger, where a slide does not change.

## A phone

Issue #600 gave three limits of the first work, and two questions. The maintainer answered
the questions. These decisions are settled.

11. **A phone in the portrait direction keeps the tall slide.** The slide does not turn,
    and the document does not ask for the landscape direction. Decision 4 stays: the slide
    fills the window, so a tall window shows a tall slide. This is the intended layout.
12. **The present view has a button for the menu on a touch screen.** A phone has no key
    `m`, and before this change a finger could not open the menu. The button is in the
    top right corner, and a tap on it is the key `m`. It shows only with the media query
    `(pointer: coarse)`. `(any-pointer: coarse)` is also true for a laptop with a touch
    screen and a mouse, and the audience then sees the button on the projector. The
    button is a part of the presenter, so its size is in `--ui`: 43.2 CSS pixels. Criterion
    2.5.8 of WCAG 2.2 asks for 24.
13. **A length in pixels of a part of a formula follows the scale.** A part of a formula
    is in the MathML of the slide, and its pixels are CSS pixels, as for each other
    element. A part of a diagram keeps the units of its SVG file, as decision 8 tells.
    `Expresso.Overlay.Render` walks each element with its parent, and a part of a `math`
    element gets the `scale` flag of its rule.
14. **The height of the window is `100svh`.** The answer is in the next section.

### Unit of the height of the window

A browser of a phone shows bars, such as the address bar, and it hides them when the user
scrolls. CSS has three units for the height of the window:

| Unit | Height | Effect on a slide |
| --- | --- | --- |
| `vh` | The large viewport: the height with no bars. Safari on iOS uses it. | A bar covers the bottom of the slide, the footer and the progress bar while the bars show. |
| `dvh` | The dynamic viewport: the height at this time. | The slide fits, but the font size of the `html` element changes each time that the bars go or come back. The whole slide then changes its layout, and the drawing and the laser pointer must measure the slide again. |
| `svh` | The small viewport: the height while the bars show. | The whole slide is in view in each state of the bars. When the bars go, a strip of the background shows under the slide. |

The decision is `svh`, because it keeps the whole slide in view in each state of the bars,
and the slide does not change its layout during the talk. A deck does not scroll, so the
bars usually stay, and the strip seldom shows. In full screen, the browser has no bars, and
the three units are the same.

Each rule of a screen with `100vh` uses `svh`, with the rule in `vh` first for a browser that
does not know `svh`. The rules of paper keep `vh`, because paper has no bars. A browser of
the floor of this project knows `svh`: Chrome 108, Safari 15.4 and Firefox 101 added it.

## Result for a phone

The code follows decisions 11 to 14, with these changes:

1. **Each screen rule with the height of the window uses `svh`.** These are the font size
   of the `html` element, `.screen`, the minimum height of the `body` and of a page of the
   handout view, the speaker view, the overview, the copy of a slide in the menu, the
   drawing layer and the width of an embed that reads the height of the window.
2. **The button of the menu is `button#menu-button`.** It has the name "Menu of the slides
   and their steps", `aria-controls="menu"` and `aria-expanded`. It is over the menu, so
   a second tap closes the menu. It does not show on a black screen, in the overview, in
   the speaker view, in the handout view or on paper. The export of `--png` hides it. In
   forced colors it has the colors `ButtonText` and `ButtonFace`, and a border.
3. **A click on the button does not reach the click handler of the document.** Thus it does
   not zoom, change the step or start a line of the drawing. `Enter` and the space bar on
   the button press the button, and they do not go to the program.

The browser tests measure these results in the emulation of Chromium:

| Measurement | Result |
| --- | --- |
| A part of a formula with `set: [x: "40px"]` at 1280 by 720 and at 640 by 360 | It moves by 40 and by 20 pixels. |
| A part of a diagram with the same value | It moves by 40 units of its SVG file in each window. |
| The box of the slide at 390 by 844 | 390 by 844 pixels, at the top left corner. |
| The bottom of the slide and of the progress bar at 390 by 844 | 844 pixels or less. |
| The button of the menu at 390 by 844 with touch | 43.2 by 43.2 pixels, in the top right corner. |
| The button of the menu with a mouse | It does not show. |

Nobody examined the document on a phone during this work. The test of
`examples/dsl_deck.exs` and `examples/demo.exs` on a phone with Safari and on a phone with
Chrome, in each direction, is left for the maintainer. The emulation of Chromium has no bars
of a browser, so the tests cannot measure the effect of `svh`.

## A large window

Issue #789 gave the problem of decision 2. A window larger than 1280 by 720 pixels gives a
slide more room and not larger text. At 3840 by 2160 pixels, the text thus has one third of
its relative size. A deck that fits 1280 by 720 pixels then looks empty on a large screen. A
deck that fills a large screen does not fit 1280 by 720. These decisions are settled.

15. **The deck option `scale :fit` removes the limit, and the default keeps it.** The default
    is `scale :limit`, for the reason of decision 2: a deck on a projector does not change.
    With `scale :fit`, a slide has 26.67rem of width or 15rem of height in each window. It
    thus has the same line breaks and the same places in each window with the same
    proportion. A deck with no option gives the same document as before, except for the
    style sheet.
16. **The option is the attribute `data-scale="fit"` on the `html` element, and one rule gives
    the size in the present view.** The rule is
    `font-size: min(100 * var(--vw) * 48 / 1280, 100 * var(--svh) * 48 / 720)`. `--svh` is
    `1svh`, or `1vh` in a browser that does not know `svh`. One rule thus gives the size in
    these two cases. The alternative was a custom property for the limit in the rule of the
    `html` element. A browser accepts each declaration with `var()` when it reads the style
    sheet. A browser that does not know `svh` would then replace the rule with `vh` by the
    rule with `svh`. It would show the text at 16 pixels, which is the initial font size.
    The speaker view has a second rule, which calculates the size from `--mirror-width` and
    `--mirror-height`, the size of the present window. Before issue #804, `--vw` and `--svh`
    were parts of the present window on the `html` element of the speaker view, and one rule
    was sufficient.
17. **A line of a slide follows the scale in a large window only.** A line of 1 pixel at 3840
    by 2160 pixels is hard to see from a distance. In relation to the text, the outline of
    the state `alert` was one third as wide. The style sheet writes the width of each line
    as a number of `--line-px`. The property is `1px` in a deck with no option, and
    `max(1px, var(--px))` with `scale :fit`. A line thus never becomes thinner than before.
    A line of a tree and of a diagram is in the units of its SVG file, so it needs no rule.
18. **A length inside an SVG grows one time.** A unit of the SVG of a chart or of a tree
    already becomes larger with the window. A length in `rem` or in `--px` inside such an
    SVG would thus grow two times. With `scale :fit`, `--svg-rem` gives 48 units for 1rem
    there, and `--px` is one unit. These are the values at 1280 by 720 pixels.
19. **The speaker view shows each small slide at the size of the present window.** The text
    of the speaker view has the size for the present window. That size can now be much
    larger than the speaker view needs. At a present view of 2560 by 1440 pixels, a slide
    did not fit its page in the overview or its copy in the menu. The two now have the size
    of the present window, and `--mirror-fit` scales them to the window of the speaker view.
    Their rules also set `--vw`, `--vh` and `--svh` from the size of the present window, so a
    width in percent is the same part of each copy.
    The dot of the laser pointer gets the scale of the current page. These rules are for
    `scale :fit` only.
20. **A page of `--pdf` follows its size, and the handout does not.** With `scale :fit`, a
    page with `data-print="slides"` has the rule of the screen in `vw` and `vh`. On paper,
    these units are parts of the page. It thus has the layout of the picture of `--png` with the
    same size. The handout keeps 32 pixels for 1rem, because its size does not depend on a
    window.
21. **The natural size of an image and of a diagram does not follow the scale.** A scale of a
    natural size needs the size of the window as a number. Decision 1 tells why CSS cannot
    make that number in each browser. The renderer does not read the size of an image file.
    The same is true in a small window. An image or a diagram with a `width` option follows
    the scale, so the documents tell the author to give one.
22. **Each letter of a slide has its exact width.** With full hinting, Chromium on Linux
    gives each letter a width of whole pixels. Headless Chromium has full hinting, so this
    applies to `--png`, `--pdf` and `--check=layout` on Linux. The width of a line then does
    not follow the font size exactly. A line that filled 99.5% of the slide at 48 pixels for
    1rem had one word less at 76.8 pixels. With `scale :fit`, the text of a slide has
    `text-rendering: geometricPrecision`, and Chromium then uses the exact width of each
    letter with no hinting. On macOS, the widths do not change, but the letters are a little
    thinner. Chromium then also turns off the font smoothing of macOS, which makes letters
    bolder. The notes and the other parts of the presenter have small text, so they keep the
    value `auto`. The handout on paper also keeps it.

## Result for a large window

The code follows decisions 15 to 22. The browser tests and the pictures give these results
for a deck with `scale :fit`:

| Measurement | Result |
| --- | --- |
| The font size of the `html` element at 1280 by 720, 1920 by 1080 and 2560 by 1440 | 48, 72 and 96 px |
| The font size of the `html` element at 2048 by 1536, a window of 4:3 | 76.8 px |
| The line breaks of a slide at the three sizes of 16:9, and at two sizes of 4:3 | The same |
| The width of a line of 57 characters on Linux with full hinting, in relation to the exact width, at 48, 72, 76.8 and 96 px | 0.3% less, 0.1% less, 0.6% more, and 0.1% more. This is a calculation with FreeType. |
| The width of the same line in Chromium on macOS, at the same sizes | The same part of the slide at each size |
| The places of the elements at the same sizes, as parts of the slide | The same, with a difference of 0.5% or less, because a line of text has a height of whole pixels |
| The line of a table and the outline of `alert` at 640 by 360, 1280 by 720 and 2560 by 1440 | 1, 1 and 2 px, and 4, 4 and 8 px |
| The text of a step row of the menu at 2560 by 1440 | 14.4 px |
| The outline of a series with the state `alert`, in units of its SVG, at 1280 by 720 and 2560 by 1440 | 4 and 4 |
| A page of `--pdf` at 1280 by 720, 2560 by 1440 and 640 by 360 | The layout of the present view |

The menu needed one more rule. The text of an element with no font size of its own took the
size of the text of the menu. The copy of a slide thus had very small text. With
`scale :fit`, a copy has `font-size: 1rem`.

## Limits

- An image or a diagram with no `width` option keeps its natural size in each window. See
  decision 21.
- A length in pixels in the `css` option of a deck does not follow the scale. Use `rem`
  for a size that must become smaller with the slide.
- A value with more than one number, such as `calc(50% + 10px)`, keeps its pixels.
- A `vh` length that is not `100vh`, such as the default height of a chart, `72vh`, keeps
  `vh`. A chart and a tree also have `max-height: 100%`, so they stay in the slide.
- The text of a diagram from an SVG file can be small on a phone, because the file gives
  its size. `--check=layout` reports it.
- The handout view becomes smaller with the slide in a small window.
- The button of the menu can cover a part of a slide in the top right corner.
- Nobody examined the document on a phone. The tests use the emulation of Chromium.
