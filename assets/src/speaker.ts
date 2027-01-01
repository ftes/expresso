// The texts of the speaker view. This module does not touch the document, so
// each function has a unit test.

import type { Entry } from "./deck.ts";

// The elapsed time as `m:ss`, or as `h:mm:ss` from one hour. A time less than
// zero gives `0:00`.
export function clock(milliseconds: number): string {
  const total = Math.max(0, Math.floor(milliseconds / 1000));
  const hours = Math.floor(total / 3600);
  const minutes = Math.floor((total % 3600) / 60);
  const seconds = String(total % 60).padStart(2, "0");
  if (hours > 0) {
    return `${hours}:${String(minutes).padStart(2, "0")}:${seconds}`;
  }
  return `${minutes}:${seconds}`;
}

// The length of the talk in milliseconds, or null for a talk with no length.
// The address parameter `?duration=` gives a number of minutes, and it
// replaces `duration`, the length from the list of the steps. A parameter that
// is not a number from one second to 10000 minutes has no effect. A value such
// as `1e305` or `1e-300` is outside this range.
const MIN_MINUTES = 1 / 60;
const MAX_MINUTES = 10_000;

export function talkLength(
  duration: number | null,
  parameter: string | null,
): number | null {
  const minutes =
    parameter === null || parameter === "" ? NaN : Number(parameter);
  if (minutes >= MIN_MINUTES && minutes <= MAX_MINUTES) {
    return minutes * 60_000;
  }
  return duration;
}

// The pace of the talk. `over` is after the end of the time. `behind` means
// that the time that the talk used is longer than the part `done` of the time,
// plus the slack. `done` comes from the entry of the current step: the part of
// the steps before it, or its planned end in a deck with the option `time`.
export type Pace = "on" | "behind" | "over";

// The time that a speaker can be behind and still be on pace: one tenth of the
// talk, and one minute at most.
export function slack(total: number): number {
  return Math.min(total / 10, 60_000);
}

export function pace(elapsed: number, total: number, done: number): Pace {
  if (elapsed > total) {
    return "over";
  }
  return elapsed - done * total > slack(total) ? "behind" : "on";
}

// The time left, such as `12:34 left`, or the time after the end, such as
// `+1:05 over`. The time left goes up to the next full second, so the timer
// and the time left together always give the length of the talk.
export function left(elapsed: number, total: number): string {
  if (elapsed > total) {
    return `+${clock(elapsed - total)} over`;
  }
  return `${clock(Math.ceil((total - elapsed) / 1000) * 1000)} left`;
}

// The position text of the speaker view: the position of the entry, such as
// `Slide 4 of 13, step 2 of 3`, and a part for a black or a white screen. A
// deck with no slide has no entry.
export function position(
  entry: Entry | undefined,
  blank: boolean,
  white = false,
): string {
  const parts = entry === undefined ? [] : [entry.position];
  if (blank) {
    parts.push(white ? "white screen" : "black screen");
  }
  return parts.join(", ");
}
