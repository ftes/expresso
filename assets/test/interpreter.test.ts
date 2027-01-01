import { test } from "node:test";
import assert from "node:assert/strict";
import {
  border,
  fromHash,
  helpMode,
  prevented,
  run,
  toHash,
  transition,
} from "../src/interpreter.ts";
import type { Command } from "../src/program.ts";
import type { State } from "../src/state.ts";
import { apply, load, raw, stateOf } from "./fixtures.ts";
import { at, deckOf } from "./decks.ts";
import { nth } from "./nth.ts";

test("the TypeScript interpreter returns the result of the Elixir interpreter for each event of the fixtures", () => {
  let events = 0;
  for (const [number, each] of raw.cases.entries()) {
    const { deck, program } = load(each.deck);
    let state = stateOf(each.start);
    for (const [index, event] of each.events.entries()) {
      const result = apply(program, deck, state, event);
      const change = transition(state, result.state, deck);
      const [expected, stopped, effects, kind] = nth(each.results, index);
      const where = `case ${number}, event ${index}: ${JSON.stringify(event)}`;

      assert.deepEqual(result.state, stateOf(expected), where);
      assert.equal(prevented(state, result), stopped, where);
      assert.deepEqual(result.effects, effects, where);
      assert.deepEqual(
        change === null ? null : [change.kind, change.direction],
        kind,
        where,
      );
      state = result.state;
      events++;
    }
  }
  assert.ok(events >= 900, `only ${events} events`);
});

test("run throws for a command that the script does not know", () => {
  const { deck, program } = load("1,2");
  const mode = program.modes.find((each) => each.name === "present");
  assert.ok(mode);
  const broken = {
    ...program,
    modes: [{ ...mode, other: [["jump", 1]] as unknown as Command[] }],
  };

  assert.throws(
    () => run(broken, deck, program.state, { kind: "key", key: "q" }),
    { message: 'An unknown command: ["jump",1]' },
  );
});

test("a state with no change is the same object", () => {
  const { deck, program } = load("1,2");
  const state = program.state;
  const result = run(program, deck, state, { kind: "key", key: "q" });

  assert.equal(result.state, state);
  assert.equal(prevented(state, result), false);
});

test("j at the last step and k at the first step keep the cursor of the menu", () => {
  const { deck, program } = load("1,2");
  assert.equal(deck.steps.length, 3);
  const menu = { ...program.state, menu: true };
  const cursor = (state: State, key: string) =>
    run(program, deck, state, { kind: "key", key }).state.cursor;

  const last = { ...menu, cursor: 2 };
  assert.equal(run(program, deck, last, { kind: "key", key: "j" }).state, last);
  const first = { ...menu, cursor: 0 };
  assert.equal(
    run(program, deck, first, { kind: "key", key: "k" }).state,
    first,
  );
  assert.equal(cursor({ ...menu, cursor: 1 }, "k"), 0);
  assert.equal(cursor({ ...menu, cursor: 1 }, "j"), 2);
});

test("toHash returns the slide and the step, and #1.1 for a deck with no slide", () => {
  const { deck, program } = load("1,2");
  assert.equal(toHash({ ...program.state, index: 2 }, deck), "#2.2");

  const empty = load("");
  assert.equal(toHash(empty.program.state, empty.deck), "#1.1");
});

// The fixture decks have 8 slides or less, so this deck gives a slide and a
// step of two digits. Slide 3 has 12 steps, and slide 12 has 3 steps.
test("fromHash goes to a slide and a step of two digits", () => {
  const deck = deckOf([1, 1, 12, 1, 1, 1, 1, 1, 1, 1, 1, 3]);
  const { program } = load("1,2");
  const start = at(deck, 1, 1);

  for (const [hash, slide, step] of [
    ["#12", 12, 1],
    ["#12.3", 12, 3],
    ["#3.10", 3, 10],
  ] as const) {
    assert.deepEqual(
      fromHash(program, start, hash, deck),
      at(deck, slide, step),
      hash,
    );
  }
  assert.equal(fromHash(program, start, "##12", deck), start);
});

test("helpMode returns the mode under the list of keys", () => {
  const { program } = load("1,2");
  const help = { ...program.state, help: true };

  assert.equal(helpMode(program, help), "present");
  assert.equal(helpMode(program, { ...help, view: "speaker" }), "speaker");
  assert.equal(helpMode(program, { ...help, overview: true }), "overview");
});

test("a black screen, the overview, the menu and the list of keys have no transition", () => {
  const { deck, program } = load("1,2");
  const before = program.state;
  const after = { ...program.state, index: 1 };
  assert.deepEqual(transition(before, after, deck), {
    kind: "fade",
    direction: "forward",
  });

  for (const field of ["blank", "overview", "menu", "help"] as const) {
    const covered = (state: State) => ({ ...state, [field]: true });
    assert.equal(transition(covered(before), after, deck), null, field);
    assert.equal(transition(before, covered(after), deck), null, field);
  }
});

test("border returns the slide with the higher number, in the two directions", () => {
  const deck = deckOf([1, 1, 1], { kinds: ["fade", "slide", "zoom"] });

  assert.equal(border(at(deck, 1, 1), at(deck, 2, 1), deck), 2);
  assert.equal(border(at(deck, 2, 1), at(deck, 1, 1), deck), 2);
  assert.equal(border(at(deck, 3, 1), at(deck, 1, 1), deck), 3);
});

test("the loop from the last step to the first step has the border of slide 1", () => {
  const deck = deckOf([1, 1, 1], {
    kinds: ["zoom", "fade", "slide"],
    loop: true,
  });
  const last = at(deck, 3, 1);
  const first = at(deck, 1, 1);

  assert.equal(border(last, first, deck), 1);
  assert.deepEqual(transition(last, first, deck), {
    kind: "zoom",
    direction: "forward",
  });
});

test("an upper-case letter runs the commands of the lower-case letter", () => {
  const { deck, program } = load("1,2");
  const state = program.state;
  const plain = run(program, deck, state, { kind: "key", key: "b" });

  assert.notEqual(plain.state, state);
  assert.deepEqual(run(program, deck, state, { kind: "key", key: "B" }), plain);
});

test("a letter of another script runs the commands of the letter of the key code", () => {
  const { deck, program } = load("1,2");
  const state = program.state;
  const plain = run(program, deck, state, { kind: "key", key: "b" });

  for (const key of ["и", "И"]) {
    const input = { kind: "key", key, code: "KeyB" } as const;
    assert.deepEqual(run(program, deck, state, input), plain);
  }
});

test("the key code does not change a Latin letter or a key with no binding", () => {
  const { deck, program } = load("1,2");
  const state = program.state;
  const unbound = run(program, deck, state, { kind: "key", key: "q" });

  // A Dvorak layout sends `c` for the physical key `KeyJ`.
  const dvorak = { kind: "key", key: "c", code: "KeyJ" } as const;
  assert.deepEqual(
    run(program, deck, state, dvorak),
    run(program, deck, state, { kind: "key", key: "c" }),
  );
  const other = { kind: "key", key: "Ж", code: "Semicolon" } as const;
  assert.deepEqual(run(program, deck, state, other), unbound);
  const named = { kind: "key", key: "Tab", code: "KeyB" } as const;
  assert.deepEqual(
    run(program, deck, state, named),
    run(program, deck, state, { kind: "key", key: "Tab" }),
  );
});

test("the key code gives a letter only for a key that is not a Latin letter and has no binding", () => {
  const { deck, program } = load("1,2");
  const state = program.state;
  const plain = run(program, deck, state, { kind: "key", key: "b" });
  const unbound = run(program, deck, state, { kind: "key", key: "Ж" });

  assert.notDeepEqual(plain, unbound);
  // The lower case of `İ` is two characters, and it is not a Latin letter.
  const dotted = { kind: "key", key: "İ", code: "KeyB" } as const;
  assert.deepEqual(run(program, deck, state, dotted), plain);
  // An upper-case Latin letter with no binding does not use the key code.
  const upper = { kind: "key", key: "Q", code: "KeyB" } as const;
  assert.deepEqual(
    run(program, deck, state, upper),
    run(program, deck, state, { kind: "key", key: "q" }),
  );
  // Only a whole code, `Key` and one capital letter, gives a letter.
  for (const code of ["KeyBx", "xKeyB", "Key", "Keyb", "Digit1"]) {
    const input = { kind: "key", key: "Ж", code } as const;
    assert.deepEqual(run(program, deck, state, input), unbound, code);
  }
});

test("the lower case of a key with a binding wins over the key code, also for a letter of another script", () => {
  const { deck, program } = load("1,2");
  const mode = program.modes.find((each) => each.name === "present");
  assert.ok(mode);
  const keys = new Map(mode.keys);
  keys.set("ж", [["goto", 2]]);
  const bound = { ...program, modes: [{ ...mode, keys }] };
  const input = { kind: "key", key: "Ж", code: "KeyB" } as const;

  assert.equal(run(bound, deck, program.state, input).state.index, 2);
});

test("the commands goto and go refuse an index outside the deck", () => {
  const { deck, program } = load("1,2");
  const mode = program.modes.find((each) => each.name === "present");
  assert.ok(mode);
  const last = deck.steps.length - 1;
  const state = program.state;
  const index = (value: number, name: "goto" | "go"): number => {
    const found = {
      ...program,
      modes: [{ ...mode, other: [[name, value]] as Command[] }],
    };
    return run(found, deck, state, { kind: "key", key: "q" }).state.index;
  };

  assert.equal(index(last, "goto"), last);
  assert.equal(index(deck.steps.length, "goto"), state.index);
  assert.equal(index(-1, "goto"), state.index);
  assert.equal(index(0, "goto"), 0);
  assert.equal(index(2, "goto"), 2);
});

test("a repeat of a key that toggles or opens something makes no change", () => {
  const { deck, program } = load("1,2");
  const state = program.state;

  for (const key of ["b", "w", "l", "x", "z", "d", "g", "o", "m", "f"]) {
    const result = run(program, deck, state, {
      kind: "key",
      key,
      repeat: true,
    });
    assert.equal(result.state, state, key);
    assert.deepEqual(result.effects, [], key);
    assert.equal(prevented(state, result), false, key);
  }
});

test("a repeat does not close a black screen, and the first press does", () => {
  const { deck, program } = load("1,2");
  const blank = run(program, deck, program.state, { kind: "key", key: "b" });

  assert.equal(blank.state.blank, true);
  const again = run(program, deck, blank.state, {
    kind: "key",
    key: "b",
    repeat: true,
  });
  assert.equal(again.state, blank.state);
  const first = run(program, deck, blank.state, { kind: "key", key: "b" });
  assert.equal(first.state.blank, false);
});

test("a repeat of a key of the step moves the step again", () => {
  const { deck, program } = load("1,2");
  const state = program.state;

  for (const key of ["j", "ArrowRight", " ", "PageDown"]) {
    const input = { kind: "key", key, repeat: true } as const;
    const result = run(program, deck, state, input);
    assert.equal(result.state.index, state.index + 1, key);
    assert.equal(result.state.digits, "", key);
  }
  const back = run(
    program,
    deck,
    { ...state, index: 2 },
    {
      kind: "key",
      key: "k",
      repeat: true,
    },
  );
  assert.equal(back.state.index, 1);
});

test("a repeat of a key in the overview and in the menu moves the cursor", () => {
  const { deck, program } = load("1,2");
  const overview = run(program, deck, program.state, { kind: "key", key: "o" });
  const next = run(program, deck, overview.state, {
    kind: "key",
    key: "j",
    repeat: true,
  });
  assert.equal(next.state.selected, overview.state.selected + 1);
  const left = run(program, deck, overview.state, {
    kind: "key",
    key: "o",
    repeat: true,
  });
  assert.equal(left.state, overview.state);
  const menu = run(program, deck, program.state, { kind: "key", key: "m" });
  const down = run(program, deck, menu.state, {
    kind: "key",
    key: "j",
    repeat: true,
  });
  assert.equal(down.state.cursor, menu.state.cursor + 1);
});
