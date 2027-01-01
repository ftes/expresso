import { test, before } from "node:test";
import assert from "node:assert/strict";
import { fakePage } from "./page.ts";

// The present view after a reload, with no speaker view and no record of one.
// The tests run in sequence on the same page.
const page = fakePage([2, 1], { hash: "#1.1", reload: true });

before(async () => {
  await import("../src/main.ts");
});

test("a reload with no speaker view opens no window", () => {
  assert.equal(page.opened.length, 0);
});

test("a present view with no speaker view leaves no record", () => {
  page.leave();

  assert.equal(page.storage.size, 0);
});

// WebKit gives no event `pagehide` when the reload comes before the event
// `load`, so the record must not wait for the event.
test("s makes a record of the speaker view at once", () => {
  page.press("s");

  assert.deepEqual([...page.storage.keys()], ["expresso-speaker"]);
});

test("the record stays when the present view goes away before the first message", () => {
  page.leave();

  assert.deepEqual([...page.storage.keys()], ["expresso-speaker"]);
});

test("a present view removes the record after the presenter closed the speaker view", () => {
  page.opened[0]?.window.close();
  page.leave();

  assert.equal(page.storage.size, 0);
});
