import { test, before, mock } from "node:test";
import assert from "node:assert/strict";
import { fakePage, fakeWindow } from "./page.ts";
import { position } from "./messages.ts";

// The present view after a reload, with a speaker view that is open. The
// present view opened that window before the reload, so its opener is the
// page, and the storage of the tab holds the record of the window. The deck
// has two steps of 5 seconds, and the clock of the test starts at 1000.
mock.timers.enable({ apis: ["Date"], now: 1_000 });

const speaker = fakeWindow(null);
speaker.location.href = "http://example.test/?speaker=#1.1";
const page = fakePage([2, 1], {
  hash: "#1.1",
  advance: [5000, null],
  reload: true,
  storage: { "expresso-speaker": "open" },
  windows: { "expresso-speaker": speaker },
});
speaker.opener = globalThis.window;

before(async () => {
  await import("../src/main.ts");
});

test("after a reload, the present view finds the open speaker view and asks for its state", () => {
  assert.equal(page.opened.length, 0);
  assert.deepEqual(speaker.received, [{ expresso: "request" }]);
});

test("the answer of the speaker view gives the stopped clock to the present view", () => {
  page.receive(position({ paused: true, time: Date.now() }), speaker);
  mock.timers.tick(60_000);
  page.timers.forEach((timer) => timer());

  assert.equal(page.location.hash, "#1.1");
});

test("a move of the present view reaches the speaker view", () => {
  page.press("j");

  assert.equal(page.location.hash, "#1.2");
  assert.equal(speaker.received.length, 2);
});

test("a new size of the window goes to the speaker view", () => {
  const before = speaker.received.length;
  page.resize(1440, 900);

  assert.equal(speaker.received.length, before + 1);
  assert.deepEqual(speaker.received[speaker.received.length - 1], {
    expresso: "size",
    width: 1440,
    height: 900,
  });
});

test("the record of the speaker view stays for the next reload", () => {
  page.leave();

  assert.deepEqual([...page.storage.keys()], ["expresso-speaker"]);
});
