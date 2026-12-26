import { test, before, mock } from "node:test";
import assert from "node:assert/strict";
import { fakePage, fakeWindow } from "./page.ts";
import { position } from "./messages.ts";
import { nth } from "./nth.ts";

// The present view after a reload during a step of 6 seconds. The presenter
// stopped the clock of the step after 3.5 seconds, and then showed a black
// screen. The tests run in sequence on the same page.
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

function pass(milliseconds: number): void {
  mock.timers.tick(milliseconds);
  nth(page.timers, 0)();
}

test("the clock stays stopped after the answer of the speaker view", () => {
  page.receive(
    position({ paused: true, blank: true, time: Date.now() }),
    speaker,
  );
  page.receive({ expresso: "clock", slide: 1, step: 1, used: 3500 }, speaker);
  pass(60_000);

  assert.equal(page.body.dataset.blank, "true");
  assert.equal(page.body.dataset.paused, "true");
  assert.equal(page.location.hash, "#1.1");
});

test("the step continues from the time before the stop", () => {
  // The next key closes the black screen, and it does nothing more.
  page.press("j");
  pass(60_000);
  assert.equal(page.location.hash, "#1.1");

  page.press("a");
  pass(2499);
  assert.equal(page.location.hash, "#1.1");

  pass(1);
  assert.equal(page.location.hash, "#1.2");
});
