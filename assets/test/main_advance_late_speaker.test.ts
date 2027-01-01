import { test, before, mock } from "node:test";
import assert from "node:assert/strict";
import { fakePage, fakeWindow } from "./page.ts";
import { position } from "./messages.ts";
import { nth } from "./nth.ts";

// A speaker view that loads 15 seconds into a step of 20 seconds, such as
// after a reload. Slide 1 has one step of 20 seconds, and slide 2 has one
// step of 10 seconds. The present view opened this window. The tests run in
// sequence on the same page.
mock.timers.enable({ apis: ["Date"], now: 15_000 });
const opener = fakeWindow();
const page = fakePage([1, 1], {
  search: "?speaker",
  hash: "#1.1",
  opener,
  advance: [20_000, 10_000],
});

before(async () => {
  await import("../src/main.ts");
});

// Move the clock, and run the function of the timer of the speaker view.
function pass(milliseconds: number): void {
  mock.timers.tick(milliseconds);
  nth(page.timers, 0)();
}

function shown(): string | undefined {
  return page.element("speaker-advance")?.textContent;
}

test("the answer of the present view continues the clock of the step", () => {
  page.receive(position({ time: Date.now() }), opener);
  page.receive({ expresso: "clock", slide: 1, step: 1, used: 15_000 }, opener);
  pass(0);

  assert.equal(shown(), "Next step in 0:05");
  pass(1000);
  assert.equal(shown(), "Next step in 0:04");
});

test("a clock of a different step has no effect", () => {
  page.receive({ expresso: "clock", slide: 2, step: 1, used: 1000 }, opener);
  pass(0);

  assert.equal(shown(), "Next step in 0:04");
});

test("a clock with a stopped clock shows the time left that stays", () => {
  page.receive(position({ paused: true, time: Date.now() + 60_000 }), opener);
  page.receive({ expresso: "clock", slide: 1, step: 1, used: 12_000 }, opener);
  pass(60_000);

  assert.equal(shown(), "Clock stopped, 0:08 to the next step");
});
