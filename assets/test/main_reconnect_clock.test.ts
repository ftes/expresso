import { test, before, mock } from "node:test";
import assert from "node:assert/strict";
import { fakePage, fakeWindow } from "./page.ts";
import { position } from "./messages.ts";
import { nth } from "./nth.ts";

// The present view after a reload during a step of 6 seconds, with a speaker
// view that is open. The step used 3.5 seconds before the reload. The clock
// of the test starts at 10000. The tests run in sequence on the same page.
mock.timers.enable({ apis: ["Date"], now: 10_000 });

const speaker = fakeWindow(null);
speaker.location.href = "http://example.test/?speaker=#1.1";
const page = fakePage([2, 1], {
  hash: "#1.1",
  advance: [6000, null],
  reload: true,
  storage: { "expresso-speaker": "open" },
  windows: { "expresso-speaker": speaker },
});
speaker.opener = globalThis.window;

before(async () => {
  await import("../src/main.ts");
});

// Move the clock, and run the function of the clock of the present view.
function pass(milliseconds: number): void {
  mock.timers.tick(milliseconds);
  nth(page.timers, 0)();
}

test("the answer of the speaker view continues the clock of the step", () => {
  page.receive(position({ time: Date.now() }), speaker);
  page.receive({ expresso: "clock", slide: 1, step: 1, used: 3500 }, speaker);
  pass(2499);
  assert.equal(page.location.hash, "#1.1");

  pass(1);
  assert.equal(page.location.hash, "#1.2");
});

test("a clock that the present view did not ask for has no effect", () => {
  page.receive({ expresso: "clock", slide: 1, step: 2, used: 5000 }, speaker);
  pass(5999);
  assert.equal(page.location.hash, "#1.2");

  pass(1);
  assert.equal(page.location.hash, "#2.1");
});
