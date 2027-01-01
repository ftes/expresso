import { test, before, mock } from "node:test";
import assert from "node:assert/strict";
import { fakePage, fakeWindow } from "./page.ts";
import { position } from "./messages.ts";
import { nth } from "./nth.ts";

// The present view after a reload during the step of slide 1. The presenter
// goes to slide 2 before the answer of the speaker view arrives, so the time
// in the answer belongs to the old step.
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

test("the time of an old step does not change the clock of the new step", () => {
  const answered = Date.now();
  mock.timers.tick(10);
  page.press("j");
  page.receive(position({ time: answered }), speaker);
  page.receive({ expresso: "clock", slide: 1, step: 1, used: 3500 }, speaker);

  pass(5999);
  assert.equal(page.location.hash, "#2.1");
  pass(1);
  assert.equal(page.location.hash, "#3.1");
});
