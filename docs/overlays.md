# Overlay specifications

This document gives the design for overlays. The code contains each part of this design.
The section "Progress" gives the date of each slice, and the section "Changes to the
current code" says where each part is.

An overlay is a step in a slide. Overlays give reveals, emphasis and movement inside one
slide.

## Model

A slide is a function of a step index. The renderer runs one time. It writes all the
states of the slide into one HTML document. CSS then shows the state for the current
step.

The document does not contain a timeline. The person who gives the presentation controls
the step index. CSS calculates the intermediate values between two steps.

This model has one important limit. A CSS transition changes the appearance of one
element. A CSS transition cannot change one element into a different element. Each rule
in this document is a result of this limit.

## Syntax

An overlay specification tells the compiler which steps show an element. Put the
specification in the `at` option of an element.

### Specification

A specification is an Elixir term. The `at` option accepts these forms:

| Term | Meaning |
| --- | --- |
| `3` | Step 3 only. |
| `2..4` | Step 2 to step 4. |
| `[2, 5..7]` | Step 2, and step 5 to step 7. |
| `[from: 2]` | Step 2 and each step after step 2. |
| `:next` | The current value of the slide counter. |
| `[from: :next]` | The current value of the slide counter, and each step after it. |
| `[2, from: 5]` | Step 2, and step 5 and each step after step 5. |

A list holds integers, ranges and `from:` items in any order. `[2, from: 5]` is a list
with a keyword tail, and `mix format` keeps it. An author writes the option as a call
inside the block of the element, `at 3`, in the form of Spark. Spark does not accept an
option as a keyword in front of the block, so `text_box at: 3 do` is not a form.

A call of the DSL has no parentheses, and `.formatter.exs` lists each call so that
`mix format` adds none. A call with no argument, such as `pause()`, `spacer()` and `toc()`,
is the exception. Elixir reads a bare `pause` as a variable, and the compile stops with an
error. Each step
number is 1 or more, and a range
goes up with a step of 1.

Two forms need data that a term cannot hold. A `from:` item needs the maximum step number
of the slide, and `:next` needs the counter of the slide. Therefore
`Expresso.Overlay.new/1` puts each form into an `Expresso.Overlay` struct, and the
transformer resolves the struct later. The struct holds one pair for each item, the first
step and the last step. In a pair, `:next` stands for the counter and `:max` stands for
the maximum step number.

### Slide counter

Each slide has a counter. The counter starts at 1.

Two constructions change the counter:

- The `pause` entity increments the counter.
- A `:next` in a specification takes the current value of the counter. Then the `:next`
  increments the counter.

This rule lets an element move in the slide without a change to a number. It also lets an
element take two steps. The `at` option takes the first step, and an `on` entity in the
same element takes the second step.

The counter walk never gives step 0. A slide can still have a step 0 in front of step 1.
See "Step 0".

### Step 0

A slide has a **step 0** when a child of `reveal`, or an element that gets its step from
`auto_reveal`, takes step 1. The slide then opens at step 0. At step 0, each element with
no steps shows, such as the heading, a text box with no `at` option, the header of a table
and the axes of a chart. No child of `reveal` shows. The first child shows at step 1, after
one press of the key for the next step. No step number changes.

These rules apply:

- An `at` option that the author wrote gives no step 0. A slide that starts with `at :next`
  or `at from: :next` on its first element starts at step 1.
- A `pause` in front of the first child of `reveal` gives that child step 2, so the slide
  has no step 0.
- A step that shows no child gives no step 0. The groups of the `highlight` option, the
  frames of a chart or of a tree, the step of `whole_first`, and the steps of `rewrite`
  and of `reduce` change an element that is already on the slide.
- No specification can name step 0. `at 0` is an error, as before. An element that must be
  on the slide from step 0 has no `at` option. `at from: 1` does not show at step 0.
- The `steps` option of a slide is the maximum step number, as before.
- The handout view, a print and the exports have no page for step 0. See "Accessibility".

The option `reveal_with_slide` removes step 0. See "`reveal_with_slide` option".
`docs/reveal-first-step.md` holds the design and the twelve decisions.

### `reveal_with_slide` option

`reveal_with_slide` is a boolean option of the deck and of the `slide` entity. The default
value of the deck is `false`. A slide with no option takes the option of the deck, and an
option of the slide replaces it.

With the value `true`, a slide has no step 0. The first child of `reveal` shows together
with the slide, and each step is the same as it was before step 0 existed. The rule for a
`reveal` element under `auto_reveal`, in "`auto_reveal` option", does not apply either.

### An element without an `at` option

An element without an `at` option shows at each step of the slide. The renderer writes no
`data-on` attribute for such an element. The `auto_reveal` option of the slide changes
this rule for an element at the level of the slide. See "The auto_reveal option".

Therefore a `pause` entity alone reveals no element. A `pause` changes the counter only. An
element must contain a `:next` to read the new value of the counter. This behavior is different
from `\pause` in Beamer, which reveals the content after it.

This explicit rule is the default. An author who wants the behavior of Beamer writes
`at from: :next` on each element, or gives the slide the `auto_reveal` option.

```elixir
slide "pipeline" do
  text_box do
    at from: :next
    on :next, state: :alert

    text_area do
      text "This box appears at one step. It becomes prominent at the next step."
    end
  end

  pause()

  text_box do
    at 3

    text_area do
      text "This box uses an absolute step number."
    end
  end
end
```

### `auto_reveal` option

`auto_reveal` is a boolean option of the `slide` entity, and its default value is `false`.
With the value `true`, the transformer gives `at [from: :next]` to each element at the
level of the slide that has no `at` option. The elements of the slide then show one after
the other, which is the behavior of Beamer. The option does not change a `footnote` or a
`spacer`, because neither element has visible content of its own on the slide. Without
this exception, a `spacer` takes a step at which the presenter sees no change.

```elixir
slide "steps" do
  auto_reveal true

  text_box do
    text_area do
      text "This box shows at step 1."
    end
  end

  text_box do
    text_area do
      text "This box shows at step 2."
    end
  end
end
```

The option changes an element at the level of the slide only. A nested element keeps
`nil`, and it shows at each step at which its parent shows. Therefore a `text_box` and its
`text_area` elements show as one unit.

An earlier version of this document said "each element without an `at` option", with no
level. That rule is not correct, and this document gives the evidence:

- A nested element under a parent with a closed absolute `at`, such as `at 3`, shows from
  step 3 to the last step of the slide. A second nested element shows from step 4. The
  verifier then reports a step after step 3, for a deck that the author wrote correctly.
- Where each parent is also implicit, there is no error, but each container costs one step.
  A slide with one `text_box` and one `text_area` becomes a slide of two steps. The box
  then shows with no text in it at the first step.

An author who wants a reveal inside one `text_box` writes `at from: :next` on each
`text_area` of that box. The option and the explicit specification work together.

These rules apply with the option:

- An element at the level of the slide that has an `at` option keeps it. An absolute step
  number and the implicit sequence share one step space, and they can name the same step.
- A `pause` gives one step and reveals no element. It puts one step between two elements.
- A `reveal` element at the level of the slide takes no step of its own. It shows together
  with the first thing inside it that takes a step, which is usually its first child. Take
  a `text_box` and a `list` with `reveal true` and two items. The slide has the steps 0 to
  3. The box shows at step 1. The list and its first item show at step 2. The second item
  shows at step 3. When nothing inside the element takes a step, such as in a list with
  no item, the element takes its own step.
- An `on` entity reads the counter after the `at` option of the same element. Therefore
  `on :next` gives the step after the element shows.
- A nested element with an explicit `at` can name a step at which its parent does not show.
  The verifier reports this, and the message names the two elements.
- The maximum step number is the counter value of the last element, and the `steps` option
  of the slide can make it larger. A `steps` option that is smaller gives an error from the
  transformer.

### `reveal` option

`reveal` is a boolean option of an element that holds children of one kind, such as a
`list` of items or a `table` of rows. Its default value is `false`. With the value `true`,
the transformer gives `at [from: :next]` to each child that has no `at` option, and the
children then show one after the other. The option does the work of `auto_reveal` one
level down, and the two options work together.

```elixir
slide "points" do
  list do
    reveal true
    item "This item shows at step 1."
    item "This item shows at step 2."
    item "This item shows at step 3."
  end
end
```

These rules apply with the option:

- A child with an `at` option keeps it, and a child with an `on` entity reads the counter
  as each element does.
- An element with a `header` option, such as a table, keeps its first child without a
  specification. The header then shows with the element.
- An element without an `at` option shows at each step of its parent. Its children read
  the same counter as the element. Therefore an element after it continues the sequence.
- An element with a relative `at` option, such as `at from: :next`, reads the counter
  first, and its children come after it. The element then shows with no child at its first
  step.
- An element with an absolute `at` option, such as `at from: 3`, gives its children a
  counter that starts at its own first step. The counter of the slide does not change.
  Therefore no child gets a step at which the element does not show, which is the error
  of `auto_reveal` under a parent with an absolute specification. This rule applies to
  each element with an absolute `at` option, also without `reveal`. The descendants of
  the children read the same counter. Thus a `list` with `reveal true` and no `at`
  option inside a `text_box` with `at from: 3` shows its first item at step 3.
- A closed absolute specification, such as `at 3`, shows the element at one step only.
  The second child then gets the step 4, and the verifier reports it. Write `at from: 3`
  for an element that reveals its children.
- A `code` element takes a list in the option, such as `reveal [1..3, 4..8]`. Each item
  is a group of lines, and each group is one child with `at [from: :next]`. A line that
  is in no group shows at each step. The rules above apply to the groups. A line number
  that the element does not show gives an error from
  `Expresso.Element.Code.build/1`, because such a group shows nothing.

### `dim` option

A `list`, a `table`, a `code` element, a `chart` or a `toc` also takes `dim true`. Each child then gets the
state `dim` from the first step of a later child. The earlier items stay on the slide, and
the newest item has the attention of the audience.

```elixir
list do
  reveal true
  dim true
  item "This item dims at step 2."
  item "This item dims at step 3."
  item "This item does not dim."
end
```

These rules apply with the option:

- A later child is a child with a first step that is more than the first step of the
  child. The state starts at the smallest such step.
- The state applies only at the steps of the child. A child that does not show at that
  step does not dim.
- A child without steps, such as the header of a table, does not dim, and it is not a
  later child.
- The transformer adds one `on` entity with the state to the child, after the `on`
  entities of the child. The renderer then writes it as it writes each `on` entity.

The option does not need `reveal`. It reads the steps of the children, and a child with an
`at` option has steps too.

## A part of a text

A tag in the text of a text area or of an item takes the attribute `at`, such as
`<span at="2-">42</span>`. The part of the text in the tag then has its own steps.
`Expresso.Overlay.Inline` makes a child of the text element for each part, so each rule of
this document applies to a part as it applies to an element. `docs/inline-steps.md` gives
the design and its decisions.

## Per-step state

The `on` entity gives a state to an element for a set of steps. The `on` entity accepts
the same specification forms as the `at` option.

The `on` entity can change two things only:

- `state` names a state of the theme. The compiler maps the state `alert` to the custom
  property `--alert`, and it sets the property to `1` on those steps. The theme of this
  project has the states `alert`, `dim` and `highlight`. The `highlight` option of a code
  element gives the state `highlight` to the lines in focus.
- `set` writes custom properties. The compiler maps the key `x` to the property `--x`.
  The theme of this project reads the keys `x`, `y`, `scale`, `rotate`, `opacity` and
  `color`.

The `move_to` option of an `on` entity in a part of a diagram is not a third kind of
change. The render replaces it with `x` and `y` in `set`, so the contract stays the same.

```elixir
text_box do
  at from: 2
  on 3, state: :alert
  on [from: 4], set: [x: "400px", y: "100px"]

  text_area do
    text "..."
  end
end
```

Both options write a custom property. A `state` is a `set` of one property with the value
`1`. The option has its own name because a state is the usual case.

### Why the on entity does not apply a class

An earlier version of this design gave the `on` entity a `class` option. CSS cannot add a
class name to an element. A selector matches an element, and the rule then sets
properties. No CSS construction copies the declarations of a class into a different rule.
Therefore a generated rule cannot apply `.alert` at step 3. No browser at the floor of
this design has a construction for it. The floor is July 2024, and the section "Custom
properties" defines it. The decision "How does the `on` entity apply a state?" gives the
evidence.

### `state` option

The compiler registers each state as a number:

```css
@property --alert {
  syntax: "<number>";
  inherits: false;
  initial-value: 0;
}

section[data-step="3"] [data-el="s2-e1"] {
  --alert: 1;
}
```

The theme owns the appearance of the state. It reads the number in the base rule of the
element. The renderer does not know the values of the theme:

```css
.text-box {
  outline-width: calc(var(--alert) * 2px);
  background: color-mix(in srgb, var(--alert-bg) calc(var(--alert) * 100%), transparent);
  transition: outline-width var(--dur), background var(--dur);
}
```

A registered number can interpolate, but it changes smoothly only when a transition holds
it. Without a transition, the state changes at once at the start of the step. Therefore
the theme writes a transition for the state, or for each property that reads the state, as
the example does. The rules `[data-el]` and `[data-on][data-el]` hold the transitions of
`--dimmed` and `--highlight`, and the rules of a chart series also hold `--chart-dim`.

A rule that writes its own list of transitions replaces the list of each rule with a lower
specificity, or of an earlier rule with the same specificity. Thus such a rule must hold
each entry of the list that it replaces.

A value that CSS cannot multiply takes the space toggle. The theme writes `--alert-on: ;`
for the state, and `var(--alert-on) #fee` for the value. This form does not interpolate,
but it works in each browser with custom properties.

The `set` option does not have this problem. A generated rule writes a custom property
directly, and the property has a value at the step that the rule selects.

### Why the set is small

The `on` entity cannot change the text, the child elements or the element type. A change
of this kind needs a second render of the element. A second render puts a second element
into the document. The transition then stops, because CSS cannot calculate intermediate
values between two different elements. The templates must also read the step index, and
this makes each template more complex.

The values stay open, but the mechanism stays closed. The DSL does not contain a list of
permitted keys for `set`. The theme owns the custom properties, and
`Expresso.Overlay.PropertyVerifier` gives a warning for a key that the theme does not use.
`assets/style.css` is the one theme of this project, and a deck from the DSL cannot
replace it.

### Content that changes

Use two sibling elements with separate specifications. This construction is equivalent to
`\only<1>{}` and `\only<2>{}` in Beamer.

```elixir
text_box do
  at 1

  text_area do
    text "before"
  end
end

text_box do
  at 2

  text_area do
    text "after"
  end
end
```

For a smooth change between the two elements, give the same `view_transition_name` to
both elements. Then put the change of the step index in `document.startViewTransition`.
The browser calculates the intermediate positions and sizes.

A view transition name must be unique between the elements that the browser renders.
Therefore the theme must hide the inactive element with `display: none`. The value
`opacity: 0` is not sufficient.

The two hide mechanisms are different, and one element cannot use both. An element that
fades must stay in the layout, and the theme must hide it with `opacity: 0`. An element
with a view transition name must leave the layout, and the theme must hide it with
`display: none`. The theme selects one mechanism for each element.

## Compilation

### Transformer

The transformer runs one time for each slide. It does these operations:

1. Give `at [from: :next]` to each element at the level of the slide that has no `at`
   option, when the slide has the `auto_reveal` option. Mark this specification as
   implicit, and mark the specification that the `reveal` option writes in the same way.
2. Read the elements of the slide in document order.
3. Increment the counter at each `pause` entity, and after the `on` entities of a code
   element with `whole_first`.
4. Replace each `:next` with the current value of the counter, and increment the counter.
5. Expand each specification into an explicit list of step numbers.
6. Write the maximum step number into `slide.metadata`.
7. Remove each `pause` entity from the elements of the slide.

The counter starts at 1 and the walk does not change. When a marked specification takes
step 1, step 6 also writes `first_step: 0` into `slide.metadata`, and the slide has a
step 0. Step 4 gives a `reveal` element with a marked specification the counter value, and
no step of its own. The expansion then clears each mark. The option `reveal_with_slide`
turns off both rules.

Step 1 runs before the counter walk, because the implicit specification takes a value from
the counter. It also fixes the maximum step number of the slide.

An open specification, such as `[from: 2]`, needs the maximum step number of the slide.
Therefore the transformer expands the open specifications after step 5 finds that number.

In step 3, `whole_first` gives a code element with `highlight` one step with no group in
focus. The step is the same as a `pause` in front of the element, but it stays with the
element when the element moves in the deck. `Expresso.Element.Code.lead/1` gives the
number of the steps.

A lead step is also the step at which the element shows, when the element has a relative
`at` option, such as `at from: :next`, or gets one from `auto_reveal`. The transformer then
adds no second step before the first group, so no step of the slide is empty. A chart or a
tree takes the same rule. An absolute option, such as `at from: 2`, already works in this
way.

Step 7 is necessary because the renderer renders each element of a slide. A `pause`
entity holds no content, and it has no render function. The transformer removes the
entity after the entity gives its value to the counter.

Inside one element, the transformer reads the `at` option first, then each `on` entity in
document order, then each child element. Step 4 writes the list of step numbers into the
`steps` field of the element or of the `on` entity. An element without an `at` option
keeps `nil` in that field, and it shows at each step of its parent. Step 1 gives an `at`
option to an element at the level of the slide when the slide has the `auto_reveal`
option.

`Expresso.Overlay.Expand.slide/1` does the seven operations on one `Expresso.Slide` struct,
and it is a pure function. `Expresso.Overlay.Transformer` calls it for each slide of the
DSL state. When the expansion gives an error, the transformer makes a
`Spark.Error.DslError` with the path of the slide.

### Verifier

The verifier gives an error for these conditions:

- A specification refers to a step number that is more than the maximum step number. The
  maximum is the `steps` option of the slide when the slide declares it.
- A specification contains a step number that is less than 1.
- An `on` entity has a specification that no step of the `at` option contains.
- A `pause` entity is inside a container element.
- An `on` entity with `move_to` is not in a part of a diagram, or it also sets `x` or `y`.
- A child element has a step that its nearest ancestor with steps does not contain. An
  element without an `at` option shows at each step of its parent, so it does not limit
  its children. The same rule applies to an `on` entity of an element without an `at`
  option.
- A frame of a chart starts at a step that the chart does not contain. The last frame can
  show after the last step of the chart, so the condition reads only the first step.

The first condition needs a maximum step number that comes from a different source than
the specifications. If each slide calculates its own maximum from its specifications, an
absolute step number always raises the maximum, and the condition is unreachable. The
`steps` option of the slide is that source. See the decisions.

The transformer reports the first condition, because the expansion of an open
specification needs the maximum. `Expresso.Overlay.Check.slide/1` reports the other
conditions on one expanded `Expresso.Slide` struct, and it is a pure function.
`Expresso.Overlay.Verifier` calls it for each slide. The DSL accepts a `pause` inside an
element, because the macros of the slide stay in scope in each nested block, and the check
refuses it. `Expresso.Overlay.new/1` does not accept a step below 1, so the check of that
condition applies to a slide that a script builds.

Spark runs a verifier in an `@after_verify` callback of the module, and it reports an
error from that callback as a compile warning. The module then compiles. Therefore
`Expresso.VerifierTransformer` runs `Expresso.Overlay.Verifier` after the other
transformers. Spark raises an error from a transformer at compile time, and the compile
stops. A test catches the error with `assert_raise/2`.

### Warnings of the properties

The verifier of the steps gives an error only. `Expresso.Overlay.PropertyVerifier` is a
second verifier, and it gives a warning for four conditions of a custom property:

- The `state` option, or a key of the `set` option, names a property that the theme does
  not use. The renderer writes the property, and no rule of the theme reads it. Therefore
  the value has no effect. This condition catches a key with a spelling mistake, and it
  catches a key that no theme reads.
- The `state` option names a property that the theme gives a value of a type that is not
  a number. The state `dur` is an example, because the theme gives `--dur` the value
  `300ms`. Each transition of the deck then takes no time.
- The `state` option names a property that the CSS of the deck registers with a different
  syntax than a number.
- A key of the `set` option names a registered property, and the value does not agree
  with the syntax of the registration. `set: [x: 400]` is an example, because the theme
  registers `--x` as a length. The browser ignores the value, and the element does not
  move.

The compiler registers each state as a number with the initial value 0. A registration
replaces the registration of the theme, and it makes a value of a different type invalid.
The theme then loses the property. A value that is a number, such as `--alert: 0`, stays
valid, and it gets no warning.

#### Rule for a property that the theme registers

The theme registers some custom properties with an `@property` rule. Each rule gives a
syntax and an initial value. The value of a state or of a `set` key must agree with that
rule:

- A state must not take the name of a property that the theme registers.
  `Expresso.Overlay.Verifier` gives an error for such a state, and the compile stops. The
  registration of the state replaces the registration of the theme on each slide, so the
  initial value of the theme changes to 0. The state `scale` thus gives each element of
  the deck the size 0 × 0, and the state `opacity` hides each element.
- The value of a `set` key must agree with the syntax of the registration. A `<length>`
  needs a unit of length, such as `"400px"`, or the value 0. An `<angle>` needs a unit of
  angle, such as `"45deg"`. A `<number>` needs a plain number, such as `1.5`. The
  verifier gives a warning for a different value.

A value with a CSS function, such as `var()` or `calc()`, and a CSS-wide keyword, such as
`inherit`, get no warning. The browser calculates such a value, and the compiler cannot
easily read it. The compiler does not add a unit to a plain number, so the value stays the
value that the user wrote. The warning names the unit.

The state is an error and the value is a warning, for two reasons. A state with a
registered name breaks each slide of the deck. A value of the wrong type changes one
element only, and the compiler cannot read each value that the browser accepts.
`Expresso.Overlay.Properties.registered_state/2` makes the error for one slide, and it
reads the registrations of the theme. A registration of the CSS of the deck gives the
warning of the third condition above.

`Expresso.Theme` reads `assets/style.css` at compile time, and it gives the names of the
theme. A name after two hyphens is a name that the theme uses. CSS holds a custom property
name in that one form, in an `@property` rule, in a declaration and in a `var()` function.
Therefore a property that the theme reads with a fallback, such as `var(--alert, 0)`, is a
name that the theme uses.

The test is the name, and not the `@property` rule. The theme uses `--dur` and `--ease`
and registers neither. A test on the `@property` rule alone gives a warning for a correct
deck.

`Expresso.Overlay.Properties.slide/1` makes the messages for one slide, and it is a pure
function. Each message holds the path of the slide, and Spark gives it the line of the
`on` entity.

A warning is not an error. The deck compiles, and the renderer writes the property. Elixir
reports the warning of a verifier as a compile warning. Therefore
`mix compile --warnings-as-errors` fails for a deck module in `lib/` with such a property.
Spark gives the same result for an error of a verifier, so a different severity gives no
more leniency. Only a transformer can stop a compile.

A false warning is rare, and it is not a fault. The renderer always writes
`assets/style.css`, and a deck from the DSL cannot select a template. The text of a text
area goes into the document as raw HTML, so a deck can write a `style` element in that
text. `Expresso.Theme` does not read the text of a deck, and a property of such a style
element then gets a warning. The deck still compiles, and a script that `mix expresso`
reads is correct. A deck module inside a project that runs
`mix compile --warnings-as-errors` fails, and that project must move the CSS into the
theme. A later version that gives a deck its own theme must also give the verifier the
names of that theme.

### Warning of the size of a slide

`Expresso.Overlay.SizeVerifier` gives a warning for a slide that takes more than 50 steps.
`Expresso.Overlay.Size.slide/1` makes the message for one slide, and it is a pure
function.

The renderer writes one rule for each step of the deck, and one handout page for each step
of each slide. Therefore a step number with a mistake, such as `at 1000` for `at 10`, makes
a document of a thousand pages. The measurement of that deck gives 878 kilobytes.

The warning applies to a slide with no `steps` option only. That option is a statement of
the author, so a slide with `steps 200` gives no warning. An author who wants many steps
gives the slide that option.

### Type

Use `{:custom, Expresso.Overlay, :new, []}` for the type of the `at` option. This
type accepts each form of the table, and it puts the form into the struct. Spark reports
an error for a different term, with the name of the entity and the option, and the
message lists the accepted forms.

Put the `at` option into one shared schema. Merge that schema into the schema of each
element entity.

## CSS contract

The renderer writes these attributes:

- Each `section` element gets a `data-step` attribute. The value is the current step
  number.
- Each element with an overlay gets a `data-on` attribute. The value is a list of step
  numbers with a space between each number.
- Each `section` element gets a `data-max-step` attribute. The value is the maximum step
  number of the slide.
- Each element with an `on` entity gets a `data-el` attribute. The value is unique in the
  document.
- Each element with an overlay and an effect that is not a fade gets a `data-effect`
  attribute, such as `data-effect="fly-up"`. The section "Effects" gives the rules.

The list of the steps also gives the maximum step number of each slide, and the JavaScript
code reads the list. The attribute stays for the style sheet of a theme and for the tests.
The section "List of the steps" of `docs/architecture.md` gives the list.

A rule for step 3 looks like this:

```css
section[data-step="3"] [data-on~="3"] {
  opacity: 1;
  visibility: visible;
  transition-delay: 0s;
  --shown: 1;
  animation-name: var(--enter-animation);
}
```

The `~=` operator matches a complete word in a list. Therefore the value `13` does not
match the selector `[data-on~="3"]`. The renderer writes one rule for each step number to
the maximum step number of the deck.

The base rule must hide each element with an overlay. If the base rule does not hide the
element, each element is visible before its first step.

```css
[data-on] {
  opacity: 0;
}
```

For an overlay, the JavaScript code writes the `data-step` attribute. It does no other
operation.

`Expresso.Overlay.Render` writes this contract. `identify/1` gives each element with an
`on` entity, and each chart that moves, its `data-el` value, in the `el` field of the
struct. `attributes/1` makes the overlay attributes of one element: `data-on`,
`data-effect`, `data-el`, `data-speed`, `data-easing` and `data-morph-key`, and the render function of the element puts them on its
root tag. `style/1` makes the generated style block. The base rule and the registration
of `--x`, `--y`, `--scale`, `--rotate` and `--opacity` are in `assets/style.css`, because
the theme owns them. The base rule also sets `visibility: hidden`, and the reveal rule sets
`visibility: visible`, so a hidden element is not in the accessibility tree.

The rule of the theme that reads the properties applies to each type of element, to a
table row and to a diagram part.

A diagram part with an `on` entity, or with an effect that moves or grows it, goes into a
wrapper, a `g` element with the class `diagram-part`. The theme cannot put its `transform`
on the element of the file, because the property replaces a `transform` attribute of the
file, and the part then moves. The wrapper has no such attribute. It also uses its own box
and its center for a turn and a change of size, and not the origin of the SVG. A `g` element
is valid only in an `svg`, a `g` or an `a` element, so a part in a different parent, such as
a `tspan`, keeps no wrapper. That part can fade, dim and change its color, and it cannot
move.

A length in a diagram is in the units of the file, and the diagram usually shows larger
than the file. Therefore the outline of a part is 2 units wide, at 2 units from the part.
The SVG of a diagram shows its content outside its box, so a part that moves or turns
does not lose an edge.

The transition of `visibility` has a delay of the duration of the fade, so an element stays
visible until the end of its fade out. The reveal rule sets each delay to zero, so the
element is visible from the start of its fade in. Only an element with `data-on` has this
transition. A child of such an element gets `visibility` from its parent. Before 2026-09-26,
the rule of each element, such as `.text-area`, also had the delayed transition. The child
then stayed hidden until the end of the fade in of its parent, and the element showed at
once after the fade.

### Identity of an element

The `data-on` attribute is not sufficient for the `on` entity. Two elements can show at
the same step and can hold different values. A selector on `data-on` alone applies both
values to both elements.

Therefore the renderer gives a `data-el` attribute to each element with an `on` entity, and
to each chart that moves.
The value is unique in the document. The renderer makes the value from the number of the
slide and the position of the element in the tree. Therefore the value is stable between
two renders of the same deck. A rule for one `on` entity uses this attribute:

```css
section[data-step="4"] [data-el="s2-e1"] {
  --x: 400px;
}
```

The renderer writes the rules for the `on` entities in document order. Two rules with the
same specificity can set the same property. CSS then applies the last rule, and document
order gives a stable result.

The renderer writes one rule for each `on` entity, with one selector for each step of the
entity. The rule sets `--<state>: 1` for the `state` option and `--<key>: <value>` for
each pair of the `set` option. The renderer escapes `<` in a value, so a value cannot
close the `style` element. The theme reads a state with a fallback, such as
`var(--alert, 0)`, because a deck without that state registers no property for it.

### Nested elements

An element can contain a different element, and both elements can have an `at` option. The
rule is that an element shows only when the element and each of its ancestors show.

The base rule gives this result without more work. A parent with `opacity: 0` hides its
children, and a parent with `display: none` removes them from the layout.

A child with a step that its parent does not contain is a defect. The verifier must give an
error for this condition. An element without an `at` option has no steps of its own, so the
verifier compares the child with the nearest ancestor that has steps.

### Custom properties

The browser holds an unregistered custom property as a text value. The browser cannot
calculate intermediate values for a text value, and the transition is abrupt. Therefore
the theme must register each custom property that it animates, with the `@property`
at-rule and a `syntax` descriptor. A property that the theme reads with no transition,
such as `--dur`, needs no registration. See "Warnings of the properties".

```css
@property --x {
  syntax: "<length>";
  inherits: false;
  initial-value: 0px;
}

section[data-step="4"] [data-el="s2-e1"] {
  --x: 400px;
}
```

The element reads the property in a base rule:

```css
.text-box {
  transform: translate(var(--x), var(--y));
  transition: transform var(--dur) var(--ease);
}
```

The theme does not register `--color`. A registration needs an initial value, and no
color value means "the color of the parent". The theme reads `var(--color, inherit)`, and
the transition is on `color`, which CSS calculates as a color. Only an element with an `on`
entity has this rule and this transition. A child with its own transition of an inherited
property starts a new transition at each frame of its parent, and it arrives late.

`--opacity` changes `filter: opacity(...)`, and not `opacity`. The
reveal rule of a step sets `opacity: 1`, and that rule has a higher specificity than the
rule of the theme. The filter multiplies the two values, so the fade of `at` works as
before. The state `dim` changes the colors of the text, and not the filter:
`docs/dim-state.md` gives the design. An image, an SVG file, an embed and a video still
dim with `filter: opacity(...)` and `--dim-opacity`, because the theme does not know their
colors. A series of a chart fades its marks to `--chart-dim-opacity`, and its texts take
the dimmed color of the text. `docs/reference/chart-element.md` gives the rules.

The `@property` at-rule became available in all major browsers in July 2024. Chrome 85,
Safari 16.4 and Firefox 128 support it. The floor of this design is that date, and not
the Chrome version. A construction that each engine gave before July 2024 is inside the
floor. `color-mix()` is an example: Chrome 111, Safari 16.2 and Firefox 113 support it.

### Effects

The `effect` option gives the way in which an element shows and hides at the steps of
its `at` option. The values are `:fade`, `:grow`, `:fly_up`, `:fly_down`, `:fly_left`,
`:fly_right`, `:wipe` and `:blur`, and `:fade` is the default. An element, a slide and the
deck take the option. `Expresso.Overlay.Render.identify/1` gives each element the nearest
value: its own value, then the value of the nearest parent, then the slide, then the deck.
Therefore a list with `reveal true` and an effect gives the effect to each item.

The renderer writes the effect as the `data-effect` attribute, with hyphens, as the
values of the theme have. The reveal rule of a step also sets `--shown: 1`, and a hidden
element keeps the initial value 0. The theme registers `--shown`, so the renderer does
not register it. An effect then needs no rule for each step:

```css
[data-effect="grow"] {
  --enter-scale: 0.8;
}

.text-box {
  transform: scale(
    calc(var(--scale) * (1 - (1 - var(--shown)) * (1 - var(--enter-scale))))
  );
}
```

A hidden element with `grow` has 80% of its size, and a shown element has its size. The
transition of `transform` runs between the two values in each direction. Therefore the
exit of an element is its effect in the other direction, and a step back looks like a
rewind. The effect `fly_up` and the other flights move the element by 1rem with
`--enter-x` and `--enter-y`, and `blur` gives a blur of 0.2rem with `--enter-blur`. Each
of these also fades.

The properties `--enter-x`, `--enter-y`, `--enter-scale` and `--enter-blur` do not inherit.
A child of an element with an effect has no step of its own, and its `--shown` is 0. A
child that inherits `--enter-scale` then keeps 80% of its size at each step.

The effect `wipe` does not fade. The theme sets `opacity: 1` for it, and a clip opens the
element from left to right. `visibility` hides the element when the clip is closed. The
clip is 1rem larger than the element on each side, so it does not cut the outline of
`alert` or the marker of an item.

The effect `type` does not fade. `Expresso.Overlay.Typewriter` puts each character of the
element into its own `span` in the present view, and the theme moves the registered
property `--type` from 0 to 1 when the element shows. A character shows when the property
passes its position. The change has no time when the element hides, and after a step
back, for which the presenter script writes `data-back` on the slide.
`docs/typewriter-effect.md` gives the design and its decisions.

An effect can also play `@keyframes`. The reveal rule sets `animation-name` to
`--enter-animation`, and the base rule of a hidden element sets it to `--exit-animation`.
The change of the name starts the animation. The theme registers both properties as
`none | <custom-ident>` with the initial value `none`, so they do not inherit, and the
theme gives no keyframes.

The `css` option of the deck gives more effects. `Expresso.Overlay.EffectVerifier` reads
the style sheet with `Expresso.Css.scan/1`, and a rule for `[data-effect="bounce"]` makes
the effect `:bounce` valid. An effect without a rule in the theme or in the style sheet is
an error at compile time. `Expresso.Overlay.PropertyVerifier` joins the names of the style
sheet to the names of the theme in the same way, so a state that the style sheet reads
gives no warning.

A diagram part with an effect that moves or grows it goes into the wrapper that the
section "CSS contract" describes. The lines of a code element take the effect of the
element.

### Duration and easing

The theme gives each animation the time `--dur` and the easing `--ease`, 300 ms and
`ease-in-out`. The `on` entity does not set them. The `speed` and `easing` options set
them for an element, a slide or the deck, and an element uses the nearest value, as for
`effect`.

The renderer writes the values on each element that has steps or an identity, such as
`data-speed="slow"` and `data-easing="spring"`. The theme gives the presets:

```css
[data-speed="slow"] {
  --speed: 600ms;
}

[data-speed] {
  --dur: calc(var(--speed) * var(--motion));
}
```

A speed in milliseconds has no preset. The generated style block holds one rule for each
such speed of the deck, such as `[data-speed="450"] { --speed: 450ms; }`. `--dur` and
`--ease` inherit, so a child animates with the values of its parent.

`--motion` is 1, and it is 0 for a reader who asks for reduced motion and on paper. An
element with a speed then has no animation, as an element without one. The options do not
change `--transition-dur`, the time of the transition between slides.

## Accessibility

The design needs these constructions:

- A `prefers-reduced-motion` block that sets each duration to zero. `assets/style.css`
  has this block, and it sets `--dur` and `--motion` to zero.
- A handout view for a screen reader and for a printer. The renderer and `assets/style.css`
  give this view.

The handout view is not a simple override of the base rule. An override that shows each
element at the same time puts the elements of all the steps on one page. An element that
moves with `set` then holds one position only, and the page loses the sequence.

Therefore the handout view is a second render. The renderer writes one `section` with the
class `handout-page` for each step of each slide, and it puts `data-step` on that
`section`. The generated rules of the overlays then apply to the page with no addition,
because each rule starts with `section[data-step="<step>"]`. A page shows the state of
its own step only. This second render is safe, because the handout view needs no
transition.

The two views go into the same document. `assets/style.css` hides the handout view, and
two constructions show it:

- A `@media print` block. It hides the present view and shows the handout view. A printer
  gets one page for each step. The block gives the page a landscape orientation and a
  smaller base font size, and it gives each page the full height of the paper. Therefore
  a page keeps the proportions of a slide, with the header at the top and the footer at
  the bottom.
- The attribute `data-view` on the `body`. The presenter writes `handout` into it for the
  key `p`. A screen reader then reads each page of the view.

The `handout` option of a slide selects the steps that get a page, with the forms of an
absolute specification, such as `3`, `2..4` or `[2, 5]`. It also takes `:all`, `:last`
and a list with `:last`, such as `[2, :last]`. A `:next` is an error, because no counter
runs for this option. A step that the slide does not have is an error, and the option
does not change the maximum step. The renderer marks each other page with `data-omit`, and
the style sheet hides it in the handout view and on paper. `Expresso.Handout` gives the
rules. The key `a` of the handout view shows each page again, for a print of every step.

A slide with a step 0 has a page for step 0 in the document, because the speaker view reads
the notes and the name of a step from the page of that step. The renderer gives that page
the value `hidden` in `data-omit`. The handout view and a print never show it, and the key
`a` does not show it. `--pdf-steps all` and `--png-steps all` also leave it out.

A `data-el` value is unique in one view. The handout view holds the same value as the
present view. A rule keeps its correct element, because the `data-step` of the `section`
selects one page. A `section` of the handout view does not get the class
`slide` or an identifier, because the script finds a slide of the present view by its
identifier `slide-<number>`.

The `aria-hidden` attribute is not part of this design. An attribute is not a CSS
property, and CSS cannot write it. Only JavaScript can write it, and the design gives
JavaScript one operation only. A theme that hides an element with `display: none` removes
the element from the accessibility tree, and the attribute is not necessary. A theme that
hides an element with `opacity: 0` keeps the element in the accessibility tree. Such a
theme must also set `visibility: hidden` after the transition.

## Changes to the current code

This section lists the work that this design made necessary. Each item is done, and the
section "Progress" gives the date of each.

### Extension

`Expresso.Extension` lists `Expresso.Overlay.Transformer` and
`Expresso.VerifierTransformer` in its `transformers` option. The second transformer runs
`Expresso.Overlay.Verifier`. It imports nothing, because a
specification is a term.

The extension contains a `pause` entity and an `on` entity. The `pause` entity has a
struct target, because Spark builds a struct for each entity.

The `slide` entity takes an optional name as its first argument. Therefore the examples in
this document, which write `slide "pipeline" do`, are correct.

### Slide metadata

The transformer writes the maximum step number into `slide.metadata.max_step`. The `slide`
entity has no `metadata` option, and the struct default is `nil`. The transformer accepts
`nil`, and it writes a map. `Expresso.parse/1` then puts the heading and the slide number
into that map.

### Elements

Each element struct has an `at` field, an `on` field, a `steps` field and an `el` field.
The `at` field and the `on` field hold the specifications. The transformer writes the
step numbers into the `steps` field, and `Expresso.Overlay.Render.identify/1` writes the
`data-el` value into the `el` field. An `on` entity has the first three fields.

`Expresso.Template.render_elements/1` reads the assigns of each element with
`module.get_assigns/1`. It then calls `module.render/1`. `get_assigns/1` puts the result
of `Expresso.Overlay.Render.attributes/1` under the key `overlay`, and `render/1` puts
the list on the root tag with `rest!: @overlay`. A custom element must do the same.

The attributes go on the root tag of the element. An element around the root tag breaks
the layout, because `.text-box` and `.text-area` are flex children.

A block element inside the root tag is different, and a text area needs one. The theme
makes `.text-area` a flex container. Therefore the render function puts the text in one
block element. `docs/architecture.md` gives the rule in the section "Elements".

### Renderer

`Expresso.Renderer` reads `assets/style.css` with `File.read!/1` at compile time. The step
rules depend on the deck, and the module attribute cannot hold them. Therefore the
renderer writes a fourth `style` element, after the fonts, the theme and the rules of the
code tokens, and before the style sheet of the `css` option. It holds the
result of `Expresso.Overlay.Render.style/1`.

The renderer writes `data-step` and `data-max-step` on each `section` element. The value
of `data-step` is the first step of the slide: 0 for a slide with a step 0, and 1 for each
other slide. A slide
that the overlay transformer did not expand has no `max_step` in its metadata, and its
maximum is 1. The DSL and `Expresso.Builder` expand each slide.

### JavaScript code

The presenter is in `assets/src/`. `state.ts` holds the index of the current step in the
list of the steps, which gives each step of each slide in sequence. `dom.ts` shows and
hides a slide with the inline `style.display` property, and it writes the step number into
the `data-step` attribute of the current `section`. Each rule below has a test in
`test/expresso/presenter/interpreter_test.exs`. `assets/test/interpreter.test.ts` runs
the same rules through the script.

The rules are:

- `Expresso.Steps` makes the list, and the renderer writes it into the document as JSON.
- `j` moves to the next step first. It moves to the first step of the next slide only
  after the last step.
- `k` moves to the previous step first. At the first step, it moves to the last step of
  the previous slide. The first step of a slide with a step 0 is step 0.
- `p` changes between the present view and the handout view. A projection writes the
  view into the `data-view` attribute of the `body`.

The section "Presenter" of `docs/architecture.md` gives the other keys. These keys
use the same two moves, or they go to the first step of a slide.

### Imperative API

`Expresso.Builder` makes a deck with functions in place of the DSL. `examples/demo.exs`
uses it. `Expresso.Builder.Generator` makes one function for each entity of
`Expresso.Extension`, from the definition of the entity. Each function takes the options
of the entity, and it validates them with the schema of the entity. `deck/2` then runs
the transformers and the verifiers of the extension. Therefore the two paths give the
same overlays, with the same checks and the same messages. The decision "Does the
imperative API keep parity with the DSL?" gives the reasons.

## Test plan

The code has each test below. The tests of `Expresso.Overlay` and of its modules
are in `test/expresso/overlay_*_test.exs`. The tests of the presenter are in
`assets/test/interpreter.test.ts` and `assets/test/state.test.ts`.

- Tests for `Expresso.Overlay`. Each row of the table in "Specification" is one test
  of `new/1`, and a different term gives an error. `resolve_next/2`, `max_step/1` and
  `steps/2` get a test for each rule of the counter and of an open range.
- Transformer tests. A slide with a `pause` and a `:next` gives the correct step number for each
  element. An open range expands to the maximum step number of the slide. The transformer
  removes each `pause` entity.
- Verifier tests. Each condition in the section "Verifier" gives an error.
- Render tests. A test parses the HTML with LazyHTML, a dependency of the `test`
  environment, and asserts the value of `data-step`, `data-max-step`, `data-on` and
  `data-el`.
- A CSS test. A test asserts that the generated style block contains one rule for each step
  number of the deck.

## Progress

- Slice 1, done on 2026-09-14: `Expresso.Overlay`, with `new/1`, `resolve_next/2`,
  `max_step/1` and `steps/2`, and its tests. No entity accepts the `at` option yet.
- Slice 2, done on 2026-09-14: the `at` option on each element, and the `on`, `pause`
  and `steps` entities. Each is in the DSL, and the structs hold the specifications. The
  renderer skips a `pause` until the transformer removes it, and it ignores `at` and `on`.
- Slice 3, done on 2026-09-14: `Expresso.Overlay.Expand` and `Expresso.Overlay.Check`,
  which are pure functions on a slide, and `Expresso.Overlay.Transformer` and
  `Expresso.Overlay.Verifier`, which run them for each deck module. Each element holds
  its step numbers in the `steps` field, and the slide metadata holds `max_step`. The
  renderer does not read either field yet.
- Slice 4, done on 2026-09-14: `Expresso.Overlay.Render`, the `el` field, the attributes
  on each `section` and on each element, the generated style block, and the base rules in
  `assets/style.css`. The presenter does not write `data-step` yet, so a browser shows
  step 1 of each slide.
- Slice 5, done on 2026-09-14: the step number in `assets/src/state.ts` and `dom.ts`,
  with a test for each rule, and a slide with overlays in `examples/dsl_deck.exs`.
- Slice 6, done on 2026-09-14: the handout view. The renderer writes one page for each
  step of each slide. A `@media print` block selects that view, and the key `p` changes
  between the two views.
- The warning of the size of a slide, done on 2026-09-18.
- The property warnings, done on 2026-09-17. `Expresso.Theme` reads the names of the
  theme, `Expresso.Overlay.Properties` makes the messages for one slide, and
  `Expresso.Overlay.PropertyVerifier` gives them to the compiler.
- The `auto_reveal` option, done on 2026-09-17. `Expresso.Overlay.Expand.slide/1` gives the
  implicit specification to each element at the level of the slide. The rule of this
  document changed at the same time, from each element to each element of the slide.
- The `reveal` option, done on 2026-09-20, with the `list` element, the `table` element
  and the `code` element. The same function gives
  the implicit specification to each child of the element, and it starts a local counter
  at the first step of an absolute `at` option.
- The `handout` option, done on 2026-09-24, for a slide and for the deck. The default
  keeps a page for each step.
- Step 0 and the option `reveal_with_slide`, done on 2026-11-27. `docs/reveal-first-step.md`
  gives the design and the result.

## Decisions

The maintainer decided each item below on 2026-09-13. The decisions are settled. A later
change needs a new decision, and this document then records it.

### Does `pause` operate on the elements after it, or on one level of the tree? (decided)

Each slide has one counter, and the transformer reads the tree in document order, depth
first. A `pause` increments the counter for each element after it, at each level of the
tree. An author reads the file from the top to the bottom, and a `:next` gives the next number
in that order. This is the behavior of `\pause` in Beamer. A counter for each level of the
tree can give the same step number to two elements in two subtrees. A slide has one
sequence of steps.

The first version permits a `pause` at the slide level only, and the verifier gives an
error for a `pause` inside a container element. The reason is the rule for nested
elements. A container at `[from: 5]` with a `pause` at counter 2 gives its later children
step 3. The verifier then rejects the children, because a child cannot show on a step
that its parent does not contain. The author wrote nothing wrong and gets an error. A
later version can permit a `pause` in a container. Such a version needs a rule, for
example "the first step of a container seeds the counter of its subtree". That rule needs
its own design.

### Can an `on` entity contain a specification that is outside the `at` option? (decided)

No. The verifier gives an error. A step that does not show the element cannot show a state
of the element. Such an `on` entity makes CSS rules that no step applies, and in practice
it is a slip after a change to the step numbers. The verifier already reads each step
range, and this condition is one more in the same list.

One use exists for a state outside the `at` option. An element at `2..4` with
`on 5, state: :slide_out` could leave in a different way from the default of the
theme. This use is rare, and a permissive rule lets the slip pass in silence. If a later
version needs this, add an explicit `leave` option. Do not loosen this rule.

### How does the `on` entity apply a state? (decided)

The maintainer decided this on 2026-09-13. The `on` entity does not apply a class. It
writes a custom property, `--<state>: 1`, and the theme owns the appearance. The section
"`state` option" gives the contract. For an overlay, the JavaScript code writes
`data-step` only.

The evidence is in `docs/research/overlay-class-report.md`, which answers the prompt in
`docs/research/overlay-class-prompt.md`. The findings that gave the decision:

- No construction of CSS applies a named class to an element on a condition, at the floor
  of this design. `@mixin` and `@apply` are in no browser, and they inline declarations
  that the author of the deck writes, not the declarations of the theme.
- `if()` with `style()` applies a value on the condition of a custom property of the
  same element. Chrome 137 has it. Firefox and Safari do not, as of September 2026. It
  is not usable at the floor.
- `@container style()` applies to descendants only, and it needs Safari 18 and Firefox
  151. It raises the floor by more than one year.
- reveal.js, impress.js, Slidev, Marp and Spectacle apply a state with a class toggle in
  JavaScript. None does it in CSS. The limit is a limit of CSS, not of this design.

The report ranks a custom-property contract first and a class toggle in the JavaScript
code second. Its example of the contract puts the colors of the theme into the generated
rule, and the design forbids this. The contract above corrects it. The generated rule
writes a number, and the theme maps the number to values.

The JavaScript code does not toggle a class. A class toggle is a known alternative for a
theme that must apply a class that it cannot express as custom properties. The report
gives its cost. The change to `data-step` and the change to the class list must be in one
synchronous function. The initial state must be in the HTML, or the page shows a flash
before the script runs.

### Is the specification a term or a text format? (decided)

The maintainer decided this on 2026-09-14. A specification is an Elixir term, and not a
text format. An earlier version of this design gave a `~o` sigil with a grammar in the
style of Beamer, such as `~o"2,5-"`. The extension imported the sigil.

Each form of that grammar has a term. `2..4` is a closed range, `[from: 2]` is an open
range, `:next` is the counter, and a list is a union. Only two forms have no literal, the
open range and the counter, and a keyword and an atom give them.

A term removes the parser, the sigil macro and the `imports` option of the extension.
Spark validates the option at compile time, and its error names the entity and the
option. A term also works in the imperative API, where no import exists. The cost is
length. `[2, from: 5]` is longer than `"2,5-"`, and an author from Beamer learns a new
form.

### Does the deck declare the maximum step number? (decided)

Each slide calculates its own maximum step number. The maximum step number of the deck is
the largest maximum step number of its slides. The renderer uses the deck maximum for the
number of generated CSS rules. This is the behavior of Beamer, which counts the
overlays of each frame from its content.

A maximum for the deck would make `[from: 2]` run to the largest step of the deck. Each
slide
with fewer steps then gets empty steps, and the presenter gets a key press that does
nothing on each such slide. The presenter also needs the maximum of each slide, and
`data-max-step` on each `section` gives it. A number for the deck adds nothing that the
presenter reads.

The `slide` entity gets an optional `steps` option. It declares the maximum step number of
one slide, and it has two uses. An author can add an empty step at the end of a slide. And
it makes the first condition of the verifier possible, because a specification above a
declared maximum is an error. Without a declared maximum, a large step number raises the
maximum, and nothing reports it.

### Does the imperative API keep parity with the DSL? (decided)

The maintainer decided this on 2026-10-01. Yes. The functions of the imperative API come
from the definition of the DSL. `Expresso.Builder.Generator` makes one function for each
entity of `Expresso.Extension`, and `Expresso.Builder.deck/2` runs the transformers and
the verifiers of the extension. The hand-written functions, such as
`Expresso.Deck.add_slide/4` and `Expresso.Element.TextBox.new/1`, do not exist now.

These measurements, of 2026-10-01, gave the decision:

- The hand-written functions ignored an overlay, and they gave no message. A text box with
  `at: [from: 2]` showed at step 1. `List.new/2` accepted `reveal:` and `dim:`, and the
  options had no effect.
- `Expresso.Overlay.Expand.slide/1` and `Expresso.Overlay.Check.slide/1` are pure
  functions on a slide. But a second expansion of a list with `dim` adds each `on` entity
  again. Thus the expansion must run one time, in the same place for each path.
- The DSL accepts a `for` loop, so a deck from data does not need the functions. But a
  DSL module of 2000 slides compiled in 33 s. The functions made the same deck in
  approximately 0.1 s.
- Spark gives no runtime API for the users of a DSL. `Spark.Dsl.Transformer.build_entity/4`
  validates one entity, but it finds only the first two levels of the tree. Reactor has a
  DSL and a builder, and it writes the builder by hand.

The generator reads the definitions of the entities, which Spark gives as data, and the
DSL keeps one definition. The cost is a dependency on the form of the DSL state that the
transformers and the verifiers read. A test makes sure that each deck of a set gives the
same HTML from the two paths, so a change in Spark fails in the tests. A message from
`deck/2` has the path of the slide, but it has no file and no line.
