# Present a deck

This guide tells you how to give a talk from the HTML document of a deck. You need the
document that `mix expresso` makes and a browser. Each key of each view is in
[The presenter](../reference/presenter.md).

## Show the deck to the audience

1. Open the HTML document in a browser.
2. Press `f` for the full screen.
3. Press `j`, `→` or `Space` for the next step. Press `k` or `←` for the previous step.

A presentation remote sends `Page Down` and `Page Up`, so it works with the deck. A click on
the right two thirds of the window also goes to the next step.

A slide with a `reveal` element opens at step 0 with no child of it. The first press of `j`
shows the first child. See [The reveal_with_slide option](../reference/reveal-with-slide-option.md).

## Use the speaker view on a second screen

The speaker view shows the current step, the next step, the notes of the current step and
a timer. To write the notes, see [Write notes for the speaker](write-notes-for-the-speaker.md).

1. Press `s` in the present view. If the browser blocks the second window, let the
   document open windows.
2. Put the speaker window on your screen.
3. Put the first window on the projector. Then press `f` in it.

The keys operate in either window, and the two windows show the same step. Press `b` in the
speaker view to give a black screen to the audience. Press `w` to give a white screen in a
light room. The next key shows the slide again.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/present-speaker-dark.png">
  <img alt="The speaker view: the current step, the next step, the notes, the position, the timer and the time left" src="https://raw.githubusercontent.com/rellen/expresso/media/present-speaker.png">
</picture>

## Keep to the time

1. Write `duration 20` in the deck for a talk of 20 minutes. To give a different length
   with the same file, add `?duration=15` to the address.
2. Give a planned time to each slide that needs more or less time than the other slides, such
   as `time 90_000` for 90 seconds. See [the time option](../reference/time-option.md).
3. Look at the time left under the timer in the speaker view. Amber tells you that you are
   behind. Red tells you that you are after the end of the time.
4. Press `r` to set the timer to 0:00 before the talk starts.

For a talk with a fixed time for each slide, see [Run a deck by time](run-a-deck-by-time.md).
The deck then goes to each next step by itself, and the key `a` stops and starts its clock.

## Go to a slide

Use one of these methods:

- Type the number of the slide. Then press `Enter`. For example, `1` `2` `Enter` goes to
  slide 12.
- Press `o` for the overview. Select a slide with the arrow keys. Then press `Enter`.
- Press `m` for the menu. Move the cursor to a step. Then press `Enter`.
- On a phone or a tablet, tap the button in the top right corner for the menu. Then tap a
  step.

A slide with `hidden true`, such as a backup slide, has no number, and the keys of the next
step skip it. The overview and the menu go to it. See
[Keep backup slides for the questions](keep-backup-slides.md).

In the speaker view, only the speaker window shows the overview and the menu. The step of the
audience changes only at `Enter` or at a click.

## Point at a part of a slide

1. Press `l` in the present view or in the speaker view. The laser pointer is then on.
2. Move the mouse to the part of the slide. A red dot goes with the mouse, and the
   audience sees it on the same part of the slide. On a touch screen, touch the part.
3. Press `l` again to turn the pointer off. The next step also turns it off.

While the pointer is on, a click does not change the step, and a click on a link does not
go to the link. To make a mark before the talk, see
[Point at a part of a slide](point-at-a-part-of-a-slide.md).

## Draw on a slide

1. Press `x` in the present view or in the speaker view. The drawing is then on.
2. Drag the mouse over the slide, or move your finger on a touch screen. A red line shows
   in the two windows.
3. Press `h` for the highlighter, which draws a wide line that the text shows through.
   Press `h` again for the pen.
4. Press `c` to remove the drawing. The next slide also removes it.
5. Press `x` again to turn the drawing off.

While the drawing is on, a click does not change the step, and a click on a link does not
go to the link. Use the keys to go to the next step, and the drawing stays on the slide.

## Zoom into a part of a slide

1. Hold the Alt key, and click a part of the slide in the present view or in the speaker
   view. On a Mac, the Alt key is the Option key. That part then fills the window, in the
   two windows.
2. Click with the Alt key again, or press `Esc`, to show the full slide. The next step
   also shows the full slide.

On a touch screen, or when the window system uses a click with the Alt key, press `z`
first. Each click or tap then zooms, and it does not change the step. Press `z` again to
turn this off.

## Find a key

1. Press `?` or `/` to open the list of keys.
2. Type a key or a word into the search field, such as `d` or `dark`.
3. Read the rows that agree with the text. The list opens each section that has a row.
4. Press `Tab` to move to a closed section. Press `Enter` or the space bar to open it.
5. Press `Esc` to close the list. A click outside the list also closes it.

When you open the list the next time, it shows each row again.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/present-help-dark.gif">
  <img alt="The list of keys opens, and the word dark shows only the rows of the theme key" src="https://raw.githubusercontent.com/rellen/expresso/media/present-help.gif">
</picture>

## Print a handout or make a PDF

1. Press `p` for the handout view. It shows one page for each step that the `handout`
   options select.
2. To print each step, press `a`. The handout view has no page for step 0.
3. Print the page from the browser, or save it as a PDF.

A browser with no window can make the PDF with no key. `?all` at the end of the address
gives each step:

```sh
chromium --headless --print-to-pdf=deck.pdf "file:///path/to/deck.html?all"
```

The name of the command can be `google-chrome` or `chrome`. Without `?all`, the PDF gets
the pages that the `handout` options select. See
[The handout view](../reference/presenter.md#handout-view).
