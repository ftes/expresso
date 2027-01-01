import { test, before, mock } from "node:test";
import assert from "node:assert/strict";
import { fakePage } from "./page.ts";
import { nth } from "./nth.ts";

// The timed advance of a deck with a step 0. Slide 1 has one step, slide 2
// has the steps 0 to 3, slide 3 has two steps, and each step has a time of 1 second.
mock.timers.enable({ apis: ["Date"], now: 0 });
const page = fakePage([1, "0-3", 2], {
  search: "?paused",
  hash: "#1.1",
  advance: [1000, 1000, 1000],
});

before(async () => {
  await import("../src/main.ts");
});

function pass(milliseconds: number): void {
  mock.timers.tick(milliseconds);
  nth(page.timers, 0)();
}

test("the next entry after the last step of a slide is step 0 of the next slide", () => {
  page.press("a");
  pass(1000);

  assert.equal(page.location.hash, "#2.0");
  assert.equal(nth(page.slides, 1).dataset.step, "0");
});

test("the time of step 0 ends, and step 1 shows", () => {
  pass(1000);

  assert.equal(page.location.hash, "#2.1");
});
