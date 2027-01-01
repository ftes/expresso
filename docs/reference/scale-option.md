# `scale` option

The `scale` option of a deck tells how the text of a slide follows the size of the window.
Without it, the text does not grow in a window larger than 1280 by 720 pixels. With
`scale :fit`, the text grows with the window.

```elixir
defmodule MyDeck do
  use Expresso

  scale :fit

  slide "one" do
    heading "The same slide on each screen"
  end
end
```

`Expresso.Builder` takes the same option, such as `deck(slides, scale: :fit)`.

## Values

| Value | A window larger than 1280 by 720 pixels | A smaller window |
| --- | --- | --- |
| `:limit` | The text keeps 48 pixels for 1rem, and a slide has more room. This is the default. | The text becomes smaller with the window. |
| `:fit` | The text becomes larger with the window. | The text becomes smaller with the window. |

With `scale :fit`, a slide has 26.67rem of width or 15rem of height in each window. It thus
has the same line breaks and the same places in each window with the same proportion. Two
such windows are 1280 by 720 and 3840 by 2160 pixels. A window with a different proportion,
such as 4:3, gives a slide more room in one direction. [The size of a
slide](slide-size.md) gives the font size for some windows.

The tests of this rule use Chromium. A different browser can give each letter a width of
whole pixels. A line that fills almost all its width can then break at a different word.

In Chromium on macOS, the letters of a slide are a little thinner with `scale :fit`. This
keeps the exact width of each letter.

## When to give it

- Give `scale :fit` when you do not know the screen of the talk, or when you present on a
  screen with many pixels. You then design each slide one time, at 1280 by 720 pixels.
- Keep the default when a slide must use the room of a large window, such as a slide with
  a long code element. A slide that needs a window of 1920 by 1080 pixels does not fit with
  `scale :fit`.

To find a slide that does not fit, run
[`--check=layout`](../how-to/check-the-layout.md) with one size for each proportion.

## What follows the scale

- Each length in `rem` and in `em`.
- One number of pixels in an option of an element, such as `width "300px"`.
- The lines of a slide, such as the line of a table, of a chart and of a window frame. In a
  window smaller than 1280 by 720 pixels, a line keeps its pixels.
- The outline of the state `alert`. It also keeps its pixels in a small window.
- The pages of the overview and of the speaker view, and the small slides of the menu.
- The dot of the laser pointer and the lines of the drawing.

## What does not follow the scale

- An image or a diagram with no `width` option. It keeps its natural size, so it is small
  next to the text of a large window. Give it a `width`, such as `"60%"` or `"600px"`.
- A length in pixels in [the css option](css-option.md). Use `rem`.
- The content of the page in an `embed` element.
- The parts of the presenter, such as the menu, the list of keys and the texts of the
  speaker view.

## Export and paper

A page of `--pdf` has the same layout as the picture of `--png` with the same `--size`.
Each page of the handout keeps the text size of paper. See
[The export options](export-options.md).

`docs/small-windows.md` in the repository gives the reasons for the design.
