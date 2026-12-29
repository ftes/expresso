# `--check` option

The option `--check` of `mix expresso` does a check of a deck, and writes a report to the
standard output. The exit status is 1 for a problem, so a continuous integration job can run
it.

```sh
mix expresso <input> [output] --check
mix expresso <input> [output] --check=layout
mix expresso <input> [output] --check=a11y
mix expresso <input> [output] --check=browser
mix expresso <input> [output] --check=layout --size 1920x1080 --size 1024x768
```

For the steps and the installation of the tools, see
[Check a deck before the talk](../how-to/check-a-deck.md).

## Arguments

| Argument | Effect |
| --- | --- |
| `<input>` | The deck file, or `-` for the standard input. The check needs it. |
| `[output]` | The file for the HTML. Without it, the check writes no HTML. `-` is an error, because the report goes to the standard output. |
| `--size <width>x<height>` | A size of the page for a browser level, such as `1024x768`. Each side is from 200 to 8000 pixels. Give the option more than one time for more sizes. The default is `1920x1080`. `--size` with `--check` alone is an error, and so is `--size` with no `--check` and no export. See [The export options](export-options.md). |

`--check` with `--watch` is an error, and so is a level that is not `layout`, `a11y` or `browser`.

## Levels

| Level | The checks |
| --- | --- |
| `--check` | The render, the theme, the size of the document, and the text for a screen reader |
| `--check=layout` | The checks of `--check`, and [the layout check](layout-check.md) at each step |
| `--check=a11y` | The checks of `--check=layout`, the rules of axe-core at each step and in each view, and the contrast of each text on [the background of its slide](background-option.md#contrast-of-the-text) |
| `--check=browser` | The checks of `--check=a11y` in Playwright, and the keys of the presenter |

### Checks with no tool

| Check | Kind | Finds |
| --- | --- | --- |
| The render | Error | A deck file that does not compile, or does not return a deck |
| The theme | Problem | Each role of a theme with 16 colors under its minimum of contrast. The text is the warning of the compiler. See [The theme option](theme-option.md). |
| The dimming | Note | Each variant of the theme that does not dim at the `dim_contrast` option. The text is the warning of the compiler. See [The dim_contrast option](dim-contrast-option.md#a-theme-that-does-not-dim). |
| The size | Note | The size of the document, and the type and the size of its three largest files. A file is a data URI in an attribute, such as `src`. A data URI in a `url()` of the style sheet, such as a font of the theme, is a file too. |
| An image | Note | An image with no `alt` option, or with an empty one. A screen reader skips it. |
| A title | Note | A video, a sound or an embed with an empty `title` option. A screen reader finds no name for it. |
| A diagram | Note | A diagram with no `alt` option and no list for a screen reader, such as an SVG file. A screen reader reads the text of its SVG. A graph [gets a list](diagram-element.md#a-graph-and-a-screen-reader), so it gives no note. |
| A decorative diagram | Note | A diagram with [an empty `alt` option](diagram-element.md#a-decorative-diagram). A screen reader skips it. |
| A hidden heading | Note | A slide with no visible heading. A screen reader reads [the hidden heading](accessibility.md). |
| No `h1` | Note | A slide with `sr_heading false` and no heading. A screen reader finds no name for it. |

### Checks in a browser

`--check=layout` and `--check=a11y` open a copy of the document in a headless Chrome or
Chromium, with `?check` or `?check=a11y` in the address. The page of the copy has the size
1920 × 1080.

The layout check finds these items at each step:

- each element that goes past an edge of the window,
- each line of code that breaks,
- each element that goes under the slide number,
- each chart, diagram or tree with text smaller than 1/60 of the window height.

Its problems have the same text as the report of `?check`, such as
`Slide 6, step 3: the math “s = o + x” goes 120 px past the right edge`.

The accessibility check runs axe-core on the slide of each step. Then it runs axe-core on
the whole document in these views:

- the present view,
- the menu,
- the list of keys,
- the overview,
- the handout view.

A problem of axe-core gives the step or the view, the id of the rule and the description of
the rule. It also gives the name of each element that fails. For an element of a slide, the
name is its kind and the first 40 characters of its text, such as
`the text area “Grey on grey”`. The layout check gives [the same name](layout-check.md#report).
For a different element, such as an entry of the menu, the name is the CSS selector of
axe-core. The time of each animation is zero, so axe-core reads the final color of each
element.

The check gives each rule on each element one time, at the first step or view that has it.
Two elements of one slide with the same kind and the same text count as one element. The same
text on two slides gives two problems, one for each slide.

The menu, the overview and the handout view hold a copy of each slide. A copy counts as the
element of its slide. Therefore a view gives only the elements that no step gave. A problem of
a view does not give the number of a slide, and it gives each name one time.

A part of a [template](template-option.md) is not an element of a slide. An example is the name
of the deck, which the default template writes at the top of each slide. axe-core gives a CSS
selector for it, and the selector is different on each slide and in each copy. Thus each slide
and each view with a copy gives a problem. The rule `background-contrast` gives the text and no
selector, so the same text on each slide gives one problem for the deck.

### Sizes of the page

A browser level runs the checks of the page at each size of `--size`, in sequence, and at
1920 × 1080 without the option. The `Checks:` line gives each size, such as
`the layout at 1920 × 1080 and 1024 × 768`.

A page of 1280 × 720 or larger gives the text of a slide the same size, so a larger page
gives a slide more room. A smaller page shows the slide at a smaller scale. Therefore two small
sizes with the same proportions, such as 960 × 540 and 640 × 360, give the same layout. Give a
size with other proportions to find the problems of a screen with those proportions. Examples
are 1024 × 768 for a projector of 4:3, and 390 × 844 for a phone. In a deck with
[`scale :fit`](scale-option.md), each two sizes with the same proportions give the same
layout. See [The size of a slide](slide-size.md).

A problem of each size gives one line. A problem of some sizes names them before the first
colon, such as `Slide 1 “wide”, step 1 (1024 × 768): the image “A wide image” goes 524 px past
the right edge`. A problem of the layout gives its distance in pixels, so the same element at two sizes
gives two lines. `--check=browser` presses the keys one time, at the first size.

### Two variants of a theme

For a deck with a light and a dark variant, each browser level runs the checks of the page
two times. It runs them one time with `?scheme=light` and one time with `?scheme=dark`. The
`Checks:` line of the report then ends with `in the light and the dark variants`.

A problem of the two variants gives one line. A problem of one variant gives the name of
the variant before the first colon, such as
`Slide 1 “start”, step 1 (dark): color-contrast, …`. With more than one size, the name holds
the size and the variant, such as `(1024 × 768, dark)`. `--check=browser` presses the keys
one time, in the variant of the document, because the keys do not change with the colors.

The check with no tool already examines the colors of each variant, as
[the theme option](theme-option.md) does.

### Keys of the presenter

`--check=browser` opens the document in the Chromium of Playwright, in a page of
1920 × 1080 with reduced motion. First it runs the layout check and axe-core with
`?check=a11y`, as `--check=a11y` does. Then it opens the document again, and it uses the
keys that the list of keys shows:

| Action | A problem when |
| --- | --- |
| Open the deck. | The present view does not show the first step of slide 1. |
| Press `j` at each step, to the last step. | The view does not show the next entry in the list of the steps. The check stops at the first such step. |
| Press `Home`, then `m`, then `Escape`. | The menu does not open, does not take the focus, does not close, or keeps the focus. |
| Press `/`, then `Escape`. | The list of keys does not open, does not take the focus, does not close, or keeps the focus. |
| Press `o`, then `Escape`. | The overview does not open or does not close. |
| Press `p`. | The handout view does not open. |

The keys come from the program of the presenter, so the check presses the keys that the list
of keys shows. A key changes the view in a frame of the browser, so the check waits up to
2 s for each change.

During these actions, each of these items is a problem too:

- each error in the script of the page,
- each rejected promise with no handler,
- each call of `console.error`.

An example is `The script: TypeError: x is undefined`.

A script with a loop that does not end blocks the page. The check waits 15 s for the answer
of the page to each action, and then it stops with an error and gives no report. The error
names the action, such as
`The page did not answer in 15 s when the check pressed the key j at 2.1.`.

## Tools

| Variable | Gives | Without it |
| --- | --- | --- |
| `EXPRESSO_CHROMIUM` | The path of Chrome or Chromium | The check looks in [the sequence of the search](#search-for-the-browser). |
| `EXPRESSO_AXE` | The path of `axe.min.js` | The check looks for `node_modules/axe-core/axe.min.js` in the current directory, and then in the directory of the deck. Then it looks in each parent of them, and then in the directory of the tools. Thus the directory of the deck comes before a parent of the current directory. |
| `EXPRESSO_PLAYWRIGHT` | The path of `cli.js` in the npm package `playwright` | The check looks for `node_modules/playwright/cli.js` in the same directories as axe-core. |
| `EXPRESSO_TOOLS` | The directory of the tools | `--install-check-tools` uses `expresso` in the cache directory of the user, such as `~/.cache/expresso` on Linux and `~/Library/Caches/expresso` on macOS. |

### Install the tools

`mix expresso --install-check-tools` installs the tools of the browser levels. It needs
`node` and `npm` on the `PATH`, and it takes no other argument. It runs these commands, in
sequence:

1. `npm install --prefix <directory> playwright axe-core`, with the directory of
   `EXPRESSO_TOOLS`. `Expresso.Check.Tools.packages/0` returns the version of each package.
   The version comes from `package.json` of Expresso, so it is the version that the tests
   of Expresso use.
2. `node <directory>/node_modules/playwright/cli.js install chromium`, which puts the
   Chromium and the headless shell into the cache of Playwright.

The exit status is 1 when a command fails. The error for a missing tool of a level gives
this command.

### Search for the browser

Without `EXPRESSO_CHROMIUM`, `--check=layout` and `--check=a11y` look for the browser in
this sequence:

1. The headless shell of Playwright, and then its Chromium, in the directory of
   `PLAYWRIGHT_BROWSERS_PATH`, or in the cache of Playwright without it. The headless shell
   starts quickly, and it gives the page its size exactly. The check uses the largest revision
   of each browser, such as `chromium_headless_shell-1194` before
   `chromium_headless_shell-999`.
2. `google-chrome`, `google-chrome-stable`, `chrome`, `chrome-headless-shell`,
   `headless_shell`, `chromium` and `chromium-browser` on the `PATH`. The check skips a
   command that runs or installs a snap, such as `chromium` on Ubuntu, because that command
   does not end.
3. Chrome and Chromium in the folder `Applications` of macOS.

The line `Browser:` of the report gives the path of the browser that ran.

Chrome and Chromium cannot make a page narrower than 500 px. When the page of the browser
does not have the size of `--size`, the check stops with an error, such as
`The browser chrome made a page of 500 × 667, and not of 375 × 667`. For a width under
500 px, give the headless shell of Playwright in `EXPRESSO_CHROMIUM`.

`--check=browser` also needs `node` on the `PATH`, the Chromium of Playwright, and the Hex
package `playwright_ex`. Expresso gives `playwright_ex` as an optional dependency, so a Mix
project adds it to its own deps. With `EXPRESSO_CHROMIUM`, Playwright
starts that browser in place of its own.

The check finds each tool before it renders the deck. A missing tool gives an error that
tells how to install it.

The browser starts with its sandbox. Chrome cannot start with its sandbox in some places,
for example as root in a container, or on a CI runner that limits user namespaces. There, set
the environment variable `EXPRESSO_NO_SANDBOX` to `1` or `true`, and the browser starts with
`--no-sandbox`. Each other value keeps the sandbox. Without the sandbox, a flaw of the
browser can give a page the rights of your user, so set the variable only where you must.
The browser opens only the copy of the document, in a temporary directory with its own
profile. The copy loads no page of an embed, and the fallback of each embed shows. The directory has a random name, and the
other users of the computer cannot read it. The check removes the
directory after the run, and also when you stop the check with Ctrl-C.

## Report

The report has these parts, in this sequence:

1. `Check of <input>:` and the number of slides.
2. `Checks:` and the checks of the level. A browser level gives the size of the page.
3. `Browser:` and the path of the browser, for a browser level. `--check=browser` gives
   `the Chromium of Playwright` without `EXPRESSO_CHROMIUM`.
4. `Notes:` and one line for each note. The part is absent when the deck has no note.
5. `Problems:` and one line for each problem. The part is absent when the deck has no
   problem.
6. `No problems.`, or the number of problems.

A line about one slide gives the number and the name of the slide, such as
`Slide 14 “resHit”, step 3`. A slide with no name gives its number only.

An error in the script of the page can stop the check of the page, such as an error of
axe-core. The report then gives each problem of the layout that the page found before the
error. The last problem is the error, such as `The check stopped: Error: axe failed`.

```text
Check of deck.exs: 3 slides
Checks: the render, the theme, the text for a screen reader, the layout at 1920 × 1080, and axe-core at each step and in each view
Browser: /home/user/.cache/ms-playwright/chromium_headless_shell-1194/chrome-linux/headless_shell

Notes:
  - The document is 291 KB.

Problems:
  - Slide 2 “long”, step 2: 1 line breaks in the code “const a = 1; const b = [1, 2, 3, 4, 5, 6…”
  - Slide 3 “low”, step 1: color-contrast, Elements must meet minimum color contrast ratio thresholds: the text area “Grey on grey”

2 problems.
```

## Exit status

| Status | When |
| --- | --- |
| 0 | The report has no problem. A note does not change the status. |
| 1 | The report has a problem, or the check stopped for an error. An error goes to the standard error, and the standard output then holds no report. |

## From a script

`Expresso.write!/2` takes the level as the keyword `check`, such as `check: :layout`.
It prints the report, and it raises an error when the report has a problem. It takes
one size, as the keyword `size`, such as `size: {1280, 720}`.

## Time

`--check` takes the time of a render. `--check=layout` and `--check=a11y` add the start of
the browser two times: one time to measure its window, and one time for the check.
Playwright gives the page its size, so `--check=browser` starts its browser one time. A
deck with two variants of a theme runs the checks of the page two times, so these levels
take approximately two times as long. For each size of `--size`, these levels run the checks
of the page one more time, for each variant.

The check stops a browser that does not end in 30 s for the measurement, or in 10 minutes for
the check. The check also gives an error. Then give a different browser in `EXPRESSO_CHROMIUM`.

`--check=a11y` uses most of its time for axe-core, at approximately 0.2 s for each step. At
each run, axe-core reads the whole document. Therefore, during the steps, the check removes
the menu, the list of keys and the copies of the slides from the document. For the Line 4 deck
of `examples/line4`, with 28 slides and 76 steps, these were the times after the compile:

| Level | Time |
| --- | --- |
| `--check` | 2 s |
| `--check=layout` | 11 s |
| `--check=a11y` | 36 s |
| `--check=browser` | 30 s |
