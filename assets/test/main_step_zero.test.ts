import { test, before } from "node:test";
import assert from "node:assert/strict";
import { fakePage, lastPosition } from "./page.ts";
import { nth } from "./nth.ts";
import { position } from "./messages.ts";

// A deck of a slide with one step, a slide with the steps 0 to 3, and a slide
// with two steps. The address at load holds step 0 of slide 2. The tests run
// in sequence on the same page.
const page = fakePage([1, "0-3", 2], { hash: "#2.0" });

before(async () => {
  await import("../src/main.ts");
});

const section = () => nth(page.slides, 1);

test("a load at step 0 writes data-step 0, and no data-back", () => {
  assert.equal(section().dataset.step, "0");
  assert.equal(section().dataset.back, undefined);
  assert.equal(section().style.display, "flex");
});

test("the next key goes to step 1, and the live region tells the step", () => {
  page.press("j");

  assert.equal(page.location.hash, "#2.1");
  assert.equal(section().dataset.step, "1");
  assert.equal(page.announce.textContent, "Step 1 of 3");
});

test("the key for the step before goes back to step 0, and marks the step back", () => {
  page.press("k");

  assert.equal(page.location.hash, "#2.0");
  assert.equal(section().dataset.step, "0");
  assert.equal(section().dataset.back, "");
  assert.equal(page.announce.textContent, "Step 0 of 3");
});

test("the live region tells the last step", () => {
  page.press("j");
  page.press("j");
  page.press("j");

  assert.equal(page.location.hash, "#2.3");
  assert.equal(page.announce.textContent, "Step 3 of 3");
});

test("a slide that has one entry has no text of a step", () => {
  page.press("Home");

  assert.equal(page.location.hash, "#1.1");
  assert.notEqual(page.announce.textContent, "Step 1 of 1");
});

test("a click on a slide of the overview goes to its first step", () => {
  page.press("o");
  page.press("j");
  page.press("Enter");

  assert.equal(page.location.hash, "#2.0");
});

test("the present view and the speaker view stay in sync at step 0", () => {
  page.press("j");
  page.press("s");
  const speaker = nth(page.opened, 0).window;

  page.press("k");
  assert.deepEqual(lastPosition(speaker), position({ slide: 2, step: 0 }));

  page.press("End");
  assert.equal(page.location.hash, "#3.1");
  page.receive(position({ slide: 2, step: 0, time: 2e12 }), speaker);
  assert.equal(page.location.hash, "#2.0");
  assert.equal(section().dataset.step, "0");
});

test("a message with step 0 of a slide with no step 0 makes no change", () => {
  const speaker = nth(page.opened, 0).window;
  page.receive(position({ slide: 1, step: 0, time: 3e12 }), speaker);

  assert.equal(page.location.hash, "#2.0");
});
