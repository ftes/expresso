import { test, before } from "node:test";
import assert from "node:assert/strict";
import { element, fakePage } from "./page.ts";
import type { FakeElement } from "./page.ts";
import { nth } from "./nth.ts";

// A deck with the option `loop` and the kinds slide, fade and zoom. Slide 1
// asks for no morph. Slides 1 and 3 hold an element with the same morph key.
// A pair of the morph changes the kind of the transition to fade. The tests
// run in sequence on the same page.
const page = fakePage([1, 2, 1], {
  transitions: ["slide", "fade", "zoom"],
  loop: true,
  viewTransitions: true,
});

// Give a slide one element with the morph key `brand`.
function holdKey(slide: FakeElement): void {
  const brand = element("", "");
  brand.setAttribute("data-morph-key", "brand");
  Object.assign(brand, {
    classList: { contains: () => false },
    contains: () => false,
  });
  Object.assign(slide, { querySelectorAll: () => [brand] });
}

nth(page.slides, 0).setAttribute("data-morph", "off");
holdKey(nth(page.slides, 0));
holdKey(nth(page.slides, 2));

before(async () => {
  await import("../src/main.ts");
});

test("a move from slide 1 to slide 3 takes the mode auto of slide 3", () => {
  page.press("End");

  assert.equal(page.location.hash, "#3.1");
  assert.deepEqual(page.transitions, ["fade forward"]);
});

test("the loop from the last step to slide 1 takes the mode off of slide 1", () => {
  page.transitions.length = 0;
  page.press("j");

  assert.equal(page.location.hash, "#1.1");
  assert.deepEqual(page.transitions, ["slide forward"]);
});
