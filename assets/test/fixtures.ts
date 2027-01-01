// The fixtures of the tests of the interpreter and of `main.ts`.
//
// The programs come from Elixir, and Node cannot run Elixir. Therefore Git
// holds them in `fixtures/presenter.json`, and `Expresso.Test.PresenterFixtures`
// tells how to write the file again.

import { readFileSync } from "node:fs";
import { parse as parseDeck } from "../src/deck.ts";
import type { Deck } from "../src/deck.ts";
import { follow, fromHash, run } from "../src/interpreter.ts";
import type { Event, Result } from "../src/interpreter.ts";
import { parse as parseProgram } from "../src/program.ts";
import type { Command, Program, Region } from "../src/program.ts";
import type { State } from "../src/state.ts";

type Raw = {
  fields: string[];
  help: [string, [string, string][]][];
  decks: Record<string, { deck: unknown; program: unknown }>;
  cases: {
    deck: string;
    start: unknown[];
    events: unknown[][];
    results: [unknown[], boolean, string[], [string, string] | null][];
  }[];
};

export const raw: Raw = JSON.parse(
  readFileSync(new URL("./fixtures/presenter.json", import.meta.url), "utf8"),
);

// The key of a deck in the fixture file, such as `1,3,2`, `1,2 fade,zoom`,
// `1,3,2 hidden 2` for a deck whose slide 2 is hidden, or `2,1 loop` for a
// deck with the option `loop`. A count `0-3` is a slide with the steps 0 to 3.
export function key(
  counts: readonly (number | string)[],
  kinds: readonly string[] = [],
  hidden: readonly number[] = [],
  loop = false,
) {
  return [
    counts.join(","),
    ...(kinds.length === 0 ? [] : [kinds.join(",")]),
    ...(hidden.length === 0 ? [] : [`hidden ${hidden.join(",")}`]),
    ...(loop ? ["loop"] : []),
  ].join(" ");
}

// The JSON texts of the list of the steps and of the program of a deck, as the
// renderer writes them.
export function texts(name: string): { deck: string; program: string } {
  const found = raw.decks[name];
  if (found === undefined) {
    throw new Error(
      `The fixture file has no deck "${name}". Add it to Expresso.Test.PresenterFixtures.`,
    );
  }
  return {
    deck: JSON.stringify(found.deck),
    program: JSON.stringify(found.program),
  };
}

// The list of the steps and the program of a deck.
export function load(name: string): { deck: Deck; program: Program } {
  const found = texts(name);
  return { deck: parseDeck(found.deck), program: parseProgram(found.program) };
}

// A state from an array of the fixture file.
export function stateOf(values: readonly unknown[]): State {
  return Object.fromEntries(
    raw.fields.map((field, index) => [field, values[index]]),
  ) as State;
}

// One event of the fixture file, through the functions that `main.ts` calls
// for it.
export function apply(
  program: Program,
  deck: Deck,
  state: State,
  event: readonly unknown[],
): Result {
  const [kind, first, second, third] = event;
  switch (kind) {
    case "key":
      return run(program, deck, state, {
        kind: "key",
        key: first as string,
        ...(second === undefined ? {} : { code: second as string }),
      });
    case "click": {
      const input: Event = {
        kind: "click",
        region: first as Region,
        element: second as Command[] | null,
      };
      return run(program, deck, state, input);
    }
    case "swipe":
      return run(program, deck, state, {
        kind: "swipe",
        direction: first as "left" | "right",
      });
    case "hash":
      return {
        state: fromHash(program, state, first as string, deck),
        effects: [],
      };
    case "message": {
      const data = {
        expresso: "position",
        slide: first,
        step: second,
        fields: third,
        scheme: null,
        time: 1,
      };
      return { state: follow(program, state, data, deck), effects: [] };
    }
  }
  throw new Error(`An unknown event: ${String(kind)}`);
}
