import { test, before, mock } from "node:test";
import assert from "node:assert/strict";
import { fakePage, last, lastPosition } from "./page.ts";
import { nth } from "./nth.ts";
import { position } from "./messages.ts";
import type { Message } from "../src/state.ts";

// The present view of three slides of one step each, with a speaker view. The
// system clock goes back by ten minutes during the talk. The tests run in
// sequence on the same page.
const page = fakePage([1, 1, 1]);

const START = 1_700_000_005_000;
const BACK = 600_000;

mock.timers.enable({ apis: ["Date"], now: START });

before(async () => {
  await import("../src/main.ts");
});

test("the two windows show the same step before the clock goes back", () => {
  page.press("s");
  const speaker = nth(page.opened, 0).window;
  page.receive(position({ slide: 2, time: Date.now() }), speaker);

  assert.equal(page.location.hash, "#2.1");
});

test("after the clock goes back, a key sends the time of the clock", () => {
  mock.timers.setTime(START - BACK);
  const speaker = nth(page.opened, 0).window;
  page.press("j");

  assert.deepEqual(lastPosition(speaker), position({ slide: 3 }));
  assert.equal((last(speaker) as Message).time, Date.now());
});

test("after the clock goes back, the present view takes a message of the speaker view", () => {
  mock.timers.setTime(START);
  page.press("k");
  mock.timers.setTime(START - BACK);
  const speaker = nth(page.opened, 0).window;
  page.receive(position({ slide: 1, time: Date.now() }), speaker);

  assert.equal(page.location.hash, "#1.1");
});

test("after the clock goes back, the answer to a request has no time after the clock", () => {
  mock.timers.setTime(START);
  page.press("j");
  mock.timers.setTime(START - BACK);
  const speaker = nth(page.opened, 0).window;
  page.receive({ expresso: "request" }, speaker);

  assert.deepEqual(lastPosition(speaker), position({ slide: 2 }));
  assert.ok((last(speaker) as Message).time <= Date.now());
});
