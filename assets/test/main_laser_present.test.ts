import { test, before } from "node:test";
import assert from "node:assert/strict";
import { fakePage, last, SCREEN_BOX } from "./page.ts";
import { nth } from "./nth.ts";

// The present view of a deck with two slides. It opens the speaker view, so
// each message of the pointer goes to that window. The slide is at
// `SCREEN_BOX`. The tests run in sequence on the same page.
const page = fakePage([2, 1], { hash: "#1.1" });

before(async () => {
  await import("../src/main.ts");
});

// The place of the dot in the window, or null while the dot does not show.
function dot(): { left: string | undefined; top: string | undefined } | null {
  const laser = page.element("laser");
  assert.ok(laser, "the fake page has no dot");
  return laser.dataset.shown === undefined
    ? null
    : { left: laser.style.left, top: laser.style.top };
}

// A point of the slide, from a part of its width and of its height.
function on(x: number, y: number): { x: number; y: number } {
  return {
    x: SCREEN_BOX.left + x * SCREEN_BOX.width,
    y: SCREEN_BOX.top + y * SCREEN_BOX.height,
  };
}

// The window of the speaker view, which the key `s` opened.
function speaker() {
  return nth(page.opened, 0).window;
}

test("a move of the mouse puts the dot at the mouse, and sends the part of the slide", () => {
  page.press("s");
  page.press("l");
  page.point(on(0.25, 0.5));

  assert.deepEqual(dot(), { left: "300px", top: "300px" });
  assert.deepEqual(last(speaker()), {
    expresso: "pointer",
    x: 0.25,
    y: 0.5,
  });
});

test("a message of the speaker view puts the dot on the same part of the slide", () => {
  page.receive({ expresso: "pointer", x: 0.5, y: 1 }, speaker());

  assert.deepEqual(dot(), { left: "600px", top: "600px" });
});
