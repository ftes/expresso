import { test, before } from "node:test";
import assert from "node:assert/strict";
import { fakePage, SCREEN_BOX } from "./page.ts";

// The present view of a deck with two slides. Slide 1 has two steps. The
// tests run in sequence on the same page.
const page = fakePage([2, 1], { hash: "#1.1" });

before(async () => {
  await import("../src/main.ts");
});

// Call the queued functions of `requestAnimationFrame`, no more than `limit`
// of them. The result is the number of the functions that the page queued
// again.
function frames(limit = 10): number {
  let calls = 0;
  while (page.frames.length > 0 && calls < limit) {
    page.frames.shift()?.();
    calls++;
  }
  return page.frames.length;
}

const middle = {
  clientX: SCREEN_BOX.width / 2,
  clientY: SCREEN_BOX.height / 2,
  altKey: true,
};

test("the drawing follows the slide at each frame until the transition of the zoom ends", () => {
  page.click(middle);
  assert.equal(page.document.documentElement.dataset.zoomed, "");

  page.transition("transitionrun", ".screen");
  assert.equal(frames(1), 1);
  assert.equal(frames(1), 1);

  page.transition("transitionend", ".screen");
  assert.equal(frames(), 0);
});

test("p during the transition of the zoom stops the frames in the handout view", () => {
  page.press("Escape");
  page.transition("transitionrun", ".screen");
  assert.equal(page.frames.length, 1);

  // The handout view hides `.screen`, so the browser cancels the transition.
  page.press("p");
  assert.equal(page.body.dataset.view, "handout");
  page.transition("transitioncancel", ".screen");

  assert.equal(frames(), 0);
  page.press("p");
  assert.equal(page.body.dataset.view, "present");
  assert.equal(frames(), 0);
});
