// The program of the presenter.
//
// `Expresso.Presenter.Program` writes the program of the deck as JSON into the
// element `script#expresso-program`, and `dom.ts` reads it at load.
// `interpreter.ts` runs it. This module only reads the program, and it does not
// touch the document.
//
// The renderer writes the program and this script into the same document, so
// the script trusts the program and does not examine it. The tests examine
// each program that they make with `assets/test/validate.ts`, and the Spark
// verifiers examine the definition when it compiles.
//
// `Expresso.Presenter.Definition` tells what each mode and each command does.

import {
  fromWrittenAttribute,
  fromWrittenMark,
  fromWrittenProperty,
} from "./schema.ts";
import type {
  Attribute,
  Command,
  Commands,
  Mark,
  Property,
  WrittenLinks,
  WrittenMode,
  WrittenProgram,
} from "./schema.ts";

// `schema.ts` declares the types of the values that the renderer writes.
export type { Builtin, Command, Direction, Field, Region } from "./schema.ts";

// A mode of the program. The interpreter uses the first mode whose `when`
// matches the state. `any` holds the commands of each event of the mode.
// `other` holds the commands of a key with no binding. `element` holds the
// commands that go in front of the commands of an element under a click, or
// `null` when the mode does not run the commands of an element.
export type Mode = Readonly<{
  name: string;
  when: WrittenMode["when"];
  any: readonly Command[] | null;
  other: readonly Command[] | null;
  element: readonly Command[] | null;
  keys: ReadonlyMap<string, readonly Command[]>;
  click: ReadonlyMap<string, readonly Command[]>;
  swipe: ReadonlyMap<string, readonly Command[]>;
}>;

// A projection writes a part of the state to the document, and
// `Expresso.Presenter.Projection` tells what each kind does. An attribute
// writes a field on the `body`, and with `flag` it is present only while the
// field is true. A property writes a value of the current entry into a custom
// property of the `body`. A mark writes an attribute on each element of a
// selector whose `data-slide` or `data-index` agrees with a field plus an
// offset. An offset of a `data-index` counts the steps of the talk, so it
// skips each hidden slide. With `scroll`, `dom.ts` scrolls the first marked
// element into the view of its container. `schema.ts` declares `Attribute`, `Property` and
// `Mark`, and their forms give the order of their values.
export type { Attribute, Mark, Property } from "./schema.ts";
export type Projections = Readonly<{
  attributes: readonly Attribute[];
  properties: readonly Property[];
  marks: readonly Mark[];
}>;

// `sync` holds the fields that a message to the other window holds, after the
// slide and the step. `reset` holds the fields that take their first value
// again at each change of the step.
export type Program = Readonly<{
  state: WrittenProgram["state"];
  sync: WrittenProgram["sync"];
  reset: WrittenProgram["reset"];
  modes: readonly Mode[];
  project: Projections;
}>;

// The pairs of events and commands of a mode, as the renderer writes them. Each
// pair holds each event that has the same commands.
type Pairs = WrittenMode["keys" | "click" | "swipe"];

function map(pairs: Pairs): ReadonlyMap<string, readonly Command[]> {
  return new Map(
    pairs.flatMap(([events, commands]) =>
      events.map((event) => [event, commands] as const),
    ),
  );
}

// Make maps of the pairs and objects of the projections. `parse` reads the
// text, and the tests read a program that `decodeWrittenProgram` returns.
export function fromWritten({
  state,
  sync,
  reset,
  modes,
  project,
}: WrittenProgram): Program {
  return {
    state,
    sync,
    reset,
    modes: modes.map((mode) => ({
      ...mode,
      keys: map(mode.keys),
      click: map(mode.click),
      swipe: map(mode.swipe),
    })),
    project: {
      attributes: project.attributes.map(fromWrittenAttribute),
      properties: project.properties.map(fromWrittenProperty),
      marks: project.marks.map(fromWrittenMark),
    },
  };
}

// Read the JSON text of the program.
export function parse(source: string): Program {
  return fromWritten(JSON.parse(source) as WrittenProgram);
}

// Read the JSON text of the commands of an element, such as a page of the
// overview. The renderer writes them in the attribute `data-commands`.
export function commands(source: string): Commands {
  return JSON.parse(source) as Commands;
}

// Read the JSON text of the commands of the links of the `goto` option. The
// renderer writes them into the element `expresso-links`.
export function links(source: string): WrittenLinks {
  return JSON.parse(source) as WrittenLinks;
}
