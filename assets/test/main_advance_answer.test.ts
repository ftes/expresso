import { test, before, mock } from "node:test";
import assert from "node:assert/strict";
import { fakePage, last } from "./page.ts";
import { nth } from "./nth.ts";
import { position } from "./messages.ts";

// The present view of a deck with two slides. Slide 1 has one step of 20
// seconds, and slide 2 has one step with no time. The clock of the test starts
// at 0. The tests run in sequence on the same page.
mock.timers.enable({ apis: ["Date"], now: 0 });
const page = fakePage([1, 1], { hash: "#1.1", advance: [20_000, null] });

before(async () => {
  await import("../src/main.ts");
});

test("the answer to a request gives the time that the step used", () => {
  page.press("s");
  const speaker = nth(page.opened, 0).window;
  mock.timers.tick(15_000);
  page.receive({ expresso: "request" }, speaker);

  assert.deepEqual(last(speaker), {
    expresso: "clock",
    slide: 1,
    step: 1,
    used: 15_000,
  });
  // The clock comes after the position, which moves the speaker view.
  const answer = nth(speaker.received, speaker.received.length - 2);
  assert.deepEqual({ ...(answer as object), time: 1 }, position());
});

test("a stopped clock gives the time before the stop", () => {
  const speaker = nth(page.opened, 0).window;
  page.press("a");
  mock.timers.tick(60_000);
  page.receive({ expresso: "request" }, speaker);

  assert.deepEqual(last(speaker), {
    expresso: "clock",
    slide: 1,
    step: 1,
    used: 15_000,
  });
});

test("a step with no time gives no clock", () => {
  const speaker = nth(page.opened, 0).window;
  page.press("j");
  assert.equal(page.location.hash, "#2.1");
  page.receive({ expresso: "request" }, speaker);

  assert.equal((last(speaker) as { expresso: string }).expresso, "position");
});
