// The tests of the code that stays in `state.ts`: the messages between the
// windows and the sources of the click events and the swipe events. The tests
// of the keys and the moves run on the program: `interpreter.test.ts` runs the
// fixtures, and `test/expresso/presenter/` holds the ExUnit tests.

import { test } from "node:test";
import assert from "node:assert/strict";
import {
  accepts,
  current,
  DRIFT,
  fresh,
  isMessage,
  isRequest,
  isSize,
  limit,
  message,
  request,
  size,
  side,
  stamp,
  swipe,
  synced,
} from "../src/state.ts";
import { follow } from "../src/interpreter.ts";
import { decodeMessage } from "../src/schema.ts";
import { at, deckOf } from "./decks.ts";
import { load, raw } from "./fixtures.ts";
import { position } from "./messages.ts";

// The program of the presenter. Each deck of the fixtures has the same `sync`.
const { program } = load(Object.keys(raw.decks)[0] ?? "");

// Three slides. Slide 2 has three steps, and slide 3 has two steps.
const three = deckOf([1, 3, 2]);

test("current returns the entry of the state, and undefined for a deck with no slide", () => {
  assert.deepEqual(current(at(three, 2, 3), three), three.steps[3]);
  assert.equal(current(at(three, 1, 1), deckOf([])), undefined);
});

test("message holds the slide, the step, the fields of sync, the variant and the time", () => {
  assert.deepEqual(
    message(
      program,
      { ...at(three, 2, 3), blank: true, digits: "4" },
      three,
      17,
      "dark",
    ),
    position({ slide: 2, step: 3, blank: true, scheme: "dark", time: 17 }),
  );
});

test("synced is true for a change of the step or of a field of sync only", () => {
  const state = at(three, 2, 1);
  assert.equal(synced(program, state, at(three, 2, 2)), true);
  assert.equal(synced(program, state, { ...state, blank: true }), true);
  assert.equal(synced(program, state, { ...state, undim: true }), true);
  assert.equal(synced(program, state, { ...state, overview: true }), false);
  assert.equal(synced(program, state, { ...state, digits: "2" }), false);
});

test("isMessage accepts only a message of the presenter", () => {
  const good = message(program, at(three, 1, 1), three, 1, null);
  assert.equal(isMessage(good), true);
  const { fields, time, scheme, ...rest } = good;
  const others = [
    null,
    "position",
    { ...good, expresso: "other" },
    { ...good, slide: "1" },
    { ...good, slide: 1.5 },
    { ...rest, time, scheme },
    { ...rest, fields, scheme },
    { ...good, time: "1" },
    { ...good, time: NaN },
    { ...rest, fields, time },
    { ...good, scheme: "sepia" },
    { ...good, fields: { blank: 1 } },
  ];
  for (const data of others) {
    assert.equal(isMessage(data), false, JSON.stringify(data));
  }
});

// A window of a later version of Expresso can send a field of `sync` that this
// window does not know.
test("isMessage accepts a field that the window does not know, and the decoder drops it", () => {
  const good = message(program, at(three, 2, 3), three, 1, null);
  const newer = { ...good, fields: { ...good.fields, color: true } };

  assert.equal(isMessage(newer), true);
  assert.deepEqual(decodeMessage(newer), good);
});

test("follow takes a message with a field that the window does not know", () => {
  const known = position({ slide: 2, step: 3, blank: true });
  const newer = { ...known, fields: { ...known.fields, color: true } };
  const moved = follow(program, at(three, 1, 1), newer, three);

  assert.equal(moved.index, 3);
  assert.equal(moved.blank, true);
});

test("isRequest accepts only a request of the speaker view", () => {
  assert.equal(isRequest(request()), true);
  assert.equal(isRequest({ expresso: "request", other: 1 }), true);
  const good = message(program, at(three, 1, 1), three, 1, null);
  for (const data of [null, "request", {}, { expresso: "other" }, good]) {
    assert.equal(isRequest(data), false, JSON.stringify(data));
  }
});

test("limit keeps a time near the clock, and limits a time far after it", () => {
  assert.equal(limit(500, 1000), 500);
  assert.equal(limit(1000 + DRIFT, 1000), 1000 + DRIFT);
  assert.equal(limit(1e15, 1000), 1000 + DRIFT);
});

test("fresh keeps an own time near the clock, and returns 0 for a time far after it", () => {
  assert.equal(fresh(500, 1000), 500);
  assert.equal(fresh(1000 + DRIFT, 1000), 1000 + DRIFT);
  assert.equal(fresh(1001 + DRIFT, 1000), 0);
});

// A window of the presenter with the rules of `send` and of the message
// handler in `main.ts`. `state` is the step that the window shows.
function windowOf(speaker: boolean) {
  const window = { speaker, time: 0, state: 0 };
  return {
    window,
    send(state: number, now: number) {
      window.time = stamp(fresh(window.time, now), now);
      window.state = state;
      return { state, time: window.time };
    },
    receive(data: { state: number; time: number }, now: number) {
      const incoming = limit(data.time, now);
      if (accepts(fresh(window.time, now), incoming, speaker)) {
        window.time = incoming;
        window.state = data.state;
      }
    },
  };
}

test("after the clock goes back by more than DRIFT, each window takes the next message of the other", () => {
  const present = windowOf(false);
  const speaker = windowOf(true);
  let now = 1_700_000_005_000;
  speaker.receive(present.send(1, now), now);
  present.receive(speaker.send(2, now), now);
  assert.deepEqual([present.window.state, speaker.window.state], [2, 2]);

  now -= 600_000;
  speaker.receive(present.send(3, now), now);
  assert.deepEqual([present.window.state, speaker.window.state], [3, 3]);

  now += 1;
  present.receive(speaker.send(4, now), now);
  assert.deepEqual([present.window.state, speaker.window.state], [4, 4]);
});

test("stamp returns the clock, or one more than the last time", () => {
  assert.equal(stamp(0, 500), 500);
  assert.equal(stamp(500, 500), 501);
  assert.equal(stamp(900, 500), 901);
});

test("accepts takes a newer message, and ignores an older one", () => {
  for (const speaker of [true, false]) {
    assert.equal(accepts(10, 11, speaker), true);
    assert.equal(accepts(10, 9, speaker), false);
  }
});

test("at the same time, the speaker view takes the message and the present view keeps its state", () => {
  assert.equal(accepts(10, 10, true), true);
  assert.equal(accepts(10, 10, false), false);
});

test("side returns the left third, and the right for the rest", () => {
  assert.equal(side(0, 1200), "left_third");
  assert.equal(side(399, 1200), "left_third");
  assert.equal(side(400, 1200), "right");
  assert.equal(side(1199, 1200), "right");
});

test("swipe returns the direction of a swipe, and nothing for a short or vertical movement", () => {
  assert.equal(swipe(-50, 0), "left");
  assert.equal(swipe(80, -30), "right");
  assert.equal(swipe(-49, 0), undefined);
  assert.equal(swipe(60, 60), undefined);
  assert.equal(swipe(0, -200), undefined);
});

test("size gives the message with the size of the present window, and isSize accepts only that", () => {
  assert.deepEqual(size(1920, 1080), {
    expresso: "size",
    width: 1920,
    height: 1080,
  });
  assert.equal(isSize(size(1920, 1080)), true);
  for (const data of [
    null,
    { expresso: "size" },
    { expresso: "size", width: 0, height: 10 },
    { expresso: "size", width: 10, height: -1 },
    { expresso: "size", width: "10", height: 10 },
    { expresso: "request" },
  ]) {
    assert.equal(isSize(data), false, JSON.stringify(data));
  }
});
