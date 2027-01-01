import { test, before, mock } from "node:test";
import assert from "node:assert/strict";
import { fakePage, fakeWindow, last } from "./page.ts";
import { position } from "./messages.ts";
import { nth } from "./nth.ts";

// A speaker view of a deck with four slides of one step. Each step has 6
// seconds, and slide 4 has no time. The present view asks for the state after
// a reload. The tests run in sequence on the same page.
mock.timers.enable({ apis: ["Date"], now: 10_000 });
const opener = fakeWindow();
const page = fakePage([1, 1, 1, 1], {
  search: "?speaker",
  hash: "#1.1",
  opener,
  advance: [6000, 6000, 6000, null],
});

before(async () => {
  await import("../src/main.ts");
});

function pass(milliseconds: number): void {
  mock.timers.tick(milliseconds);
  nth(page.timers, 0)();
}

function shown(id: string): string | undefined {
  return page.element(id)?.textContent;
}

// The messages of the speaker view after a request of the present view.
function answers(): unknown[] {
  opener.received.length = 0;
  page.receive({ expresso: "request" }, opener);
  return opener.received;
}

function used(slide: number, milliseconds: number): unknown {
  return { expresso: "clock", slide, step: 1, used: milliseconds };
}

test("the speaker view answers with its state and then with the time that the step used", () => {
  page.press("j");
  pass(3500);

  const [state, clock, ...others] = answers();
  assert.deepEqual({ ...(state as object), time: 1 }, position({ slide: 2 }));
  assert.deepEqual(clock, used(2, 3500));
  assert.deepEqual(others, []);
});

test("an answer does not change the timer of the talk or the time left of the step", () => {
  pass(1000);

  assert.equal(shown("speaker-timer"), "0:04");
  assert.equal(shown("speaker-advance"), "Next step in 0:02");
});

test("the time that a video or a sound holds the step goes into the answer", () => {
  // The speaker view does not know that the present view holds the step.
  pass(5500);

  assert.deepEqual(answers()[1], used(2, 10_000));
});

test("a stopped clock and a black screen give the time before the stop", () => {
  page.press("j");
  pass(2000);
  page.press("a");
  pass(60_000);
  assert.deepEqual(answers()[1], used(3, 2000));

  page.press("a");
  pass(1000);
  page.press("b");
  pass(60_000);
  assert.deepEqual(answers()[1], used(3, 3000));
});

test("a step with no time gives no clock", () => {
  page.press("b");
  page.press("j");
  assert.equal(page.location.hash, "#4.1");

  assert.equal(answers().length, 1);
  assert.equal((last(opener) as { expresso: string }).expresso, "position");
});
