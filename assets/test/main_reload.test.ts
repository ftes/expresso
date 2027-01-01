import { test, before } from "node:test";
import assert from "node:assert/strict";
import { fakePage, fakeWindow, lastPosition } from "./page.ts";
import { position } from "./messages.ts";

// The present view of three slides of one step each, after a reload. The
// speaker view opened before the reload, after `t`, so its address gives the
// dark variant. The tests run in sequence on the same page.
const address = "file:///deck.html?speaker=&scheme=dark#2.1";
const speaker = fakeWindow();
speaker.location.href = address;
const page = fakePage([1, 1, 1], {
  hash: "#2.1",
  windows: { "expresso-speaker": speaker },
});

// The present view opened the speaker view before the reload, and the
// `opener` of a window stays after a reload of its opener.
speaker.opener = (globalThis as unknown as { window: unknown }).window;

before(async () => {
  await import("../src/main.ts");
});

test("s after a reload finds the open speaker view, and does not load it again", () => {
  assert.equal(page.press("s"), true);

  assert.deepEqual(page.opened, []);
  assert.equal(speaker.location.href, address);
  assert.equal(speaker.focused, 1);
  assert.deepEqual(lastPosition(speaker), position({ slide: 2 }));
});

test("the speaker view that s found moves the present view", () => {
  page.receive(position({ slide: 3, time: Date.now() + 1 }), speaker);

  assert.equal(page.location.hash, "#3.1");
});

test("a second s shows the speaker view again, and does not load it again", () => {
  page.press("s");

  assert.deepEqual(page.opened, []);
  assert.equal(speaker.location.href, address);
  assert.equal(speaker.focused, 2);
});
