import { test, before, mock } from "node:test";
import assert from "node:assert/strict";
import { fakePage, fakeWindow, lastPosition } from "./page.ts";
import { position } from "./messages.ts";

// The present view after a reload. A speaker view is open, but the present
// view did not open it in this load. It has no partner at the start.
const page = fakePage([1, 1, 1], { hash: "#2.1" });

mock.timers.enable({ apis: ["Date"], now: 1_000_000 });

before(async () => {
  await import("../src/main.ts");
});

// The speaker view that the present view opened before its reload. Its
// opener is the page.
const speaker = fakeWindow(globalThis.window);

test("after a reload, a message of the speaker view makes it the partner of the present view", () => {
  page.receive(position({ slide: 3 }), speaker);
  assert.equal(page.location.hash, "#3.1");
  assert.equal(page.opened.length, 0);

  page.press("k");
  assert.equal(page.location.hash, "#2.1");
  assert.deepEqual(lastPosition(speaker), position({ slide: 2 }));
});

test("a speaker view that made the connection with a message gets a record at once", () => {
  assert.deepEqual([...page.storage.keys()], ["expresso-speaker"]);
});
