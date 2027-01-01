# Overlay options

These options animate the elements of a slide. An overlay divides a slide into steps. The
first step is step 1, or step 0 for a slide with a step 0. See [`reveal`](#reveal). For the
design, see [Overlays](../overlays.md).

## Forms of a step specification

`at` and `on` take the same forms.

| Term | Steps |
| --- | --- |
| `3` | Step 3 only. |
| `2..4` | Step 2 to step 4. |
| `[2, 5..7]` | Step 2, and step 5 to step 7. |
| `[from: 2]` | Step 2 and each step after it. |
| `:next` | The current value of the slide's counter. |
| `[from: :next]` | The current value of the counter, and each step after it. |
| `[2, from: 5]` | Step 2, and step 5 and each step after it. |

Each slide has a counter that starts at 1. `:next` takes the current value of the counter,
and then it adds 1 to the counter. `pause()` also adds 1 to the counter. No form can name
step 0, and `at 0` is an error. An element with no `at` option shows at step 0.

## `at`

The steps that show the element. The element fades in when the slide moves to one of these
steps, and it fades out when the slide moves to a different step. An element without `at`
shows at each step. A child shows only at the steps of its parent.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/overlay-at-dark.gif">
  <img alt="Elements that fade in at steps 2 and 3" src="https://raw.githubusercontent.com/rellen/expresso/media/overlay-at.gif">
</picture>

## `effect`

The way in which an element shows and hides at the steps of its `at` option.

| Value | Effect |
| --- | --- |
| `:fade` | The element fades in and out. This is the default. |
| `:grow` | The element fades in from 80% of its size to its size. |
| `:fly_up` | The element fades in and moves up by 1rem to its place. |
| `:fly_down` | The element fades in and moves down by 1rem to its place. |
| `:fly_left` | The element fades in and moves left by 1rem to its place. |
| `:fly_right` | The element fades in and moves right by 1rem to its place. |
| `:wipe` | A clip opens the element from left to right. The element does not fade. |
| `:blur` | The element fades in from a blur of 0.2rem to sharp. |
| `:type` | The text of the element shows one character at a time. The element does not fade. See [The effect `:type`](#effect-type). |

An element, a slide and the deck take the option. An element uses the nearest value: its
own value, then the value of the nearest parent, then the slide, then the deck. A list
with `reveal true` and `effect :fly_up` therefore flies each item in. An item with
`effect :fade` in that list fades.

At the last step of the element, the same effect runs in the other direction. An element
with `:grow` then gets smaller, and an element with `:fly_up` moves down. An element with
`:type` hides at once. An element without an `at` option shows at each step, so its effect
has no result.

The `css` option of the deck can give more effects. See [The css option](css-option.md).

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/overlay-effects-dark.gif">
  <img alt="Five boxes, each with a different effect" src="https://raw.githubusercontent.com/rellen/expresso/media/overlay-effects.gif">
</picture>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/overlay-effect-list-dark.gif">
  <img alt="The items of a list fly up one after the other, and the last item flies out after a step back" src="https://raw.githubusercontent.com/rellen/expresso/media/overlay-effect-list.gif">
</picture>

### Effect `:type`

`effect :type` shows the text of an element one character at a time, with a cursor after
the newest character. For the design, see [The typewriter effect](https://github.com/rellen/expresso/blob/main/docs/typewriter-effect.md).

```elixir
slide "type" do
  heading "A call"
  pause()

  code "elixir" do
    at from: :next
    effect :type
    text ~s|IO.puts("Hello, world!")|
  end
end
```

| Element | What types |
| --- | --- |
| a `text_area`, an `item`, a `list` and each other element with text | The text of the element, in the order of the document. |
| a `code` element with `at` | Each line of the code, one after the other. |
| a `code` element with `reveal` | The lines of one group, one after the other, at the step of the group. |
| a `list` with `reveal true` | Each item, at its own step. |
| a tag with `at` in a text with the effect | The part of the text, at its own steps. |

These rules apply:

- The time is 40 ms for each character. White space takes no time.
- `speed :fast` gives 20 ms to each character, and `speed :slow` gives 80 ms. A number,
  such as `speed 1500`, is the time of the whole text in milliseconds. The `easing` option
  does not change the effect.
- The text of step 1 shows with the slide. Put `pause()` in front of the element, and the
  text then types at step 2.
- The text hides at once at the last step of the element. After a step back, a text that
  shows again is complete at once.
- An element inside with its own steps is not part of the text. It shows at its own
  steps, with its own effect.
- A picture, a formula, an icon and the line numbers of a `code` element show at once. An
  element with no text fades.
- A screen reader reads the whole text at once. A reader who asks for reduced motion sees
  the whole text at once. A page of the handout view and paper show the whole text.
- The custom property `--type-char` gives the time of one character, and
  `--type-cursor-width` and `--type-cursor-color` change the cursor. See
  [The css option](css-option.md).

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/typewriter-dark.gif">
  <img alt="A sentence types, and then two groups of lines of code type" src="https://raw.githubusercontent.com/rellen/expresso/media/typewriter.gif">
</picture>

## `on`

An entity in an element that changes the element at a set of steps. The first argument is a
step specification.

| Option | Effect |
| --- | --- |
| `state: :alert` | The theme draws an outline around the element. A line or an arrow of the `shape` element gets a stroke that is 4px wider, and no outline. |
| `state: :dim` | Each color of text in the element changes to the dimmed color of its role. An image, an SVG file, an embed and a video show at the dim opacity of the theme. |
| `state: :highlight` | The theme draws a bar in the accent color at the left of the element. See "Bar of the state `highlight`" below. |
| `set: [x: "-300px", y: "0px"]` | The element moves by that distance. A length in pixels becomes smaller with the slide in a small window. See [The size of a slide](slide-size.md). |
| `set: [scale: 1.5]` | The element changes its size by that factor. |
| `set: [rotate: "-8deg"]` | The element turns by that angle. |
| `set: [opacity: 0.3]` | The element shows at that opacity, from 0 to 1. |
| `set: [color: "#c92a2a"]` | The text of the element changes to that color. |
| `copy_to: ["hole1", "hole2"]` | A copy of a part goes to each element of the SVG file, or to each part of the formula. Each copy shows from the first step of the entity. See "Copy a part to other places" below. |
| `move_to: "station"` | A part of a diagram moves to the center of the element with the id `"station"` in the same SVG file. A part of a formula moves to the center of the part `"station"` in the same formula. See "Move a part to another part" below. |

An `on` entity can be in each element, in an item of a list and in a row of a table. It can
also be in a part of a diagram or of a formula. In a diagram, `x` and `y` are in the units of
the SVG file. A part inside a `text` element of the file, such as a `tspan`, can fade, dim and
change its color. It cannot move or get an outline.

### Bar of the state `highlight`

The state `highlight` marks the element in focus with a bar at its left. The bar has the
place, the width and the color of the bar that a line of code in focus gets.

- The bar takes no space, so the content of the element does not move.
- The bar has the height of the element. The bar of an item or of a footnote is at the
  left of its marker. The bar of a box in a tree is inside the box, at its left edge.
- In forced colors, the bar has the color of the text. See
  [Forced colors](accessibility.md#forced-colors).
- The handout view and paper show the bar at the step of the state.
- A part of a diagram, a part of a formula and a series of a chart are in an SVG or in
  MathML. Thus they get no bar. Give such a part the state `alert`, or a color with `set`.
- A line of code and a token of code get the bar from the `highlight` option of the code
  element. See [The code element](code-element.md).

```elixir
slide "the steps" do
  list do
    item "Build the release"

    item "Copy it to the server" do
      on 2, state: :highlight
    end
  end
end
```

## A part of a text

A tag in the text of a `text_area` or of an `item` takes the attribute `at`. The part of
the text in the tag then shows at those steps. With the attribute `state`, the part shows
at each step, and it has the state at those steps.

```elixir
text_area(text: ~s(The answer is <span at="2-">42</span>. It is <em at="3" state="alert">not</em> 41.))
```

| Attribute | Effect |
| --- | --- |
| `at="2-"` | The part shows at step 2 and at each step after it. |
| `at="3" state="alert"` | The part shows at each step. At step 3, its color changes to the accent color of the theme. |
| `at="3" state="dim"` | The part shows at each step. At step 3, its color changes to the dimmed color of the text. |

The value of `at` is a step specification in text:

| Text | Steps | The form of the `at` option |
| --- | --- | --- |
| `2` | Step 2 only. | `2` |
| `2-4` | Step 2 to step 4. | `2..4` |
| `2-` | Step 2 and each step after it. | `[from: 2]` |
| `+` | The current value of the slide's counter. | `:next` |
| `+-` | The current value of the counter, and each step after it. | `[from: :next]` |
| `2,5-` | Step 2, and step 5 and each step after it. | `[2, from: 5]` |

These rules apply:

- Each tag takes the attributes, such as `span`, `b`, `em`, `code` and `a`. The tag keeps
  its other attributes.
- A part with steps fades in and out. A hidden part keeps its space in the line, so the
  text around it does not move. The `effect` option does not change a part, with one
  exception: a part of a text with `effect :type` types.
- The counter of the slide goes through the element first, then through its parts in the
  order of the text, then through the next element. Thus `+` in a part is the step after
  the step of its element.
- A part shows only at the steps of its element.
- A step that the slide does not have is an error, as for an element.
- A part of a later step is hidden from a screen reader until its step, as an element is.
- To give a part steps and a state, put a tag with `state` in a tag with steps.

The theme reads the custom property `--text-part-alert-color` for the color of the state
`alert`. The default is `--accent`.

The compiler gives an error for:

- a value of `at` that is not one of the forms,
- a state that is not `alert` or `dim`,
- a tag with `state` and no `at`.

### Move a part to another part

`on 3, move_to: "station"` in a `part` moves the part at step 3, so its center is at the
center of the element with the id `"station"`. The render reads the SVG file, measures the
two elements, and writes the distance as `x` and `y` in the units of the file. A change of
the file changes the distance at the next render.

- Only an `on` entity of a `part` takes `move_to`. The compiler gives an error for a
  different element.
- The `set` of the same `on` entity can hold other keys, such as `scale`, and it cannot
  hold `x` or `y`, because `move_to` gives them.
- The render gives an error for an id that the file does not have, and for an element with
  no shape, such as a `title`.
- A part of a `math` element moves to a different part of its formula. The presenter script
  measures that movement in the browser, because the place of a part comes from the fonts. See
  [the math element](math-element.md#move-a-part-to-another-part).

The render measures the box of each element from its attributes, with the `transform` of
the element and of each parent. A path gives the box of its points and of its control
points. A text has no width without its font, so a text gives the point of its `x` and
`y`. A group thus gets the center of its shapes, and a text that goes past the shapes of
its group does not move that center.

### Copy a part to other places

A `copy` entity in a `part` of a diagram or of a formula makes a copy of the part at a step. The copy moves
to the center of its target, and the part stays at its place. A β-reduction uses copies to
put the argument in the place of each bound variable.

```elixir
diagram "reduction.svg" do
  part "arg" do
    copy "hole1", at: [from: 3]

    copy "hole2" do
      at from: 3
      on [from: 4], state: :dim
    end
  end
end
```

At its first step, a copy fades in on its part, and then it moves to its target. At each
later step of its `at`, the copy stays at its target. Before its first step, the copy does
not show.

| Option | Effect |
| --- | --- |
| The argument | The id of the element in the SVG file where the copy goes. |
| `at` | The steps that show the copy. The option is necessary. |
| `as` | The name of the copy. The default is the part, `@` and the target, such as `"arg@hole1"`. |
| `effect` | How the copy shows and hides. The default is the effect of the part. |
| `on` | The states of the copy, as for an element. |

- The render copies the element of the part after that element. Each element of the copy
  gets a new `id`, so the file keeps one element with each `id`. The root gets the name of
  the copy. Each other element gets the name of the copy, `-` and its old `id`, such as
  `"body@line2-bound"`. A `part` entity can name such an element.
- A copy does not change its target. To hide a bound variable when the argument lands on it,
  give the variable a `part` with `at` or `on`.
- A screen reader does not read a copy, because it repeats a part.
- The compiler gives an error for a copy to its own part, and for two parts or copies with
  the same name. The render gives an error for a target that the file does not have.
- A `copy` with a `do` block takes `at` inside the block, as above.

A `part` entity with the name of a copy adds its `on` entities, its `effect` and its copies to
that copy. A copy of a copy fades in where its source landed, and then it moves to its own
target. A proof uses this to copy a term in one reduction and to copy it again in the next.

```elixir
part "arg" do
  copy "hole1", at: [from: 3]
end

part "arg@hole1" do
  on [from: 6], state: :dim
  copy "hole3", at: [from: 5]
end
```

- A `part` entity with the name of a copy takes no `at`, because the copy has its own.
- A copy of a copy starts at the target of its source, also when its source moves later.
- The compiler gives an error for a loop of copies, such as two names that `as` gives to
  each other.

The `copy_to` option of an `on` entity is a short form for copies with no options of their
own. `on 3, copy_to: ["hole1", "hole2"]` gives a copy to each target, and each copy shows
from step 3 to the last step of the slide. The `on` entity can also take `state` and `set`
for the part. `copy_to` needs step numbers, so the compiler gives an error for `:next` in
its entity. A `copy` entity takes `at: :next`.

`docs/part-copies.md` gives the design.

The theme reads the custom properties that `set` writes. The compiler gives a warning for a
key that the theme does not use. The theme of this project uses `x`, `y`, `scale`,
`rotate`, `opacity` and `color`.

The theme registers `x`, `y`, `scale`, `rotate` and `opacity` with a type. The browser
ignores a value of a different type, and the element does not change. The compiler gives a
warning for such a value:

| Key | Type | Correct value | Value with a warning |
| --- | --- | --- | --- |
| `x`, `y` | A length | `"400px"`, `"2rem"`, `0` | `400`, `"50%"` |
| `rotate` | An angle | `"45deg"`, `"0.5turn"` | `45`, `0` |
| `scale`, `opacity` | A number | `1.5`, `"0.3"` | `"150%"` |

A value with a CSS function, such as `"calc(100% - 2rem)"`, gets no warning.

A state cannot take the name of a property that the theme registers. `state: :scale` and
`state: :x` are examples. The compiler gives an error for such a state.

Two `on` entities can apply at the same step, and each writes its own keys. The element
then moves, changes its size and turns together. Code keeps the colors of its syntax, and
`color` changes only the text without a syntax color. The theme writes the dimmed color of
each role, such as `--text-dim`, and a deck can replace one in its `css` option.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/overlay-alert-dark.gif">
  <img alt="The alert state at step 2" src="https://raw.githubusercontent.com/rellen/expresso/media/overlay-alert.gif">
</picture>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/overlay-move-dark.gif">
  <img alt="The move of a box at step 2" src="https://raw.githubusercontent.com/rellen/expresso/media/overlay-move.gif">
</picture>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/overlay-scale-dark.gif">
  <img alt="A box that grows at step 2 and turns at step 3" src="https://raw.githubusercontent.com/rellen/expresso/media/overlay-scale.gif">
</picture>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/overlay-color-dark.gif">
  <img alt="Text that turns red at step 2, and a box that fades to 30% at step 3" src="https://raw.githubusercontent.com/rellen/expresso/media/overlay-color.gif">
</picture>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/overlay-row-dark.gif">
  <img alt="A table row with an outline at step 2, and a row that moves at step 3" src="https://raw.githubusercontent.com/rellen/expresso/media/overlay-row.gif">
</picture>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/overlay-diagram-dark.gif">
  <img alt="A diagram box that moves up with its arrow at step 2, and a new box and arrow at step 3" src="https://raw.githubusercontent.com/rellen/expresso/media/overlay-diagram.gif">
</picture>

## `reveal`

| Element | Value | Effect |
| --- | --- | --- |
| `list` | `true` | Each item shows at its own step. |
| `table` | `true` | Each row shows at its own step. |
| `code` | a list of line numbers, ranges and texts, such as `[1..3, 5..6]` or `[[from: "def ", to: "end"]]` | Each group of lines shows at its own step. A line that does not show keeps its space. With `src`, a number is the number of the line in the file. See [the code element](code-element.md). |
| `chart` | `true` | Each series shows at its own step. A pie, a treemap and a sunburst take no `reveal`. See [the chart element](chart-element.md). |
| `toc` | `true` | Each entry shows at its own step. See [the toc element](toc-element.md). |

A slide opens with no child of `reveal` on it. Such a slide has a **step 0** in front of
step 1. At step 0, each element with no steps shows, such as the heading, the header of a
table and the axes of a chart. The first child shows at step 1, after one press of the key
for the next step. No step number changes: the items of a list with `reveal true` show at
steps 1, 2 and 3.

- A `pause()` in front of the first child gives that child step 2, so the slide has no
  step 0.
- A slide with no `reveal` and no `auto_reveal` has no step 0.
- An `at` option that the author wrote gives no step 0. An element with `at 1` shows
  together with the first child, and not at step 0.
- The groups of the `highlight` option and the frames of a chart or of a tree give no
  step 0.
- The option `reveal_with_slide true` removes step 0. See
  [The `reveal_with_slide` option](reveal-with-slide-option.md).

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/overlay-list-dark.gif">
  <img alt="The items of a list, one at each step" src="https://raw.githubusercontent.com/rellen/expresso/media/overlay-list.gif">
</picture>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/overlay-code-dark.gif">
  <img alt="Two groups of lines of code" src="https://raw.githubusercontent.com/rellen/expresso/media/overlay-code.gif">
</picture>

## `dim`

A `list`, a `table`, a `code` element, a `chart` and a `toc` take `dim true`. The option gives
each child the state `dim` from the first step of a later child. The newest child then shows
in full, and the earlier children show in their dimmed colors. The option reads the steps of
the children, so it works with `reveal` and with an `at` option on each child. A child without
steps, such as the header of a table, does not dim.

A color that a rule of the deck gives to text does not dim. For the procedure to make it dim,
see [Make a color of your own dim](../how-to/style-one-slide.md#make-a-color-of-your-own-dim).

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/overlay-dim-dark.gif">
  <img alt="The earlier items of a list dim" src="https://raw.githubusercontent.com/rellen/expresso/media/overlay-dim.gif">
</picture>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/overlay-dim-code-dark.gif">
  <img alt="The earlier groups of lines of code dim" src="https://raw.githubusercontent.com/rellen/expresso/media/overlay-dim-code.gif">
</picture>

## `auto_reveal`

The slide option `auto_reveal true` shows each element of the slide at its own step, one
after the other. The option does not change a `footnote` or a `spacer`, because neither
element has visible content of its own on the slide.

An element with `reveal` takes no step of its own under `auto_reveal`. It shows together
with the first thing inside it that takes a step, which is usually its first child. Take
a `text_box` and a `list` with `reveal true` and two items. The slide has the steps 0 to 3.
The box shows at step 1. The list and its first item show at step 2. The second item shows
at step 3. When nothing inside the element takes a step, such as in a list with no item,
the element takes its own step.

The first element of the slide takes step 1, so the slide opens at step 0 with only the
heading and the other elements that have no steps. The option `reveal_with_slide true` removes step 0 and this rule.

## `pause`

`pause()` between two elements of a slide adds 1 to the counter of the slide. It shows no
element by itself. An element after it reads the new value with `:next`. Write the
parentheses, because Elixir reads a bare `pause` as a variable.

A slide with a `reveal` element opens with no child of it, so `pause()` is not necessary
to open such a slide with no item.

`pause label: "The restart"` also gives a name to the step after the pause. The speaker
view shows it. See [Step labels](step-labels.md).

## `speed`

The time that each animation of an element takes: its effect, the changes of its `on`
entities and the state `dim`.

| Value | Time |
| --- | --- |
| `:fast` | 150 ms |
| `:normal` | 300 ms, the time of the theme without the option |
| `:slow` | 600 ms |
| a number, such as `1200` | That number of milliseconds |

An element with `effect :type` reads the option in a different way. See
[The effect `:type`](#effect-type).

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/overlay-speed-dark.gif">
  <img alt="Four boxes that move with different speeds" src="https://raw.githubusercontent.com/rellen/expresso/media/overlay-speed.gif">
</picture>

## `easing`

The change of the speed during each animation of an element.

| Value | Easing |
| --- | --- |
| `:ease_in_out` | A slow start and a slow end. This is the easing of the theme without the option. |
| `:ease_out` | A fast start and a slow end. |
| `:linear` | The same speed from the start to the end. |
| `:spring` | A small overshoot at the end, as a spring. |

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/overlay-easing-dark.gif">
  <img alt="Four boxes that move with different easings" src="https://raw.githubusercontent.com/rellen/expresso/media/overlay-easing.gif">
</picture>

## Rules of `speed` and `easing`

An element, a slide and the deck take both options. An element uses the nearest value, as
for `effect`: its own value, then the value of the nearest parent, then the slide, then
the deck. A child of an element also animates with the time and the easing of that
element.

The options do not change the transition between slides. The transition option has its
own time. A reader who asks for reduced motion gets no animation, and each change is
instant. The same is true on paper.

## In `Expresso.Builder`

`Expresso.Builder` takes the same options and the same forms, with the same checks:

| DSL | `Expresso.Builder` |
| --- | --- |
| `at :next` in the block of an element | `at: :next` in the keyword list of the function |
| `effect`, `speed`, `easing`, `reveal`, `dim` | The same keys in the keyword list |
| `auto_reveal true` in a slide | `slide("name", auto_reveal: true)` |
| `reveal_with_slide true` in a slide or in the deck | `slide("name", reveal_with_slide: true)` and `deck(slides, reveal_with_slide: true)` |
| `on 2, state: :alert` in an element | `on: [on(2, state: :alert)]` in the keyword list of the element |
| `pause()` in a slide | `pause()` in the `elements` list of the slide |

This deck has four steps. The second text box shows only at step 2, and the items of the
list show at step 3 and step 4:

```elixir
import Expresso.Builder

deck([
  slide("steps",
    elements: [
      text_box(elements: [text_area(text: "Step 1 and after")]),
      pause(),
      text_box(
        at: :next,
        effect: :grow,
        elements: [text_area(text: "Step 2 only")],
        on: [on(2, state: :alert)]
      ),
      list(reveal: true, dim: true, elements: [item("One"), item("Two")])
    ]
  )
])
```

`Expresso.Builder.deck/2` runs the overlay checks of the DSL. A step that is more than the
maximum step of a slide raises a `Spark.Error.DslError`, with the same message as the
compiler of the DSL.

