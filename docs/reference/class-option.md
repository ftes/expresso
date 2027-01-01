# `class` option

The `class` option gives CSS class names to a slide or to an element. A rule of
[the css option](css-option.md) can then select that slide or that element only.

```elixir
defmodule MyDeck do
  use Expresso

  css ~S"""
  .dense .code pre {
    font-size: 0.4rem;
  }
  .quiet {
    font-style: italic;
  }
  """

  slide "the server" do
    class "dense"

    code "elixir" do
      src "lib/my_app/server.ex"
    end

    text_area(text: "A text in italics", class: "quiet")
  end
end
```

`Expresso.Builder` takes the same option, such as `slide("one", class: "dense")` and
`text_area(text: "a", class: "quiet")`.

## Where you write it

| Place | The element that gets the classes |
| --- | --- |
| A slide | The `section` of the slide in the present view, and the `section` of each page that the slide has in the handout view. |
| `text_box`, `text_area`, `image`, `list`, `item`, `table`, `row`, `quotation`, `spacer`, `code`, `math`, `diagram`, `embed`, `video`, `audio`, `qr_code`, `chart`, `series`, `node`, `tree`, `stat`, `icon`, `columns`, `column`, `callout`, `toc`, `footnote` and `shape` | The root element of the element, such as the `div` of a code element or the `tr` of a row. |

A `part` of a diagram, a `frame` of a chart, an `on` entity and `pause` do not take the
option.

## Value

The value is one class name or more, with a space between two names, such as `"dense"`
or `"dense wide"`. A name starts with a letter, an underscore, or a hyphen and a letter.
The other characters are letters, digits, underscores and hyphens.

The compiler gives an error for a value that is not such a list of names.
`Expresso.Builder` raises an `ArgumentError` with the same message after the name of
the function and the option, such as `text_area: invalid value for :class option: ...`.

## Classes of the theme

The element keeps the class of the theme, and the classes of the option come after it.
A code element with `class "tiny"` thus has the classes `code tiny`. The rules of the theme
still apply, and a rule of the deck can select `.code.tiny`.

Use names that the theme does not use, such as `dense` or `quiet`. A name of the theme,
such as `code` or `slide`, gives the element the rules that the theme has for that part.

The compiler gives a warning for each name of the theme in the option, and the deck still
compiles. For example, `sources` is the class of the page of the sources in the handout
view. A slide with `class "sources"` gets smaller text, and the compiler gives this warning
at the line of the option:

```text
deck -> slide -> sources: the slide has the class "sources", and the theme has rules for that class. Use a different name, such as "my-sources"
```

Give the slide or the element a different name. Use the new name in the `css` option too.
`Expresso.Builder.deck/2` writes the same warning to the standard error.

The `class` attribute of a tag in [a template](template-option.md) is not this option, so it
gets no warning. A template can use a class of the theme, such as `slide-main`.

## A rule for a slide

A rule that starts with the class of a slide selects the elements of that slide only,
such as `.dense .code pre`. The rule applies in the present view, in the handout view and
on paper, because each page of the slide has the class.
