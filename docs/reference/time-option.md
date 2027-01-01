# `time` option

The `time` option of a slide gives each of its steps a planned time. The speaker view uses
these times for the pace: it shows if the presenter is behind. The option does not move the
deck. Use it for a talk with one long step on some slides and many short steps on other
slides. With no option, each step gets the same part of the talk.

```elixir
defmodule MyDeck do
  use Expresso

  duration 5

  slide "the problem" do
    time 120_000
    heading "The problem"
  end

  slide "the results" do
    time [20_000, 40_000, 60_000]
    heading "The results"

    list do
      reveal true
      item "The build is two times as fast"
      item "The tests find each old defect"
    end
  end

  slide "the next release" do
    heading "The next release"
  end
end
```

`Expresso.Builder` takes the same option, such as `slide("the problem", time: 120_000)`.

## Values

| Value | Effect |
| --- | --- |
| `time 120_000` | Each step of the slide has a planned time of 2 minutes. The time is in milliseconds. |
| `time [20_000, 40_000]` | The first step of the slide has 20 seconds, and the next step has 40 seconds. |
| No option | The steps of the slide have no planned time. They share the rest of `duration`. This is the default. |

The option takes a time or a list of times, as
[the advance option](advance-option.md#values-of-advance) does, and the same rules apply:

- The time is the time of one step. A slide with three steps and `time 20_000` has a planned
  time of one minute.
- A list starts at the first step of the slide. On a slide with a step 0, the first time of
  the list is the time of step 0.
- A step after the end of the list takes the last time of the list. A time after the last
  step has no effect.

The option has no value `false`, and the deck does not have the option.

## Plan

The option needs the `duration` option of the deck, which gives the length of the talk. The
**plan** gives each step of the talk a part of that length:

| Sum of the planned times | Steps with a time | Steps with no time |
| --- | --- | --- |
| Shorter than `duration` | They have their time. | They share the rest in equal parts. With no such step, the rest is a reserve at the end of the talk. |
| Equal to `duration` | They have their time. | They have no part of the talk. |
| Longer than `duration` | Each time gets shorter in the same proportion, so the plan ends with the talk. The compiler gives a warning. | They have no part of the talk. |

In the example, the planned times are 4 of the 5 minutes. The slide "the next release" thus
has 1 minute.

A [hidden slide](hidden-option.md) is not a part of the talk, so its `time` option has no
effect.

The timer of the speaker view starts at the first change of the step. Thus the first step of
the talk, such as a title, uses no time on the timer. With no `time` option, it still gets a
part of the rest. To keep the rest as a reserve at the end, give the first step a short time,
such as `time 1_000`.

## Pace

The presenter is behind when the timer is after the planned end of the current step, plus
the slack. The slack is one tenth of the length of the talk, and one minute at most. The
example has a slack of 30 seconds:

| Step | Planned end | The time left turns amber after |
| --- | --- | --- |
| The slide "the problem" | 2:00 | 2:30 |
| Step 0 of the slide "the results" | 2:20 | 2:50 |
| Step 1 of the slide "the results" | 3:00 | 3:30 |
| Step 2 of the slide "the results" | 4:00 | 4:30 |
| The slide "the next release" | 5:00 | It turns red after 5:00, the end of the talk. |

A deck with no `time` option has a different rule. See
[Time of the talk](presenter.md#time-of-the-talk).

## Length of the talk

- A deck with no `duration` option has no plan, so the `time` option has no effect. This is
  also true with `?duration=` in the address.
- In a deck with the two options, `?duration=` changes the length of each step in the same
  proportion. With `duration 5` and `?duration=10`, each planned time is two times as long.

## Times from a rehearsal

The key `e` of the speaker view gives the time of each slide as lines of the `advance`
option. The same values are correct for `time`: write `time 24_000` for `advance 24_000`.
Leave out a line `advance false`. See
[Rehearse a talk and record the time of each slide](../how-to/rehearse-a-talk.md).

A slide can have the two options. `advance` moves the deck, and `time` gives the pace. The
`advance` option does not change the pace.
