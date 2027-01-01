import { test, before, mock } from "node:test";
import assert from "node:assert/strict";
import { fakePage, lastPosition } from "./page.ts";
import { nth } from "./nth.ts";
import { position } from "./messages.ts";

// The present view of a deck of three slides of one step each, from a file in
// Safari. Safari gives such a document the origin "file://", and it does not
// send a message to the target "file://". The tests run in sequence on the
// same page.
const ORIGIN = "file://";
const page = fakePage([1, 1, 1], { hash: "#2.1", origin: ORIGIN });

mock.timers.enable({ apis: ["Date"], now: 1_000_000 });

before(async () => {
  await import("../src/main.ts");
});

test("a request from the speaker view gets the state with the target origin *", () => {
  page.press("s");
  const speaker = nth(page.opened, 0).window;
  page.receive({ expresso: "request" }, speaker);

  assert.deepEqual(lastPosition(speaker), position({ slide: 2 }));
  assert.ok(speaker.targets.length > 0);
  assert.ok(speaker.targets.every((target) => target === "*"));
});

test("a message from a page of a different origin has no effect", () => {
  const speaker = nth(page.opened, 0).window;
  page.receive(
    position({ slide: 3, time: Date.now() }),
    speaker,
    "https://demo.example",
  );

  assert.equal(page.location.hash, "#2.1");
});
