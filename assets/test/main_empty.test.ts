import { test, before } from "node:test";
import assert from "node:assert/strict";
import { fakePage, lastPosition } from "./page.ts";
import { load } from "./fixtures.ts";
import { nth } from "./nth.ts";
import { position } from "./messages.ts";

// The present view of a deck with no slide, such as a deck that the user
// renders while the user writes it. No event gives an error. The tests run in
// sequence on the same page.
const page = fakePage([]);
const { body } = page;
const { program } = load("");

before(async () => {
  await import("../src/main.ts");
});

// The keys of a mode of the program.
function keysOf(name: string): string[] {
  const mode = program.modes.find((each) => each.name === name);
  assert.ok(mode, `the program has no mode ${name}`);
  return [...mode.keys.keys()];
}

// Close each mode that a key opened, and show the present view again.
function toPresent(): void {
  if (body.dataset.blank !== undefined || body.dataset.white !== undefined) {
    page.press("q");
  }
  if (body.dataset.help !== undefined) {
    (page.element("help") as unknown as { close: () => void }).close();
  }
  if (body.dataset.overview !== undefined) page.press("o");
  if (body.dataset.menu !== undefined) page.press("m");
  if (body.dataset.view === "handout") page.press("p");
  if (body.dataset.zoom !== undefined) page.press("z");
  assert.equal(body.dataset.view, "present");
  for (const field of ["blank", "white", "help", "overview", "menu", "zoom"]) {
    assert.equal(body.dataset[field], undefined, field);
  }
}

// The speaker view, which `s` opens.
function speaker() {
  return nth(page.opened, 0).window;
}

// The slide and the step of the last message to the speaker view.
function place(): unknown {
  const { slide, step } = lastPosition(speaker()) as Record<string, unknown>;
  return { slide, step };
}

test("s opens the speaker view, and a request gets the position of slide 1, step 1", () => {
  assert.doesNotThrow(() => page.press("s"));
  assert.doesNotThrow(() => page.receive({ expresso: "request" }, speaker()));

  assert.deepEqual(lastPosition(speaker()), position());
});

// The key that opens each mode from the present view.
const OPENERS: [string, string | null][] = [
  ["present", null],
  ["overview", "o"],
  ["menu", "m"],
  ["handout", "p"],
];

for (const [mode, opener] of OPENERS) {
  test(`each key of the mode ${mode} gives no error`, () => {
    for (const key of keysOf(mode)) {
      toPresent();
      if (opener !== null) page.press(opener);
      assert.doesNotThrow(() => page.press(key), `${mode} ${key}`);
    }
    toPresent();
  });
}

test("each key sends the position of slide 1, step 1 to the speaker view", () => {
  const count = speaker().received.length;
  page.press("b");
  page.press("q");

  assert.ok(speaker().received.length > count);
  assert.deepEqual(place(), { slide: 1, step: 1 });
});

test("a click, a click while the zoom is on, and a swipe give no error", () => {
  assert.doesNotThrow(() => page.click(100));
  assert.doesNotThrow(() => page.click(1000));
  page.press("z");
  assert.doesNotThrow(() => page.click({ clientX: 600, clientY: 300 }));
  page.press("z");
  assert.doesNotThrow(() => page.swipe({ x: 100, y: 0 }, { x: 900, y: 0 }));
  assert.doesNotThrow(() => page.swipe({ x: 900, y: 0 }, { x: 100, y: 0 }));
});

test("a fragment and a message of the speaker view give no error", () => {
  for (const hash of ["#2", "#1.1", "#", "#x"]) {
    assert.doesNotThrow(() => page.navigate(hash), hash);
  }
  assert.doesNotThrow(() =>
    page.receive(position({ slide: 2, time: Date.now() + 1 }), speaker()),
  );
  page.press("b");
  assert.deepEqual(place(), { slide: 1, step: 1 });
});

test("the clock of the steps gives no error", () => {
  for (const timer of page.timers) {
    assert.doesNotThrow(timer);
  }
});
