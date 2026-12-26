import { test, before } from "node:test";
import assert from "node:assert/strict";
import { fakePage } from "./page.ts";

// The first load of a present view. It does not search for a speaker view,
// also when the tab showed a different deck before, and the speaker view of
// that deck is open.
const page = fakePage([2, 1], {
  hash: "#1.1",
  storage: { "expresso-speaker": "open" },
});

before(async () => {
  await import("../src/main.ts");
});

test("the first load opens no window", () => {
  assert.equal(page.opened.length, 0);
});

test("a present view with no speaker view removes the record of an earlier deck", () => {
  page.leave();

  assert.equal(page.storage.size, 0);
});
