import { test } from "node:test";
import assert from "node:assert/strict";
import { indexOf, move } from "../src/deck.ts";
import { follow, fromHash, run, toHash } from "../src/interpreter.ts";
import { load } from "./fixtures.ts";
import { deckOf } from "./decks.ts";
import { position } from "./messages.ts";
import { code, missing, rows } from "../src/rehearse.ts";

// Slide 1 has one step, slide 2 has the steps 0 to 3, and slide 3 has two
// steps. The entries have the indexes 0, 1 to 4 and 5 to 6.
const { deck, program } = load("1,0-3,2");
const start = program.state;

function at(index: number) {
  return { ...start, index };
}

test("deckOf makes the deck of the fixture for a deck with a step 0", () => {
  assert.deepEqual(deckOf([1, "0-3", 2]), deck);
});

test("indexOf gives the index of step 0, and undefined for a slide with no step 0", () => {
  assert.equal(indexOf(deck, 2, 0), 1);
  assert.equal(indexOf(deck, 2, 3), 4);
  assert.equal(indexOf(deck, 2, 4), undefined);
  assert.equal(indexOf(deck, 2, -1), undefined);
  assert.equal(indexOf(deck, 1, 0), undefined);
  assert.equal(indexOf(deck, 3, 0), undefined);
  assert.equal(indexOf(deck, 3, 1), 5);
});

test("move goes over the border of two slides through step 0", () => {
  assert.equal(move(deck, 0, 1), 1);
  assert.equal(move(deck, 1, 1), 2);
  assert.equal(move(deck, 4, 1), 5);
  assert.equal(move(deck, 5, -1), 4);
  assert.equal(move(deck, 2, -1), 1);
  assert.equal(move(deck, 1, -1), 0);
  assert.equal(move(deck, 0, -1), undefined);
});

test("fromHash goes to the first step of a slide for an address with no step", () => {
  assert.equal(fromHash(program, start, "#2", deck).index, 1);
  assert.equal(fromHash(program, start, "#3", deck).index, 5);
  assert.equal(fromHash(program, start, "#1", deck).index, 0);
});

test("fromHash reads the step 0, the step 1 and a step past the last step", () => {
  assert.equal(fromHash(program, start, "#2.0", deck).index, 1);
  assert.equal(fromHash(program, start, "#2.1", deck).index, 2);
  assert.equal(fromHash(program, start, "#2.9", deck).index, 4);
});

test("fromHash goes to step 1 for #N.0 on a slide with no step 0", () => {
  assert.equal(fromHash(program, at(4), "#1.0", deck).index, 0);
  assert.equal(fromHash(program, start, "#3.0", deck).index, 5);
  assert.equal(fromHash(program, start, "#3.9", deck).index, 6);
});

test("fromHash makes no change for a slide that the deck does not have", () => {
  assert.equal(fromHash(program, start, "#9", deck), start);
  assert.equal(fromHash(program, start, "#9.0", deck), start);
});

test("toHash writes step 0, and the address leads back to each entry", () => {
  assert.equal(toHash(at(1), deck), "#2.0");
  assert.equal(toHash(at(0), deck), "#1.1");
  deck.steps.forEach((_entry, index) => {
    const back = fromHash(
      program,
      at(index === 0 ? 1 : 0),
      toHash(at(index), deck),
      deck,
    );
    assert.equal(back.index, index, toHash(at(index), deck));
  });
});

test("a click on a slide of the overview goes to its first step", () => {
  const overview = { ...start, overview: true, selected: 2 };
  const result = run(program, deck, overview, { kind: "key", key: "Enter" });

  assert.equal(result.state.index, 1);
  assert.equal(result.state.overview, false);
});

test("a message with step 0 moves the other window", () => {
  const moved = follow(program, start, position({ slide: 2, step: 0 }), deck);

  assert.equal(moved.index, 1);
  assert.equal(toHash(moved, deck), "#2.0");
});

test("a message with step 0 of a slide with no step 0 makes no change", () => {
  assert.equal(
    follow(program, start, position({ slide: 1, step: 0 }), deck),
    start,
  );
});

test("rows keeps the time of step 0, and missing names the real step", () => {
  const table = rows(deckOf(["0-2", 1]), [1000, 2000, 3000, 4000]);

  assert.deepEqual(table[0]?.steps, [1000, 2000, 3000]);
  assert.equal(table[0]?.firstStep, 0);
  assert.equal(
    missing([0, 12_000, 12_000], 0),
    "# Step 0 has no time in the record, and 1 second here.",
  );
  assert.equal(
    missing([12_000, 0, 0], 0),
    "# The steps 1, 2 have no time in the record, and 1 second here.",
  );
});

test("code writes a time for step 0", () => {
  const table = rows(deckOf(["0-2", 1]), [1000, 2000, 3000, 4000]);

  assert.match(code(table), /advance .*1.*2.*3/);
});
