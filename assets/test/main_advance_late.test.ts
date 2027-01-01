import { test, before, mock } from "node:test";
import assert from "node:assert/strict";
import { fakePage } from "./page.ts";
import { nth } from "./nth.ts";

// The present view of a deck with four slides of one step, and a time of 1
// second for each step. The present view looks at the clock four times each
// second, and a look can come some milliseconds late. The tests run in
// sequence on the same page.
mock.timers.enable({ apis: ["Date"], now: 0 });
const page = fakePage([1, 1, 1, 1], {
  hash: "#1.1",
  advance: [1000, 1000, 1000, 1000],
});

before(async () => {
  await import("../src/main.ts");
});

function pass(milliseconds: number): void {
  mock.timers.tick(milliseconds);
  nth(page.timers, 0)();
}

test("a late look at the clock does not make the next step longer", () => {
  pass(1010);
  assert.equal(page.location.hash, "#2.1");

  // Step 2 started at 1000, when step 1 ended, and not at the late look.
  pass(990);
  assert.equal(page.location.hash, "#3.1");
});

test("a step that ends more than one look late starts its time at the move", () => {
  page.press("Home");
  // The computer stopped the window for 5 seconds.
  pass(5000);
  assert.equal(page.location.hash, "#2.1");

  pass(999);
  assert.equal(page.location.hash, "#2.1");
  pass(1);
  assert.equal(page.location.hash, "#3.1");
});
