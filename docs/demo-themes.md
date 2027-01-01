# The themes of the demo GIFs and the size of the headings

This document gives the design for the colors of the GIFs and the stills of the guides, and
for the size of the slide headings of each deck. The maintainer asked for this change in
December 2026. The code contains this design. The document records ten decisions, and each
is settled.

## Problem

The guides show 166 GIFs and stills of the example decks. Most example decks have no `theme`
option, so the pictures showed the default theme: black text on white. Each heading of a
slide was in capital letters, at twice the size of the text. A reader saw the pictures as
plain, and the headings as too loud.

Two causes gave this result:

- **The theme.** `mix expresso.gifs` recorded each deck with its own theme, and the default
  theme has no color in the text.
- **The headings.** `assets/style.css` gave `h1` the size `2rem` and
  `text-transform: uppercase`. Each deck got this rule, and not only the examples.

## Size of the headings

No formula gives the size of a heading, but three measurements limit it:

1. **The smallest size comes from the distance to the screen.** A reader reads a letter by
   the angle that it fills in the eye. ANSI/HFES 100 recommends 20 to 22 arcminutes for the
   height of a character, and 16 as the minimum. This angle sets the size of the text, not
   of the heading. The text of a slide is `1rem`, which is 48 pixels on a slide of 1280 by
   720 pixels, or 1/15 of its height. This size is large for a slide.
2. **The heading is a step on a scale.** Typography uses a modular scale. Each level is the
   level under it, times a constant ratio, such as 1.25, 1.333, 1.5 or 1.618. The ratio must
   be large enough to show the levels at once. A larger ratio adds only weight. The old
   ratio was 2, the top of the usual range.
3. **A heading should fit on one line.** The 270 headings of `examples/` have a median of 16
   characters and a 90th percentile of 42 characters. At `2rem`, a line holds approximately
   24 characters. At `1.5rem`, a heading of 42 characters fits with one word on a second
   line.

Capital letters make a heading look larger. Each capital letter has the full height, so a
heading in capitals looks about one third larger than the same heading in mixed case.

## Decisions

1. **The pictures of the guides use Rosé Pine.** The maintainer made this decision. Rosé
   Pine Dawn gives the light pictures, and Rosé Pine Moon gives the dark pictures. Both are
   built-in themes, so they meet the contrast minimums of `docs/reference/theme-option.md`.
2. **Each picture has a light file and a dark file.** The maintainer made this decision. A
   GIF can show only one theme. Therefore the task records an example two times: with
   `prefers-color-scheme: light` and with `prefers-color-scheme: dark`.
3. **One render gives the two files.** The task gives the deck the theme
   `dark: :rose_pine_moon, light: :rose_pine_dawn`, which follows the color scheme of the
   page. The recorder has a browser context for each scheme. Thus each deck renders one
   time, and a deck file of the DSL defines its module one time.
4. **The light file keeps the old name.** The light file is `name.gif`, and the dark file
   is `name-dark.gif`. A link to an old file then still works, and the light file is the
   file for a reader with no color scheme.
5. **A guide shows a `picture` element.** A `source` with
   `media="(prefers-color-scheme: dark)"` gives the dark file, and the `img` gives the light
   file and the text for a screen reader. GitHub and ExDoc both show the element. ExDoc has
   its own switch for a dark page, and the element follows the system and not that switch.
6. **A deck with a `theme` option keeps its theme.** Six example decks show a theme, such as
   the variants of `theme_variants.exs` or the map of `theme_map.exs`. The task records each
   one time, with the light scheme. `@own_theme` of the task lists them, and a test makes
   sure that the list agrees with the decks.
7. **The stills of the themes do not change.** Each still shows its theme, so the task
   records each one time.
8. **No heading has capital letters.** The maintainer made this decision. The rule
   `text-transform: uppercase` goes from `h1` for each deck, and not only for the pictures.
   A user who wants capitals can add the rule to the CSS of the deck.
9. **The headings use a scale with the ratio 1.5.** The maintainer made this decision. `h1`
   is `1.5rem`, or 72 pixels, and `h2` is `1.25rem`, so it stays smaller than `h1`. The text
   stays at `1rem`. The maintainer compared `2rem`, `1.75rem`, `1.5rem` and `1.333rem` in
   both themes before the decision.
10. **The job `gifs` runs in four parts.** Each part took about three minutes with two
    parts. The task now records most examples two times, so four parts keep each job at
    about three minutes.

## Result

- `Mix.Tasks.Expresso.Gifs` gives each example a list of color schemes and a theme. An
  example without its own theme has the schemes `[:light, :dark]` and the Rosé Pine pair.
  `files/1` returns the names of its files, and `file/2` returns the name for one scheme.
- The task now loads each deck with `Expresso.load_file/1` and writes it as `Expresso.main/2`
  does, with the copies of the files of `external` elements. Before the change, only the
  deck of the themes could get a theme from the task.
- `Expresso.Recorder.start/0` makes a browser context for each scheme, and `record/5` takes
  the scheme.
- 163 embeds in 52 pages became `picture` elements. The 27 stills of the themes and the
  pictures of the 6 decks with their own theme stay Markdown images.
- `test/expresso/examples_test.exs` makes sure that each use of a light file of an example
  with two schemes is the `img` of a `picture` with its dark file. It also makes sure that an
  example has the dark scheme exactly when its deck has no theme of its own. A deck without
  a `theme` option has the theme `:default` after the load, so the test treats `:default` as
  no theme.
- `test/e2e/gifs_test.exs` records an example in both schemes. It makes sure that the first
  pixel of the light GIF is the background of Rosé Pine Dawn, `#faf4ed`, and that the first
  pixel of the dark GIF is the background of Rosé Pine Moon, `#232136`.
