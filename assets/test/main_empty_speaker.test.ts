import { test, before } from "node:test";
import assert from "node:assert/strict";
import { fakePage, fakeWindow, last } from "./page.ts";
import { load } from "./fixtures.ts";
import { position } from "./messages.ts";

// The speaker view of a deck with no slide. The present view opened this
// window. No key gives an error, and each message to the present view holds
// slide 1, step 1. The tests run in sequence on the same page.
const opener = fakeWindow();
const page = fakePage([], { search: "?speaker", opener });
const { body } = page;
const { program } = load("");

before(async () => {
  await import("../src/main.ts");
});

// The keys of the mode `speaker` of the program.
const mode = program.modes.find((each) => each.name === "speaker");

test("each key of the mode speaker gives no error", () => {
  assert.ok(mode, "the program has no mode speaker");
  for (const key of mode.keys.keys()) {
    // Close each mode that the key before opened.
    if (body.dataset.blank !== undefined || body.dataset.white !== undefined) {
      page.press("q");
    }
    if (body.dataset.help !== undefined) {
      (page.element("help") as unknown as { close: () => void }).close();
    }
    if (body.dataset.overview !== undefined) page.press("o");
    if (body.dataset.menu !== undefined) page.press("m");
    assert.equal(body.dataset.view, "speaker");
    assert.doesNotThrow(() => page.press(key), key);
  }
});

test("a key sends the position of slide 1, step 1 to the present view", () => {
  const count = opener.received.length;
  page.press("b");

  assert.ok(opener.received.length > count);
  const { slide, step } = last(opener) as Record<string, unknown>;
  assert.deepEqual({ slide, step }, { slide: 1, step: 1 });
});

test("a message of the present view and the clock of the timer give no error", () => {
  assert.doesNotThrow(() =>
    page.receive(position({ slide: 2, time: Date.now() + 1 }), opener),
  );
  for (const timer of page.timers) {
    assert.doesNotThrow(timer);
  }
});
