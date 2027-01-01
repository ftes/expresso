import { test, before } from "node:test";
import assert from "node:assert/strict";
import { fakePage } from "./page.ts";
import { nth } from "./nth.ts";

// A deck with two slides and three steps. The tests run in sequence on the same
// page.
const page = fakePage([1, 2]);

before(async () => {
  await import("../src/main.ts");
});

test("a held b shows the black screen once", () => {
  assert.equal(page.press("b"), true);
  assert.equal(page.body.dataset.blank, "true");

  assert.equal(page.press({ key: "b", repeat: true }), true);
  assert.equal(page.press({ key: "b", repeat: true }), true);
  assert.equal(page.body.dataset.blank, "true");

  page.press("b");
  assert.equal(page.body.dataset.blank, undefined);
});

test("a held f switches the full screen on once", async () => {
  page.press("f");
  await Promise.resolve();
  assert.equal(page.fullscreen, true);

  page.press({ key: "f", repeat: true });
  await Promise.resolve();
  page.press({ key: "f", repeat: true });
  await Promise.resolve();

  assert.equal(page.fullscreen, true);
});

test("a held next key keeps moving the step", () => {
  page.press("Home");
  page.press({ key: "j", repeat: true });
  page.press({ key: "j", repeat: true });

  assert.equal(nth(page.slides, 1).dataset.step, "2");
  assert.equal(page.location.hash, "#2.2");
});
