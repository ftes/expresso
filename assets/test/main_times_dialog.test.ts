import { test, before } from "node:test";
import assert from "node:assert/strict";
import { fakePage, fakeWindow, SPEAKER_BOX } from "./page.ts";

// The speaker view of a deck with two slides. Slide 1 has two steps. The
// present view opened this window. The dialog of the times covers the page
// of the current step, at `SPEAKER_BOX`. A press, a drag or a click in the
// dialog must not draw, zoom or move the dot. The tests run in sequence on
// the same page.
const opener = fakeWindow();
const page = fakePage([2, 1], { search: "?speaker", hash: "#1.1", opener });

before(async () => {
  await import("../src/main.ts");
});

const times = () =>
  page.element("times") as unknown as { open: boolean; close: () => void };

// A point of the page of the current step, from a part of its width and of
// its height.
function on(x: number, y: number): { x: number; y: number } {
  return {
    x: SPEAKER_BOX.left + x * SPEAKER_BOX.width,
    y: SPEAKER_BOX.top + y * SPEAKER_BOX.height,
  };
}

// The kind of each message that the present view got after `count`.
function sentAfter(count: number): string[] {
  return opener.received
    .slice(count)
    .map((each) => (each as { expresso: string }).expresso);
}

test("a drag in the dialog of the times draws no line", () => {
  page.press("x");
  page.press("e");
  assert.equal(times().open, true);
  const count = opener.received.length;

  page.drag([on(0.2, 0.2), on(0.4, 0.2), on(0.6, 0.4)]);

  assert.deepEqual(sentAfter(count), []);
  assert.deepEqual(page.element("drawing")?.children, []);
  page.press("e");
  page.press("x");
});

test("a move in the dialog of the times does not move the dot", () => {
  page.press("l");
  page.press("e");
  const count = opener.received.length;

  page.point(on(0.5, 0.5));

  assert.deepEqual(sentAfter(count), []);
  assert.equal(page.element("laser")?.dataset.shown, undefined);
  page.press("e");
  page.press("l");
});

test("a click in the dialog of the times does not zoom, and the step stays", () => {
  page.press("z");
  page.press("e");
  const count = opener.received.length;
  const { x, y } = on(0.3, 0.3);

  page.click({ clientX: x, clientY: y, inside: "#times" });

  assert.deepEqual(sentAfter(count), []);
  assert.equal(page.document.documentElement.dataset.zoomed, undefined);
  assert.equal(page.location.hash, "#1.1");
});

test("a click on the backdrop closes the dialog, and it does not zoom", () => {
  // The browser closes the dialog before the click, and the target of the
  // click is the dialog.
  times().close();
  const count = opener.received.length;
  const { x, y } = on(0.3, 0.3);

  page.click({ clientX: x, clientY: y, inside: "#times" });

  assert.deepEqual(sentAfter(count), []);
  assert.equal(page.document.documentElement.dataset.zoomed, undefined);
  assert.equal(page.location.hash, "#1.1");
});

test("a click on the slide zooms again after the dialog closes", () => {
  const count = opener.received.length;
  const { x, y } = on(0.3, 0.3);

  page.click({ clientX: x, clientY: y });

  assert.deepEqual(sentAfter(count), ["zoom"]);
  assert.equal(page.document.documentElement.dataset.zoomed, "");
});
