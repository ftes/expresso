import { test, before } from "node:test";
import assert from "node:assert/strict";
import { fakePage, fakeWindow, lastPosition } from "./page.ts";
import { position } from "./messages.ts";

// The present view after a reload, in a browser that refuses the storage, such
// as in a frame with a sandbox. The speaker view is open.
const speaker = fakeWindow();
speaker.location.href = "http://example.test/?speaker=#1.1";
const page = fakePage([2, 1], {
  hash: "#1.1",
  reload: true,
  storage: null,
  windows: { "expresso-speaker": speaker },
});
speaker.opener = globalThis.window;

before(async () => {
  await import("../src/main.ts");
});

test("a reload with no storage does not search for the speaker view", () => {
  assert.equal(page.location.hash, "#1.1");
  assert.deepEqual(speaker.received, []);
});

test("a reload with no storage makes no error", () => {
  page.leave();
});

test("s finds the open speaker view with no storage", () => {
  page.press("s");

  assert.equal(page.opened.length, 0);
  assert.deepEqual(lastPosition(speaker), position({ step: 1 }));
});
