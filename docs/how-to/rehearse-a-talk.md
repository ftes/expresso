# Rehearse a talk and record the time of each slide

This guide shows how to measure the time that each slide of a talk needs, and how to give
those times to the deck. The deck then goes to each next step by itself. The guide uses
the deck of [Run a deck by time](run-a-deck-by-time.md).

## Record the times

1. Add `?rehearse` to the address of the deck, such as `deck.html?rehearse`. The clock of
   the steps then does not run, so a deck that already has times waits for your keys.
2. Press `s` for the speaker view. It shows
   `Rehearsal. Press e for the time of each slide.` under the timer.
3. Give the talk. Press `j` at the end of each step. The timer starts at your first `j`,
   so the title has no time.
4. Press `e` in the speaker view. A table shows the time of each slide.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/rellen/expresso/media/rehearsal-dark.png">
  <img alt="The speaker view shows a table with the time of each of four slides, and the lines of the advance option under it" src="https://raw.githubusercontent.com/rellen/expresso/media/rehearsal.png">
</picture>

Press `Esc` to close the table. You can then continue the talk, and a second `e` shows the
times to that point. Press `r` to set the timer to 0:00 and to start a new record.

## Give the times to the deck

1. Click the lines under the table. One click selects each line.
2. Copy the lines. Close the table with `Esc`.
3. Put each `advance` line into the slide that the comment above it names:

   ```elixir
   slide "processes" do
     advance 24_000
     heading "Processes"
   end
   ```

4. Make the HTML document again. Open it with no `?rehearse`.

These rules apply to the lines:

| Line | Meaning |
| --- | --- |
| `advance 24_000` | Each step of the slide has 24 seconds. A time is a number of full seconds. |
| `advance [12_000, 8_000]` | The first step has 12 seconds, and the next step has 8 seconds. |
| `advance false` | You did not show the slide while the timer ran. The slide waits for a key. |

A list starts at the first step of the slide. On a slide with a step 0, the first time of the
list is the time of step 0. The table records a time for step 0 as for each other step.

A slide with `advance false` in the middle of a talk stops the deck. Give that slide a
time, or rehearse it again.

## Give the times to the pace only

The same values are correct for the `time` option. With that option, the speaker view shows
if you are behind your times, and the deck waits for your keys.

1. Give the deck a `duration` option with the length of the talk in minutes.
2. Write `time` in the place of `advance` in each line, such as `time 24_000` or
   `time [12_000, 8_000]`.
3. Leave out each line `advance false`. The `time` option has no such value.

For the rules, see [the time option](../reference/time-option.md).

## Look at the times of a talk with an audience

The speaker view records the times of each talk, with or without `?rehearse`. Press `e`
after the talk to see the time that each slide used.

For each rule, see [The time of each slide](../reference/presenter.md#time-of-each-slide)
and [the advance option](../reference/advance-option.md).
