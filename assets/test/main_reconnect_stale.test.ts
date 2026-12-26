import { test, before } from "node:test";
import assert from "node:assert/strict";
import { fakePage } from "./page.ts";

// The present view after a reload, with the record of a speaker view that is
// not open, such as after a crash of the browser. `window.open` makes an empty
// window, and the present view closes it again.
const page = fakePage([2, 1], {
  hash: "#1.1",
  reload: true,
  storage: { "expresso-speaker": "open" },
});

before(async () => {
  await import("../src/main.ts");
});

test("a reload with an old record closes the empty window that the search made", () => {
  assert.equal(page.opened.length, 1);
  assert.equal(page.opened[0]?.window.closed, true);
});

test("the old record goes away with the empty window", () => {
  assert.equal(page.storage.size, 0);
});
