import { test, before } from "node:test";
import assert from "node:assert/strict";
import { fakePage, lastPosition } from "./page.ts";
import { nth } from "./nth.ts";
import { position } from "./messages.ts";

// The present view of two slides. Slide 2 has two steps. The tests run in
// sequence on the same page.
const page = fakePage([1, 2]);
const { body, slides } = page;

before(async () => {
  await import("../src/main.ts");
});

// WebKit counts each call of `replaceState`, also a call with the same
// fragment, and throws after 100 calls in 10 seconds.
test("a move of the cursor in the menu writes no fragment", () => {
  page.press("j");
  assert.equal(page.location.hash, "#2.1");
  const count = page.written.length;

  page.press("m");
  page.press("j");
  page.press("j");
  page.press("k");
  page.press("Escape");

  assert.equal(body.dataset.menu, undefined);
  assert.equal(page.written.length, count);
});

test("a change of the selection in the overview writes no fragment", () => {
  const count = page.written.length;

  page.press("o");
  page.press("ArrowRight");
  page.press("ArrowLeft");
  page.press("Escape");

  assert.equal(body.dataset.overview, undefined);
  assert.equal(page.written.length, count);
});

test("a refusal of replaceState does not stop the message to the speaker view", () => {
  page.press("s");
  const speaker = nth(page.opened, 0).window;
  page.throttled = true;

  assert.equal(page.press("j"), true);

  assert.deepEqual(
    slides.map((slide) => slide.style.display),
    ["none", "flex"],
  );
  assert.deepEqual(lastPosition(speaker), position({ slide: 2, step: 2 }));
});

test("the first change after a refusal writes the fragment again", () => {
  page.throttled = false;
  assert.equal(page.location.hash, "#2.1");

  page.press("m");
  page.press("Escape");

  assert.equal(body.dataset.menu, undefined);
  assert.equal(page.location.hash, "#2.2");
});
