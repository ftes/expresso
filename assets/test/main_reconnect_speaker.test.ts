import { test, before, mock } from "node:test";
import assert from "node:assert/strict";
import { fakePage, fakeWindow } from "./page.ts";
import { position } from "./messages.ts";

// A speaker view with a stopped clock. The present view asks for its state
// after a reload.
mock.timers.enable({ apis: ["Date"], now: 1_000 });
const opener = fakeWindow();
const page = fakePage([2, 1], {
  search: "?speaker&paused",
  hash: "#1.2",
  opener,
});

before(async () => {
  await import("../src/main.ts");
});

test("the speaker view answers a request of the present view with its state", () => {
  opener.received.length = 0;
  page.receive({ expresso: "request" }, opener);

  assert.equal(opener.received.length, 1);
  const answer = opener.received[0] as ReturnType<typeof position>;
  assert.equal(answer.slide, 1);
  assert.equal(answer.step, 2);
  assert.equal(answer.fields["paused"], true);
});
