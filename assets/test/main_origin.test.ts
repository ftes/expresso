import { test, before, mock } from "node:test";
import assert from "node:assert/strict";
import { fakePage, fakeWindow, lastPosition } from "./page.ts";
import { position } from "./messages.ts";

// The present view of a deck of three slides of one step each, from a web
// server. After a reload, it has no partner. The tests run in sequence on the
// same page.
const ORIGIN = "https://deck.example";
const OTHER = "https://demo.example";
const page = fakePage([1, 1, 1], { hash: "#2.1", origin: ORIGIN });

mock.timers.enable({ apis: ["Date"], now: 1_000_000 });

before(async () => {
  await import("../src/main.ts");
});

// The window of the speaker view. Its `opener` is the present view. A click
// on a link can load a page of a different site into it.
const speaker = fakeWindow((globalThis as { window?: unknown }).window);

test("a message from a page of a different origin in the speaker window has no effect", () => {
  page.receive({ expresso: "request" }, speaker, OTHER);
  page.receive(position({ slide: 3, blank: true, time: 1e15 }), speaker, OTHER);
  page.receive(
    { expresso: "zoom", area: { x: 0, y: 0, width: 0.5, height: 0.5 } },
    speaker,
    OTHER,
  );

  assert.equal(page.location.hash, "#2.1");
  assert.equal(page.body.dataset.blank, undefined);
  assert.equal(page.document.documentElement.dataset.zoomed, undefined);
  assert.deepEqual(speaker.received, []);
});

test("a request from the speaker view gets the state, only for the origin of the document", () => {
  page.receive({ expresso: "request" }, speaker, ORIGIN);

  assert.deepEqual(lastPosition(speaker), position({ slide: 2 }));
  assert.deepEqual(speaker.received[0], {
    expresso: "size",
    width: 1200,
    height: 600,
  });
  assert.ok(speaker.targets.length > 0);
  assert.ok(speaker.targets.every((target) => target === ORIGIN));
});

test("a message from a different origin has no effect after the connection", () => {
  page.receive(position({ slide: 3, time: Date.now() }), speaker, OTHER);

  assert.equal(page.location.hash, "#2.1");
});

test("a message from the speaker view moves the present view", () => {
  page.receive(position({ slide: 3, time: Date.now() }), speaker, ORIGIN);

  assert.equal(page.location.hash, "#3.1");
});

test("each message to the speaker view has the origin of the document as its target", () => {
  page.press("k");
  page.press("j");

  assert.ok(speaker.targets.length > 1);
  assert.ok(speaker.targets.every((target) => target === ORIGIN));
});
