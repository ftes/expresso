import { test, before, mock } from "node:test";
import assert from "node:assert/strict";
import { fakePage } from "./page.ts";
import { nth } from "./nth.ts";

// A deck with the option `loop` whose first slide has the steps 0 to 5.
mock.timers.enable({ apis: ["Date"], now: 0 });
const page = fakePage(["0-5", 1, "0-5"], {
  transitions: ["slide", "slide", "zoom"],
  search: "?paused",
  hash: "#3.5",
  advance: [1000, 1000, 1000],
  loop: true,
});

before(async () => {
  await import("../src/main.ts");
});

function pass(milliseconds: number): void {
  mock.timers.tick(milliseconds);
  nth(page.timers, 0)();
}

test("the step after the last step goes to step 0 of the first slide", () => {
  page.press("a");
  pass(1000);

  assert.equal(page.location.hash, "#1.0");
  assert.equal(nth(page.slides, 0).dataset.step, "0");
});

test("the key of the next step also wraps to step 0", () => {
  page.press("End");
  assert.equal(page.location.hash, "#3.0");
  for (let step = 0; step < 5; step++) {
    page.press("j");
  }
  assert.equal(page.location.hash, "#3.5");

  page.press("j");
  assert.equal(page.location.hash, "#1.0");
});
