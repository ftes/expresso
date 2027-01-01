import { test, before, mock } from "node:test";
import assert from "node:assert/strict";
import { fakePage, fakeWindow } from "./page.ts";
import { position } from "./messages.ts";
import { nth } from "./nth.ts";

// The present view after a reload during a step of 6 seconds, and the time of
// the step ended during the reload. The tests run in sequence on the same
// page.
mock.timers.enable({ apis: ["Date"], now: 10_000 });

const speaker = fakeWindow(null);
speaker.location.href = "http://example.test/?speaker=#1.1";
const page = fakePage([1, 1, 1], {
  hash: "#1.1",
  advance: [6000, 6000, null],
  reload: true,
  storage: { "expresso-speaker": "open" },
  windows: { "expresso-speaker": speaker },
});
speaker.opener = globalThis.window;

before(async () => {
  await import("../src/main.ts");
});

function pass(milliseconds: number): void {
  mock.timers.tick(milliseconds);
  nth(page.timers, 0)();
}

test("a step that ended during the reload ends at the next look at the clock", () => {
  page.receive(position({ time: Date.now() }), speaker);
  page.receive({ expresso: "clock", slide: 1, step: 1, used: 6100 }, speaker);
  assert.equal(page.location.hash, "#1.1");

  pass(100);
  assert.equal(page.location.hash, "#2.1");
});

test("the next step starts its time when the step before it ended", () => {
  // The look came 200 milliseconds after the end of step 1.
  pass(5799);
  assert.equal(page.location.hash, "#2.1");

  pass(1);
  assert.equal(page.location.hash, "#3.1");
});
