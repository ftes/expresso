import { test, before, mock } from "node:test";
import assert from "node:assert/strict";
import { fakePage } from "./page.ts";
import { FALLBACK, SELECTOR } from "../src/images.ts";

// The present view of a deck with two slides. `main.ts` registers two
// functions for `resize` and two for `load` on the window. The tests run in
// sequence on the same page.
const page = fakePage([2, 1]);

// The selectors that `main.ts` gives to `querySelectorAll` and the names
// that it gives to `getElementById`, from the start of the spy.
const selectors: string[] = [];
const ids: string[] = [];

before(async () => {
  await import("../src/main.ts");
  const doc = globalThis.document as unknown as {
    querySelectorAll: (selector: string) => unknown;
    getElementById: (id: string) => unknown;
  };
  const { querySelectorAll, getElementById } = doc;
  doc.querySelectorAll = (selector) => {
    selectors.push(selector);
    return querySelectorAll(selector);
  };
  doc.getElementById = (id) => {
    ids.push(id);
    return getElementById(id);
  };
});

function box(): (string | undefined)[] {
  const layer = page.element("drawing");
  assert.ok(layer, "the fake page has no layer of the drawing");
  const { left, top, width, height } = layer.style;
  return [left, top, width, height];
}

test("a burst of resize events measures the moves of each formula once, in the next frame", () => {
  selectors.length = 0;
  const before = page.frames.length;
  page.resize(1600, 900);
  page.resize(1500, 900);
  page.resize(1400, 900);

  // The events make no measure at once.
  assert.deepEqual(
    selectors.filter((each) => each === "[data-move-to]"),
    [],
  );
  page.frames.slice(before).forEach((frame) => frame());

  // `place` of `move.ts` finds the parts with `move_to`.
  assert.deepEqual(
    selectors.filter((each) => each === "[data-move-to]"),
    ["[data-move-to]"],
  );
});

test("a new size of the window puts the layer of the drawing on the new box of the slide", () => {
  page.resize(800, 450);

  assert.deepEqual(box(), ["0px", "0px", "800px", "450px"]);
});

test("the load of the document loads the frames, and then the images when the browser is idle", () => {
  mock.timers.enable({ apis: ["setTimeout"] });
  try {
    ids.length = 0;
    selectors.length = 0;
    page.load();

    // `embeds` reads the sources of the frames.
    assert.ok(ids.includes("expresso-embeds"));
    assert.ok(!selectors.includes(SELECTOR));
    mock.timers.tick(FALLBACK);
    assert.ok(selectors.includes(SELECTOR));
  } finally {
    mock.timers.reset();
  }
});
