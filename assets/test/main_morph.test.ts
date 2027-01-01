import { test, before } from "node:test";
import assert from "node:assert/strict";
import { fakePage } from "./page.ts";

// The four slides that `main_transition.test.ts` uses. The browser has the
// View Transitions API. Each slide records the queries of the morph, which
// find the elements that two slides share. The tests run in sequence on the
// same page.
const page = fakePage([1, 2, 1, 1], {
  transitions: ["fade", "slide", "none", "zoom"],
  viewTransitions: true,
});
const { slides } = page;

const queries: string[] = [];
for (const slide of slides) {
  Object.assign(slide, {
    querySelectorAll: (selector: string) => {
      if (selector.includes("data-morph")) {
        queries.push(slide.id);
      }
      return [];
    },
  });
}

before(async () => {
  await import("../src/main.ts");
});

function shown(): number {
  return slides.findIndex((slide) => slide.style.display === "flex") + 1;
}

test("a reader who asks for reduced motion gets no search for the pairs", () => {
  page.reduced = true;
  page.press("j");

  assert.equal(shown(), 2);
  assert.deepEqual(page.transitions, []);
  assert.deepEqual(queries, []);
});

test("a transition that runs searches the two slides for the pairs", () => {
  page.reduced = false;
  page.press("k");
  page.flushTransitions();

  assert.equal(shown(), 1);
  assert.deepEqual(page.transitions, ["slide back"]);
  assert.deepEqual(queries, ["slide-2", "slide-1"]);
});

test("a browser with no View Transitions API gets no search for the pairs", () => {
  queries.length = 0;
  page.transitions.length = 0;
  const doc = globalThis.document as { startViewTransition?: unknown };
  const start = doc.startViewTransition;
  doc.startViewTransition = undefined;
  page.press("j");
  doc.startViewTransition = start;

  assert.equal(shown(), 2);
  assert.deepEqual(page.transitions, []);
  assert.deepEqual(queries, []);
});
