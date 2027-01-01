# Export

This document gives the design for the export of a deck from the command line: a PDF, and
a PNG file of each slide. The code contains this design. Issue #407 asked for it. The
document records ten decisions, and each is settled. Its last section, "Result", tells
what changed during the work.

## Problem

A PDF of a deck came from the print dialog of the browser. The author opened the deck,
pressed `p`, selected the steps with `a`, and printed. A build cannot do these steps, so a
workflow could not publish the slides of a talk. Slidev and Marp export a PDF and pictures
from the command line.

## Plan

1. `Expresso.CommandLine` reads `--pdf`, `--png` and their options, and it calls
   `Expresso.Export.run/3`.
2. The export finds Chrome or Chromium with `Expresso.Check.Browser.find/3`, and it
   renders the deck.
3. For the PDF, the browser prints a copy of the document. The copy has attributes on its
   `html` element and a rule for the size of the page, and the style sheet reads the
   attributes in its rules for paper.
4. For each PNG file, the browser opens the present view at one step, and it takes a
   picture of the window.

## Decisions

Each decision is settled.

1. **Two options, `--pdf` and `--png`.** The maintainer made this decision. One command
   can then write the HTML, the PDF and the pictures. One option `--export=pdf` needs a
   second argument for the path, and it cannot give two exports.
2. **The command line of the browser, and not Playwright.** The issue named the tools of
   `--check=browser`: Node, the npm package `playwright` and the Hex package
   `playwright_ex`. Chrome prints a PDF with `--print-to-pdf`, and it takes a picture with
   `--screenshot`. The export thus needs only the browser of `--check=layout`, and a
   workflow that publishes slides needs no Node. One run of the headless shell takes
   approximately 0.25 s.
3. **The PDF has one page for each slide, with the theme of the deck.** The maintainer made
   this decision. A viewer of a PDF of a talk expects pages that look like the slides.
   `--pdf-pages handout` gives the handout view, as the print dialog does.
4. **The page of a slide has the size of the window, in pixels.** A slide has no fixed
   size: the text is 48 px high, and the window gives the space. A page of
   1920 × 1080 px with no margin gives the layout of a window of that size, which is the
   size of `--check`. `--size` gives a different size, and so a different layout.
5. **Paper keeps its rules, and attributes change them.** The rules of the style sheet for
   paper show the handout view. The export writes `data-print="slides"` on the `html`
   element of its copy, and the rules for that attribute give each page the height of the
   page, the text of the screen and no notes. The alternative is a second document for
   the PDF, with its own rules. The presenter script does not know the attributes, so it
   cannot remove them.
6. **The theme of paper is a rule with a condition.** Paper gets the default theme,
   because a dark theme on paper uses much ink. A document with `data-print="slides"` is
   not for paper, so the rule of the theme of paper does not apply to it. The condition
   is in `:where`, so the rule has the weight that it had before.
7. **`--pdf-steps all` and `--png-steps all`.** Without them, the pages of the slides and
   the PNG files show the last step of each slide, which is the complete slide. The handout
   view shows the steps of the `handout` option. `all` gives each step in each form.
8. **A PNG file is a picture of the present view at one step.** The address of a step,
   such as `#3.2`, opens the present view at that step. The browser asks for reduced
   motion, so the page has no change in progress. The copy of the document hides the
   progress bar, because a picture is not a talk.
9. **The name of a file holds the number of the slide in the address.** A hidden slide has
   no file, so the numbers can have a gap, and `slide-4.png` is always the slide of
   `#4.1`. Each number has the digits of the largest number, so the names sort.
10. **The export writes a file only when the browser made it.** The browser writes into a
    private directory, and the export then writes the file to its path. An error leaves
    no part of a file, and the export gives one line for each file to the standard
    output, so a build log shows the number of pages.

## Result

The code follows the plan, with these changes:

1. **`--pdf-paper`.** The print dialog of a browser knows the paper of the user. The
   command line does not, and Chrome uses letter paper. The handout form therefore takes
   `a4`, which is the default, or `letter`.
2. **No `--pdf-theme`.** The issue named an option that keeps the theme of the deck in the
   handout form. The pages of the slides keep the theme, so the option has no use yet.
3. **A chart or a tree with frames shows one frame on a page of a slide.** Paper shows
   each frame in a grid, because paper cannot move. A page of a slide shows the frame of
   its step, as the screen does.
4. **`Expresso.Check.Browser.command/4` and `window/4`.** The check ran the browser in a
   private function. The export needs the same run with different arguments, and the
   same search for the size of the window, so the two functions are public.
5. **The job `binary` of the workflow installs a browser.** One test of `test/release/`
   exports a deck with the binary. The binary gets a new home directory for each run, so
   the test gives it the path of the browser. The job runs on x86_64 and on aarch64, so
   the key of the cache of the browser holds the architecture of the runner. A later
   change, for pull request #738, removes the binary, the job `binary` and the tests of
   `test/release/`.

A later fix, for issue #602, makes a large image fit its page in the handout form. On
paper, Chrome divides the pages into sheets, and it then does not give the body of a slide
the height of its row. An image then did not become smaller, and it went onto the next
sheet. The print block of the style sheet now gives `.slide-body` the height `100%`. A test
of `test/e2e/export_test.exs` finds the box of each image in the PDF.

A later change, for issue #599, gives an image with `external true` the attribute
`loading="lazy"`. `Expresso.Export.eager/1` removes it from each copy of the document that
the browser opens. The load of the copy then waits for the file of each image, also on a
hidden slide or a later slide. `docs/external-media.md` gives the design.

A later change, for issue #601, adds `--card`. The option writes the picture of the
preview of a link: one PNG file of 1200 × 630 pixels. These are the decisions of the
maintainer:

1. **The card shows slide 1, and `--card-slide` gives a different slide.** The number is
   the number in the address of the deck, as in the name of a PNG file, so a hidden slide
   counts. `--card-slide` without `--card` is an error.
2. **The browser opens the slide in a window of 1200 × 630 pixels.** The export does not
   cut a picture of 1280 × 720 pixels. The window is smaller than 1280 × 720, so the rules
   of `docs/small-windows.md` apply: the slide fills the window, and the text has the size
   for that window, which is 42 pixels.
3. **A render with no card file stops with an error that names `--card`.** A render with
   no browser cannot make the picture, so `Expresso.LinkPreview.missing_card/1` tells the
   user to make it with the export.
4. **The name of the option is `--card`**, as the name of the deck option is `card`.

The export makes the card before it renders the document. The render for the card has
no `card` option, so the `card` option of the deck can name the file of `--card`, and that
file can be missing. The export then renders the deck again, and the document holds the
new picture. The card shows the last step of its slide with no progress bar, as a PNG file
of `--png` does. `--size` does not change the card, so `--size` with only `--card` is an
error.

`docs/reference/export-options.md` gives the options, and `docs/how-to/export-a-deck.md`
gives the steps.

A later change added `Expresso.Export.export_deck/4`, which exports a deck that the
caller already has. `Expresso.write!/2` calls it, so a script for `Mix.install/2` can
write its PDF, its PNG files and its card with no command line.

A later fix, for issue #782, stops the browsers of an export that fails. Before the fix, an
error of one picture stopped the tasks of the other pictures, but their browsers continued
to run. A stopped task cannot stop its browser, and a program does not stop when its port
closes. `Expresso.Check.Browser.command/4` now starts a small `sh` process with each
browser. That process reads a pipe from the port. When the pipe closes, the process stops
the browser and the child processes of the browser. The pipe closes in these cases:

- The browser ended, or its time ended.
- The calling process stopped, such as the task of a picture after an error.
- The VM stopped, such as after Ctrl-C.

The error of a picture now names the slide and the step.

A later change, for issue #789, adds the deck option `scale :fit`. A page of `--pdf` in the
form `slides` then has the font size of a window with the size of the page. The picture of
`--png` has the same font size. Without the option, the page has 48 pixels for 1rem at each size, as before.
Decision 20 of `docs/small-windows.md` gives the reason.

A later fix, for issue #806, reports the error of a picture at once. Before the fix, the
export read the results in the order of the slides. When the browser of slide 1 did not
end and the browser of slide 2 failed, the export waited 120 seconds, and it then reported
slide 1. The export now reads each result when its browser ends:

- The first error stops the export and the other browsers. When several pictures fail, the
  export reports only the picture that failed first, and its slide can be a later slide.
- The export writes the PNG files in the order of the slides, as before.
- The export runs at most one browser for each scheduler of the VM at the same time. Each
  other picture starts only when a browser ends.

The card and the PDF come before the pictures, one after the other. Thus an error of the
card or of the PDF does not wait for a picture.

## Limits

- A deck with a light and a dark variant of its theme gives the light variant.
- The export takes one size. A second size needs a second command.
- A PDF of the slides holds no notes. The handout form holds them.
