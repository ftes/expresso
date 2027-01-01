# `reveal_with_slide` option

The `reveal_with_slide` option shows the first child of `reveal` together with its slide. It
removes the step 0 that such a slide has by default.

```elixir
slide "the plan" do
  reveal_with_slide true

  heading "The plan"

  list do
    reveal true
    item "Freeze the code on Monday"
    item "Test on Tuesday and Wednesday"
    item "Release on Thursday"
  end
end
```

`Expresso.Builder` takes the same option, such as `slide("the plan", reveal_with_slide: true)`
and `deck(slides, reveal_with_slide: true)`.

## Values

| Value | Effect |
| --- | --- |
| No option, or `reveal_with_slide false` | A slide whose first child of `reveal` takes step 1 opens at step 0 with no such child. This is the default. |
| `reveal_with_slide true` | A slide has no step 0. The first child of `reveal` shows together with the slide. |

## Deck and slide

The option applies to the deck and to a slide. A slide with no option takes the option of
the deck, and an option of a slide replaces it. This deck turns off step 0 for each slide
except one:

```elixir
defmodule MyDeck do
  use Expresso

  reveal_with_slide true

  slide "the plan" do
    reveal_with_slide false

    list do
      reveal true
      item "Freeze the code"
    end
  end
end
```

## Step 0

A slide has a **step 0** in front of step 1 when a child of `reveal`, or an element that
gets its step from `auto_reveal`, takes step 1. At step 0, each element with no steps shows,
such as the heading. No child of `reveal` shows. The first child shows at step 1, after one
press of the key for the next step.

With `reveal_with_slide true`, each step is the same as it was before step 0 existed:

- The slide has no step 0, so it opens at step 1.
- The first child of `reveal` shows at step 1, together with the slide.
- An element with `reveal` under `auto_reveal` takes its own step, as it did before. See
  [the overlay options](overlay-options.md#auto_reveal).

## What stays the same

- The step numbers of the items of a list with `reveal true` are 1, 2 and 3 in both cases.
  No step number changes when you turn the option on or off.
- A slide with a `pause()` in front of its first child of `reveal` has no step 0, with or
  without the option.
- A slide with no `reveal` and no `auto_reveal` has no step 0.
- The handout view, a print and the exports have no page for step 0, so the option does not
  change them.

## When to use the option

Use `reveal_with_slide true` when the first child of a slide must show with the slide, and
when a slide has no heading and only a `reveal` element. Such a slide opens blank at
step 0, and the option opens it with its first child.

For the rules of step 0, see [the overlay options](overlay-options.md#reveal).
`docs/reveal-first-step.md` gives the reasons for the design.
