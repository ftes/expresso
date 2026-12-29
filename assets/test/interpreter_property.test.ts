// The properties of the TypeScript interpreter on random events over the
// fixture decks. `test/expresso/presenter/interpreter_property_test.exs` holds
// these properties and more for the Elixir interpreter.

import { test } from "node:test";
import assert from "node:assert/strict";
import * as fc from "fast-check";
import { fromHash, toHash } from "../src/interpreter.ts";
import type { Deck } from "../src/deck.ts";
import type { Program } from "../src/program.ts";
import type { State } from "../src/state.ts";
import { apply, load, raw } from "./fixtures.ts";
import { nth } from "./nth.ts";
import { RUNS } from "./property.ts";

// Each fixture deck with one step or more.
const decks = new Map(
  Object.keys(raw.decks)
    .map((name) => [name, load(name)] as const)
    .filter(([, { deck }]) => deck.steps.length > 0),
);

function deckOf(name: string) {
  const found = decks.get(name);
  assert.ok(found, `no deck "${name}"`);
  return found;
}

// The key that opens the menu, the keys that move one step, and the keys that
// go to the first and the last step. They come more frequently, so that the
// cursor of the menu gets to its edges.
const EDGES = ["m", "j", "k", "Home", "End"];

// Some keys with no binding.
const UNBOUND = ["q", "Tab", "F5", "Shift"];

// A slide number or a step number, inside and outside the deck.
function near(maximum: number) {
  return fc.integer({ min: -1, max: maximum + 2 });
}

const FRAGMENT = /^#(\d+)(?:\.(\d+))?$/;

function fragment(deck: Deck) {
  return fc.oneof(
    fc.string({ maxLength: 6 }),
    near(deck.slides.length).map((slide) => `#${slide}`),
    fc
      .tuple(near(deck.slides.length), near(6))
      .map(([slide, step]) => `#${slide}.${step}`),
  );
}

// A key, a click, a swipe, a fragment or a message, as the fixture file
// writes it. A click on an element holds the commands of a page of the
// overview or of a row of the menu.
function event(program: Program, deck: Deck) {
  const keys = [
    ...new Set(program.modes.flatMap((mode) => [...mode.keys.keys()])),
  ];
  const slides = deck.slides.length;
  return fc.oneof(
    { weight: 8, arbitrary: fc.constantFrom(...keys).map((k) => ["key", k]) },
    {
      weight: 4,
      arbitrary: fc.constantFrom(...EDGES).map((k) => ["key", k]),
    },
    {
      weight: 1,
      arbitrary: fc.constantFrom(...UNBOUND).map((k) => ["key", k]),
    },
    // A letter key with Caps Lock, and on a Cyrillic layout.
    {
      weight: 2,
      arbitrary: fc
        .constantFrom(...keys.filter((k) => /^[a-z]$/.test(k)))
        .chain(
          (k) =>
            fc.constantFrom(
              ["key", k.toUpperCase()],
              ["key", "я", `Key${k.toUpperCase()}`],
            ) as fc.Arbitrary<string[]>,
        ),
    },
    {
      weight: 1,
      arbitrary: fc
        .constantFrom("right", "left_third")
        .map((region) => ["click", region, null]),
    },
    {
      weight: 1,
      arbitrary: fc
        .constantFrom("left", "right")
        .map((direction) => ["swipe", direction]),
    },
    {
      weight: 1,
      arbitrary: near(slides).map((slide) => [
        "click",
        "right",
        [
          ["goto_slide", slide],
          ["set", "overview", false],
        ],
      ]),
    },
    {
      weight: 1,
      arbitrary: fc.nat({ max: deck.steps.length - 1 }).map((index) => [
        "click",
        "right",
        [
          ["goto", index],
          ["set", "menu", false],
        ],
      ]),
    },
    { weight: 1, arbitrary: fragment(deck).map((hash) => ["hash", hash]) },
    {
      weight: 1,
      arbitrary: fc
        .tuple(
          near(slides),
          near(6),
          fc.record(
            Object.fromEntries(
              program.sync.map((field) => [field, fc.boolean()]),
            ),
          ),
        )
        .map(([slide, step, fields]) => ["message", slide, step, fields]),
    },
  );
}

type Walk = [string, "present" | "speaker", unknown[][]];

// The name of a deck, a view and 0 to 60 events. A test runs the events from
// the first state of the view, so a failure shows the events. Without
// `size: "max"`, fast-check makes approximately 10 events or fewer.
const walk: fc.Arbitrary<Walk> = fc
  .constantFrom(...decks.keys())
  .chain((name) => {
    const { deck, program } = deckOf(name);
    return fc.tuple(
      fc.constant(name),
      fc.constantFrom("present" as const, "speaker" as const),
      fc.array(event(program, deck), { maxLength: 60, size: "max" }),
    );
  });

// The deck, the program and each state of a walk, from the first state to the
// last state.
function reach([name, view, events]: Walk) {
  const { deck, program } = deckOf(name);
  const states: State[] = [{ ...program.state, view }];
  for (const each of events) {
    states.push(
      apply(program, deck, nth(states, states.length - 1), each).state,
    );
  }
  return { deck, program, states, state: nth(states, states.length - 1) };
}

// A later `m` copies the index into the cursor, so the test examines each
// state and not only the last state.
test("each reachable state stays inside the deck", async () => {
  await fc.assert(
    fc.property(walk, (input) => {
      const { deck, states } = reach(input);
      const last = deck.steps.length - 1;
      for (const [event, state] of states.entries()) {
        const where = `after event ${event}`;
        assert.ok(Number.isInteger(state.index), where);
        assert.ok(state.index >= 0 && state.index <= last, where);
        assert.ok(Number.isInteger(state.cursor), where);
        assert.ok(state.cursor >= 0 && state.cursor <= last, where);
        assert.ok(
          state.selected >= 1 && state.selected <= deck.slides.length,
          where,
        );
        assert.match(state.digits, /^\d*$/, where);
      }
    }),
    { numRuns: RUNS },
  );
});

test("the fragment of a reachable state goes to the step of that state", async () => {
  await fc.assert(
    fc.property(walk, (input) => {
      const { deck, program, state } = reach(input);
      const read = fromHash(program, program.state, toHash(state, deck), deck);
      assert.equal(read.index, state.index);
    }),
    { numRuns: RUNS },
  );
});

test("a fragment that is not #slide or #slide.step makes no change", async () => {
  const text = fc
    .array(fc.constantFrom("#", ".", "0", "1", "2", "9", "x", " ", "-"), {
      maxLength: 7,
    })
    .map((parts) => parts.join(""))
    .filter((hash) => !FRAGMENT.test(hash));
  await fc.assert(
    fc.property(walk, text, (input, hash) => {
      const { deck, program, state } = reach(input);
      assert.equal(fromHash(program, state, hash, deck), state);
    }),
    { numRuns: RUNS },
  );
});
