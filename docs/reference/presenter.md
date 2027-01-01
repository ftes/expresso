# Presenter

This page describes each view of the presenter, its keys, and the parts of the address.
The HTML document holds the presenter, so a browser needs no other file to present the
deck. For the steps of a talk, see [Present a deck](../how-to/present-a-deck.md).

## Views

| View | Opens with | Shows |
| --- | --- | --- |
| Present view | The address of the document | The current step, for the audience |
| Overview | `o` | Each slide at its last step, in a grid |
| Menu | `m` | Each slide and its steps, in a list |
| Speaker view | `s` | The current step, the next step, the notes and a timer, in a second window |
| Handout view | `p` | One page for each step, for a printer |

`?` or `/` opens the search of the keys in each view. The keys of the current view come
first, in groups. The keys of each other view are in a closed section below them.

## Present view

The present view knows these keys:

<!-- keys present -->

| Key | Action |
| --- | --- |
| `j`, `→`, `↓`, `Page Down`, `Space` | Next step, or the first step of the next slide |
| `k`, `←`, `↑`, `Page Up` | Previous step, or the last step of the previous slide |
| `Home` | First slide |
| `End` | First step of the last slide |
| 0 to 9 | Type a slide number |
| `Enter` | First step of the slide that you typed |
| `a` | Stop or start the clock of the steps, in the two windows. A step with a time of the advance option goes to the next step only while the clock runs. |
| `o` | Overview of the slides. Only this window shows it. |
| `m` | Menu of the slides and their steps. Only this window shows it. |
| `b` | Black screen. The next key shows the slide again. |
| `w` | White screen. The next key shows the slide again. |
| `d` | Code and charts in full color until the next step, in the two windows |
| `t` | Light or dark variant of the theme, in the two windows |
| `g` | Progress bar on or off |
| `f` | Full screen on or off |
| `s` | Speaker view, in a second window |
| `p` | Handout view |
| `?`, `/` | The search of the keys and commands. Esc closes it. |
| Click or tap the right two thirds, or swipe left | Next step |
| Click or tap the left third, or swipe right | Previous step |
| Click or tap a link | The slide and the step of the link |
| `l` | Laser pointer on or off, in the two windows. A red dot goes with the mouse or with your finger until the next step, and a click does not change the step. |
| `x` | Drawing on or off, in the two windows. A drag of the mouse or of your finger draws a line on the slide, and a click does not change the step. |
| `h` | Highlighter or pen for the next line of the drawing |
| `c` | Remove the drawing of the slide, in the two windows |
| `z` | Zoom on or off, in the two windows. A click then makes the part of the slide under the mouse fill the window, and the next click shows the full slide. A click with the Alt key does the same while the zoom is off. |
| `Esc` | Show the full slide again after a zoom, in the two windows |

<!-- /keys -->

To go to a slide, type its number. Then press `Enter`. For example, `1` `2` `Enter` goes to
slide 12. The number shows in the top right corner until `Enter`. A modifier key or a lock
key alone, such as `Shift` or `Caps Lock`, does not remove the number, and it does not close
a black screen. Thus you can type each digit with `Shift`, as on a French keyboard.

A letter key works with Caps Lock on and with `Shift`. It also works on a keyboard layout of
another script, such as Cyrillic or Greek: the key at the place of `B` then gives the same
result as `b`. A Latin layout with another arrangement, such as Dvorak, keeps the letters that it
sends.

A key that you hold sends the same key again and again. Only a key that moves repeats: the
keys of the next step and the previous step, and the keys that move in the overview and in
the menu. Each other key works once for each press. Thus a held `b` shows the black screen
and keeps it, and a held `f` does not switch the full screen on and off. A held key does not
close a black screen or the list of keys.

The controls of a sound or of a video use some of these keys. After you go to the controls
with `Tab`, `Space`, `Enter` and the arrow keys go to the controls. After a click or a tap on
the controls, each key goes to the presenter. See
[Controls](audio-element.md#controls) in the reference of the `audio` element.

A slide with `hidden true` is not a part of the talk. The keys above skip it, and the
numbers count only the slides of the talk. The overview, the menu and a link go to it. See
[the hidden option](hidden-option.md).

A presentation remote sends `Page Down` and `Page Up`, so it works with the deck.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/present-keys-dark.gif">
  <img alt="Three steps forward, one step back, a black screen, and the last slide" src="https://raw.githubusercontent.com/rellen/expresso/media/present-keys.gif">
</picture>

### Mouse and touch screen

A click or a tap on the right two thirds of the window goes to the next step. A click or a
tap on the left third goes to the previous step. On a touch screen, swipe left for the next
step. Swipe right for the previous step. A swipe does not change the step when it starts
on a button, a form field, a video or an audio element. The same rule applies to a link,
but not to a link of the `goto` option. A click on a link of the `goto` option goes to its
slide and step. A click on another link goes to the link. While the laser pointer or the
drawing is on, a click on a link does not go to the link.

On a touch screen, the present view also shows the button of the menu in its top right
corner. See [The button of the menu](#button-of-the-menu).

## Overview

The overview shows each slide at its last step, in a grid that fits the window. A hidden
slide has a dashed outline and the label "Hidden". In the speaker view, only the speaker
window shows the overview. The overview knows these keys:

<!-- keys overview -->

| Key | Action |
| --- | --- |
| `?`, `/` | The search of the keys and commands. Esc closes it. |
| `j`, `→`, `Page Down`, `Space` | Select the next slide |
| `k`, `←`, `Page Up` | Select the previous slide |
| `↓` | Select the slide below |
| `↑` | Select the slide above |
| `Home` | Select the first slide |
| `End` | Select the last slide |
| `Enter` | First step of the selected slide |
| Click or tap a slide | First step of that slide |
| `o`, `Esc` | Close the overview. The step does not change. |

<!-- /keys -->

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/present-overview-dark.gif">
  <img alt="The overview opens, the selection moves two slides, and Enter goes to that slide" src="https://raw.githubusercontent.com/rellen/expresso/media/present-overview.gif">
</picture>

## Menu

The menu lists each slide with a small picture of its last step, and the steps of each
slide under it. A step shows its number and its label. See [Step labels](step-labels.md).
A hidden slide shows a dash in the place of its number, and the label "Hidden" at the end
of its row. A slide with a step 0 has a row for it, with the text "Step 0". See
[Step 0](#step-0).

`m` opens the menu with the cursor at the current step, and the step of the audience
changes only at `Enter` or at a click. In the speaker view, only the speaker window shows
the menu. The menu knows these keys:

<!-- keys menu -->

| Key | Action |
| --- | --- |
| `?`, `/` | The search of the keys and commands. Esc closes it. |
| `j`, `↓` | Move the cursor to the next step |
| `k`, `↑` | Move the cursor to the previous step |
| `Enter` | The step of the cursor |
| Click or tap a step or a slide | That step |
| `m`, `Esc` | Close the menu. The step does not change. |

<!-- /keys -->

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/present-menu-dark.gif">
  <img alt="The menu opens, the cursor moves two steps, and Enter goes to that step" src="https://raw.githubusercontent.com/rellen/expresso/media/present-menu.gif">
</picture>

### Button of the menu

A phone or a tablet has no key `m`, so the present view shows a button with three lines in
its top right corner. A tap on the button does what `m` does: it opens the menu, and a
second tap closes it. Tap a step or a slide in the menu to go to it.

- The button shows only when the main pointer of the screen is coarse, such as a finger.
  The media query is `(pointer: coarse)`. A computer with a mouse does not show it, also on
  a projector.
- The button is not on a black screen, in the overview, in the speaker view or in the handout
  view. It is also not on paper or in a PNG file of the export.
- The button is over the slide and over the menu. Do not put an important part of a slide
  in its top right corner. This rule is for a talk from a phone or a tablet.
- Its size is 43.2 by 43.2 CSS pixels in each window.

## Speaker view

The speaker view shows the current step, the next step, the notes of the current step,
the position and a timer. The notes are the `notes` option of the slide and each `note` of
the step, with their Markdown. See [The note element](note-element.md). The position ends
with the label of the step, when the slide gives one. At step 0 of the second of three
slides, the position reads "Slide 2 of 3, step 0 of 3". The second number is the largest
step number of the slide, and a slide with one step has no step text. A note with no `at`
option shows at step 0, and a note with `at 1` does not.

The keys operate in either window, and the two windows show the same step. `b` in the speaker
view gives a black screen to the audience, and `w` gives a white screen. A white screen
follows each rule of a black screen: it pauses a video and a sound, and the next key or click
closes it. The speaker view knows these keys:

<!-- keys speaker -->

| Key | Action |
| --- | --- |
| `j`, `→`, `↓`, `Page Down`, `Space` | Next step, or the first step of the next slide |
| `k`, `←`, `↑`, `Page Up` | Previous step, or the last step of the previous slide |
| `Home` | First slide |
| `End` | First step of the last slide |
| 0 to 9 | Type a slide number |
| `Enter` | First step of the slide that you typed |
| `a` | Stop or start the clock of the steps, in the two windows. A step with a time of the advance option goes to the next step only while the clock runs. |
| `o` | Overview of the slides. Only this window shows it. |
| `m` | Menu of the slides and their steps. Only this window shows it. |
| `b` | Black screen. The next key shows the slide again. |
| `w` | White screen. The next key shows the slide again. |
| `d` | Code and charts in full color until the next step, in the two windows |
| `t` | Light or dark variant of the theme, in the two windows |
| `f` | Full screen on or off |
| `r` | Set the timer to 0:00, and remove the recorded time of each slide |
| `e` | The time of each slide of this talk, with the lines of the advance option for the deck |
| `?`, `/` | The search of the keys and commands. Esc closes it. |
| Click or tap the right two thirds, or swipe left | Next step |
| Click or tap the left third, or swipe right | Previous step |
| `l` | Laser pointer on or off, in the two windows. A red dot goes with the mouse or with your finger until the next step, and a click does not change the step. |
| `x` | Drawing on or off, in the two windows. A drag of the mouse or of your finger draws a line on the slide, and a click does not change the step. |
| `h` | Highlighter or pen for the next line of the drawing |
| `c` | Remove the drawing of the slide, in the two windows |
| `z` | Zoom on or off, in the two windows. A click then makes the part of the slide under the mouse fill the window, and the next click shows the full slide. A click with the Alt key does the same while the zoom is off. |
| `Esc` | Show the full slide again after a zoom, in the two windows |

<!-- /keys -->

The timer starts at the first change of the step after the speaker view opens. A second `s`
shows the open speaker view again, and its timer continues. This is also true after a reload
of the present view.

### Time of the talk

The `duration` option of the deck gives the length of the talk in minutes. The speaker view
then shows the time left under the timer. The time left turns amber when the presenter is
behind, and red after the end of the time.

Each step gets the same part of the time. The presenter is behind when the timer is after the
start of the current step, plus the slack. The **slack** is one tenth of the length of the
talk, and one minute at most. A talk of 5 minutes has a slack of 30 seconds, and a talk of 10
minutes or more has a slack of one minute.

The `time` option of a slide gives the planned time of each of its steps, such as
`time 35_000`. The other steps then share the rest of the time in equal parts. In a deck with
the option on one slide or more, the presenter is behind when the timer is after the planned
end of the current step, plus the slack. See [the time option](time-option.md).

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/present-pace-dark.gif">
  <img alt="The timer runs, the time left turns amber behind the pace, and red after the end" src="https://raw.githubusercontent.com/rellen/expresso/media/present-pace.gif">
</picture>

## Handout view

The handout view shows one page for each step of each slide, from step 1. It has no page for
step 0. A printer gets this view with
no key. In this view, only these keys operate, so the other keys scroll the pages:

<!-- keys handout -->

| Key | Action |
| --- | --- |
| `j` | Next step. The present view then shows it. |
| `k` | Previous step. The present view then shows it. |
| `p` | Present view |
| `a` | Every step, or the steps of the handout option. A print shows the same. |
| `?`, `/` | The search of the keys and commands. Esc closes it. |

<!-- /keys -->

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/present-handout-dark.png">
  <img alt="The handout view: three pages, one for each step, with the notes under each page" src="https://raw.githubusercontent.com/rellen/expresso/media/present-handout.png">
</picture>

A slide can select the steps that get a page, with the forms of `at`:

```elixir
slide "overlays" do
  handout [3, :last]
  # ...
end
```

`handout :last` gives the last step only, and `handout :all` gives each step. `:last` can
also go in a list, such as `[2, :last]`. Write `handout :last` in the deck to give only the
last step of each slide that has no `handout` option. The handout view on a screen shows the
same pages as the paper. The speaker view still shows each step.

`a` shows each step of each slide from step 1, whatever the `handout` options select. A
print or a PDF from that window gets the same pages. A second `a` shows the selection again.

The command line writes the same PDF with no window:
`mix expresso deck.exs --pdf handout.pdf --pdf-pages handout`. See
[The export options](export-options.md).

The handout view and paper leave out each hidden slide, and `a` does not show it. The deck
option `handout_hidden true` puts each hidden slide in. See
[the hidden option](hidden-option.md#handout-view-and-paper).

## Address

The address of the document holds the slide and the step, and it can hold these
parameters:

| Part | Example | Effect |
| --- | --- | --- |
| `#<slide>.<step>` | `deck.html#4.2` | Step 2 of slide 4. A reload shows the same step. The slide is the place of the slide in the deck, so a hidden slide counts. |
| `#<slide>` | `deck.html#4` | The first step of slide 4. |
| `?scheme=` | `deck.html?scheme=dark` | The `dark` or the `light` variant of a theme. See [Give a deck a light and a dark variant](../how-to/give-a-deck-two-variants.md). |
| `?duration=` | `deck.html?duration=15` | The length of the talk in minutes. It replaces the `duration` option of the deck, and it changes each planned time of [the time option](time-option.md#length-of-the-talk) in the same proportion. A value outside the range from 1/60 to 10000 has no effect. |
| `?all` | `deck.html?all` | The handout view with each step, as after `a`. |
| `?paused` | `deck.html?paused` | The clock of the steps is stopped at the load, as after `a`. See [the advance option](advance-option.md). |
| `?rehearse` | `deck.html?rehearse` | A rehearsal: the clock of the steps does not run. See [The time of each slide](#time-of-each-slide). |
| `?check` | `deck.html?check` | The layout check. It loads no page of an embed. See [the layout check](layout-check.md). |
| `?noembeds` | `deck.html?noembeds` | The document loads no page of an embed, and the fallback of each embed shows. The export of the PDF and PNG files uses it. |

A step that the slide does not have shows the nearest step of that slide. Thus an old link
still opens the correct slide after the slide loses a step.

## Step 0

A slide with a step 0 opens with no child of `reveal` on it, and its address is `#3.0`.
`#3.0` goes to step 0 of a slide that has one, and to step 1 of a slide that has none. A
click on a page of the overview, `Enter` in the overview, a typed slide number and the key
for the last slide go to the first step of the slide. The key for the previous step at
step 1 goes to step 0, and at step 0 it goes to the last step of the slide before. The
progress bar counts step 0 as a step. The handout view, a print and the exports have no page
for step 0. See [the reveal_with_slide option](reveal-with-slide-option.md).

## Clock of the steps

A deck with [the advance option](advance-option.md) gives each step a time, and the
present view goes to the next step when that time ends. For the design, see
[The timed advance](https://github.com/rellen/expresso/blob/main/docs/timed-advance.md).

| Key | Effect |
| --- | --- |
| `a` | Stop or start the clock, in the two windows. |

These rules apply:

- A new step starts its time from zero, after a move of the clock and after a key.
- A clock that starts again continues the time of its step.
- A black screen stops the clock until the slide shows again.
- The speaker view shows the time left of the step, such as `Next step in 0:12`.
- With the deck option `loop true`, the clock and the keys of the next step go from the
  last slide to the first slide.
- In a deck with no `advance` option, the key `a` has no effect that you can see.

## Time of each slide

The speaker view records the time that each step used, while its timer runs. The key `e`
in the speaker view shows a table with the time of each slide. It also shows the lines of
[the advance option](advance-option.md) for those times. The same values are correct for
[the time option](time-option.md). For the design, see
[The rehearsal](https://github.com/rellen/expresso/blob/main/docs/rehearsal.md).

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/rehearsal-dark.png">
  <img alt="The speaker view shows a table with the time of each of four slides, and the lines of the advance option under it" src="https://raw.githubusercontent.com/rellen/expresso/media/rehearsal.png">
</picture>

| Key or address | Effect |
| --- | --- |
| `e` | The table with the time of each slide, in the speaker view. `Esc` or a click outside the table closes it. |
| `r` | Set the timer to 0:00. Start a new record. |
| `?rehearse` | A rehearsal: the clock of the steps does not run, in the two windows. |

These rules apply:

- The record starts with the timer, at the first change of the step. The step that shows
  before that change has no time.
- A step that shows a second time adds to its time.
- The table shows the sum of the steps in each slide, and `No time` for a slide that did
  not show while the timer ran. A hidden slide has the word `hidden` after its name.
- The lines give each slide its `advance` option, under a comment with the name of the
  slide. One click on the lines selects each of them.
- A time in the lines is the nearest full second, and one second at least. A slide with
  no time gets `advance false`. A slide whose steps have different times gets a list.
- While the table shows, a key goes to the browser, so the step does not change.
- While the table shows, a press, a drag or a click on it does not draw, zoom or move
  the dot of the laser pointer.
- A reload of the speaker view starts a new record.

## Laser pointer

The key `l` in the present view or in the speaker view turns the laser pointer on. A red
dot then goes with the mouse, or with your finger on a touch screen, in the two windows.
For the design, see [The laser pointer](https://github.com/rellen/expresso/blob/main/docs/laser-pointer.md).

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/present-laser-dark.gif">
  <img alt="The key l turns the pointer on, the dot moves along a sentence, and the next step turns it off" src="https://raw.githubusercontent.com/rellen/expresso/media/present-laser.gif">
</picture>

These rules apply:

- The dot in one window is on the same part of the slide in the other window. In the
  speaker view, point at the page of the current step.
- While the pointer is on, a click, a tap or a swipe moves the dot, and it does not change
  the step. A click on a link does not go to the link, and a link of the `goto` option
  does not change the step. The keys still change the step.
- A change of the step turns the pointer off. A second `l` also turns it off.
- The dot goes away when the mouse leaves the slide.
- The dot follows a drag that starts on an image or on a link. The browser does not drag
  the image or the link while the pointer is on.
- The slide does not show the cursor of the system while the pointer is on.
- The overview, the menu, a black screen, the handout view and paper show no dot. A screen
  reader reads no change.

## Drawing

The key `x` in the present view or in the speaker view turns the drawing on. A drag of
the mouse, or of your finger on a touch screen, then draws a line on the slide, in the two
windows. For the design, see [The drawing](https://github.com/rellen/expresso/blob/main/docs/drawing.md).

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/present-drawing-dark.gif">
  <img alt="The key x turns the drawing on, the pen draws a line under a sentence, the highlighter marks two words, and the key c removes the drawing" src="https://raw.githubusercontent.com/rellen/expresso/media/present-drawing.gif">
</picture>

| Key | Effect |
| --- | --- |
| `x` | The drawing on or off. |
| `h` | The highlighter or the pen for the next line. The pen is the tool at the start. |
| `c` | Remove the drawing of the slide. |

These rules apply:

- A line in one window is on the same part of the slide in the other window. In the
  speaker view, draw on the page of the current step.
- While the drawing is on, a click, a tap or a swipe draws, and it does not change the
  step. A click on a link does not go to the link, and a link of the `goto` option does
  not change the step. The keys still change the step.
- A line can start on an image or on a link. The browser does not drag the image or the
  link while the drawing is on.
- One finger draws one line. A second finger or a palm on the screen does not change
  that line, and it draws no line until the first finger lifts.
- The drawing stays through the steps of its slide. A change of the slide removes it, and
  it does not come back with the slide.
- The key `x` turns the laser pointer off, and the key `l` turns the drawing off.
- The overview, the menu, a black screen, the handout view and paper show no drawing. A
  screen reader reads no change.

## Zoom

A click with the Alt key on a slide of the present view or of the speaker view zooms. The
part of the slide under the mouse then fills the window, in the two windows. For the design,
see [The zoom](https://github.com/rellen/expresso/blob/main/docs/zoom.md).

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/present-zoom-dark.gif">
  <img alt="A click with the Alt key on a table makes the table fill the window, and the key Esc shows the full slide again" src="https://raw.githubusercontent.com/rellen/expresso/media/present-zoom.gif">
</picture>

| Key or click | Effect |
| --- | --- |
| Click with the Alt key | Zoom to the part of the slide under the mouse. The next such click shows the full slide. |
| `z` | The zoom of a click with no key, on or off. |
| `Esc` | The full slide. |

The part of the slide comes from the element under the mouse:

- The text, the pictures and the tables of the element fill the window in one direction,
  with a small margin. The scale is not more than 4.
- A click outside each element zooms by the factor 2 around the point. So does a click on
  an element that already takes most of the slide, such as a long sentence.

These rules apply:

- The same part of the slide fills each window. In the speaker view, click on the page
  of the current step.
- While the key `z` has the zoom on, a click or a tap zooms, and it does not change the
  step. Use the key `z` on a touch screen, or when the window system uses a click with
  the Alt key.
- A change of the step shows the full slide, and it turns the key `z` off.
- The key `z` turns the laser pointer and the drawing off, and the keys `l` and `x` turn
  the key `z` off. A click with the Alt key zooms also while the laser pointer or the
  drawing is on. The dot and the lines then stay on their part of the slide.
- In the speaker view with a zoom, only the visible part of the page takes a click, the
  dot and a line. A point on the notes or on the page of the next step does nothing.
- The present view changes with the speed and the easing of the theme. The speaker view
  changes at once, and so does the present view of a reader who asks for reduced motion.
- In full screen, the browser uses `Esc` to leave full screen. Click with the Alt key
  again, or press `z`.
- The overview and the handout view show no zoom. A screen reader reads no change.

## Progress bar

A thin bar at the bottom of the present view shows the part of the talk that is done. Each
step in each slide of the talk counts one time, step 0 also, and a hidden slide does not count. Write
`progress false` in the deck to hide the bar at the start. The key `g` can still show it.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/present-progress-dark.gif">
  <img alt="The bar at the bottom grows with each step" src="https://raw.githubusercontent.com/rellen/expresso/media/present-progress.gif">
</picture>

## Slide numbers

Write `slide_numbers true` in the deck to show the slide numbers. The right corner at the
bottom then shows the number of the slide and the number of slides, such as `3 / 12`.
Slide 1 shows no number, because it is usually the title slide. The handout view and the
print show the numbers too. The numbers count only the slides of the talk, so a hidden
slide shows no number. The footnotes of a slide keep
[a space for the number](footnote-element.md#space-for-the-slide-number).
[The layout check](layout-check.md#content-under-the-slide-number) finds a different element
that goes under the number.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/present-slide-numbers-dark.png">
  <img alt="Slide 3 of 6, with the number in the right corner at the bottom" src="https://raw.githubusercontent.com/rellen/expresso/media/present-slide-numbers.png">
</picture>

## Transitions and morph

A move to a different slide in the present view fades the old slide out and the new slide
in. The `transition` option of the deck or of a slide sets a different kind, and a move
back plays the same kind in reverse. A move to a different step inside a slide uses the
animations of the overlays. See [the transition option](transition-option.md).

An element that two neighbor slides share moves from its place on one slide to its place
on the next slide. See [the morph option](morph-option.md).

The transitions need the View Transitions API of the browser. A browser
without it, and a user who asks for reduced motion, get an instant change. The speaker view
has no transitions.

## Accessibility

A screen reader reads the name of each slide when the presenter moves to it, such as
"Slide 2 of 3: A restart". It also reads the step at each move inside a slide. The views
are in a `main` landmark, and each slide is a group with the role description "slide". The
menu is a list of options that a screen reader reads. See
[The accessibility of a deck](accessibility.md).

## Custom properties of a theme

A theme can set these custom properties. In forced colors, the progress bar, the laser
pointer and the drawing take a color of the system, and not the color of a property. See
[Forced colors](accessibility.md#forced-colors).

| Property | Effect |
| --- | --- |
| `--transition-dur` | The length of a transition. |
| `--slide-padding` | The space between the edge of a slide and its content. The default is `0 1rem`. |
| `--pace-behind-color`, `--pace-over-color` | The colors of the time left. |
| `--progress-color`, `--progress-height` | The color and the height of the progress bar. |
| `--slide-number-color`, `--slide-number-size` | The color and the size of the slide number. |
| `--slide-number-right`, `--slide-number-bottom` | The position of the slide number. |
| `--goto-color` | The color of a link that the `goto` option makes. |
| `--digits-color`, `--digits-background` | The colors of the slide number that the presenter types. |
| `--hidden-slide-opacity` | The opacity that the content of a hidden slide has in the overview and in the menu. The default is 0.45. |
| `--clock-stopped-color` | The color in which the speaker view shows the time left of a step while the key `a` has the clock stopped. The default is the role `warning`. |
| `--laser-color`, `--laser-size` | The color and the size of the dot that the laser pointer shows. The defaults are the role `danger` and `0.4rem`. |
| `--draw-pen-color`, `--draw-pen-width` | The color and the width of a line that the pen draws. The defaults are the role `danger` and `0.12rem`. |
| `--draw-highlighter-color`, `--draw-highlighter-width`, `--draw-highlighter-opacity` | The color, the width and the opacity of a line that the highlighter draws. The defaults are the role `warning`, `0.7rem` and 0.4. |
