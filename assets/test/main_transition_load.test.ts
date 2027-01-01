import { test, before } from "node:test";
import assert from "node:assert/strict";
import { fakePage } from "./page.ts";

// Four slides with the kinds of `main_transition.test.ts`, and the browser has
// the View Transitions API. The address holds the fragment of slide 4 at load,
// as after a reload of the watch mode. The tests run in sequence on the same
// page.
const page = fakePage([1, 2, 1, 1], {
  transitions: ["fade", "slide", "none", "zoom"],
  viewTransitions: true,
  hash: "#4.1",
});
const { slides } = page;
// The renderer gives the page of each step a name for a screen reader.
page.pages.forEach((each, index) =>
  each.setAttribute("aria-label", `Page ${index + 1}`),
);

before(async () => {
  await import("../src/main.ts");
});

function shown(): number {
  return slides.findIndex((slide) => slide.style.display === "flex") + 1;
}

test("a fragment at load shows its slide with no transition", () => {
  assert.deepEqual(page.transitions, []);
  assert.equal(shown(), 4);
});

test("a fragment at load writes nothing in the live region", () => {
  assert.equal(page.announce.textContent, "");
});

test("a move after the load runs the transition", () => {
  page.press("k");
  page.flushTransitions();

  assert.deepEqual(page.transitions, ["zoom back"]);
  assert.equal(shown(), 3);
});
