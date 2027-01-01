// The interpreter of the presenter program.
//
// `run` applies one event to a state, with the program of the deck. It does
// these steps:
//
// 1. It finds the first mode whose condition the state matches.
// 2. It finds the commands of the event in that mode.
// 3. It applies the commands to the state, one after the other.
//
// `Expresso.Presenter.Interpreter` is the reference interpreter in Elixir, and
// the tests run the two interpreters on the same fixtures. The functions of this
// module do not touch the document.
//
// The fragment of the address and the messages between the windows do not go
// through the modes. `fromHash` and `follow` go to a slide and a step directly.

import { indexOf, indexOfNumber, move } from "./deck.ts";
import type { Deck, Kind } from "./deck.ts";
import type {
  Builtin,
  Command,
  Direction,
  Field,
  Mode,
  Program,
  Region,
} from "./program.ts";
import { FIELDS } from "./schema.ts";
import { current, isMessage } from "./state.ts";
import type { State } from "./state.ts";

// A key, a click or a swipe. A click holds the commands of the element under
// the click, such as a page of the overview, or `null`.
export type Event =
  | Readonly<{
      kind: "key";
      key: string;
      code?: string;
      // True for a key that the user holds, from the second event on.
      repeat?: boolean;
    }>
  | Readonly<{
      kind: "click";
      region: Region;
      element: readonly Command[] | null;
    }>
  | Readonly<{ kind: "swipe"; direction: Direction }>;

// The state after an event, and the built-in functions that the event calls.
// A state with no change is the same object as the state before the event.
export type Result = Readonly<{ state: State; effects: readonly Builtin[] }>;

function same(a: State, b: State): boolean {
  return FIELDS.every((field) => a[field] === b[field]);
}

function matches(mode: Mode, state: State): boolean {
  return Object.entries(mode.when).every(
    ([field, value]) => state[field as Field] === value,
  );
}

// The first mode whose condition the state matches.
export function modeOf(program: Program, state: State): Mode | undefined {
  return program.modes.find((mode) => matches(mode, state));
}

// The name of the mode under the list of keys. The list of keys shows the rows
// of this mode.
export function helpMode(program: Program, state: State): string | undefined {
  return modeOf(program, { ...state, blank: false, help: false })?.name;
}

// The commands of a key in a mode, or `undefined`. The lookup tries these
// names in order:
//
// 1. The value of `KeyboardEvent.key`, as it is.
// 2. The same value in lower case, when it is one character. Caps Lock and the
//    Shift key give an upper-case letter.
// 3. The Latin letter of `KeyboardEvent.code`, such as `b` for `KeyB`, when
//    the value of the key is not a Latin letter. A Cyrillic layout gives such
//    a value. A Latin layout with another arrangement, such as Dvorak, does
//    not use this step.
function keyed(
  mode: Mode,
  key: string,
  code: string | undefined,
): readonly Command[] | undefined {
  const found = mode.keys.get(key);
  if (found !== undefined || Array.from(key).length !== 1) {
    return found;
  }
  const lower = key.toLowerCase();
  const folded = mode.keys.get(lower);
  if (folded !== undefined || /^[a-z]$/.test(lower)) {
    return folded;
  }
  const letter = /^Key([A-Z])$/.exec(code ?? "")?.[1];
  return letter === undefined ? undefined : mode.keys.get(letter.toLowerCase());
}

// The commands that a held key runs again. They move a step, a slide or a
// cursor, so a held key moves on. `clear` is in the list because the option
// `each` adds it to each key of a mode.
const REPEATED = new Set(["step", "select_by", "move", "clear"]);

// The commands of a held key, from its second event on. A key that moves holds
// its commands. Each other key, and the event that closes a black screen or
// the list of keys, runs no command: a held `b` must not show the black screen
// and close it again, and a held `f` must not switch the full screen on and
// off.
function repeated(commands: readonly Command[]): readonly Command[] {
  return commands.every((each) => REPEATED.has(each[0])) ? commands : [];
}

function commandsOf(mode: Mode, event: Event): readonly Command[] {
  const held = event.kind === "key" && event.repeat === true;
  if (mode.any !== null) {
    return held ? [] : mode.any;
  }
  switch (event.kind) {
    case "key": {
      const commands = keyed(mode, event.key, event.code) ?? mode.other ?? [];
      return held ? repeated(commands) : commands;
    }
    case "click":
      if (mode.element !== null && event.element !== null) {
        return [...mode.element, ...event.element];
      }
      return mode.click.get(event.region) ?? [];
    case "swipe":
      return mode.swipe.get(event.direction) ?? [];
  }
}

// Apply one event to a state.
export function run(
  program: Program,
  deck: Deck,
  state: State,
  event: Event,
): Result {
  const mode = modeOf(program, state);
  if (mode === undefined) {
    return { state, effects: [] };
  }
  let after = state;
  const effects: Builtin[] = [];
  for (const each of commandsOf(mode, event)) {
    if (each[0] === "builtin") {
      effects.push(each[1]);
    } else {
      after = apply(program, deck, after, each, event);
    }
  }
  after = reset(program, state, after);
  return { state: same(state, after) ? state : after, effects };
}

// A change of the step gives each field of the option `reset` its first value.
// Thus the key `d`, which turns off the dimming of code, holds only for the
// step where the presenter pressed it.
function reset(program: Program, before: State, after: State): State {
  if (after.index === before.index) {
    return after;
  }
  const first = Object.fromEntries(
    program.reset.map((field) => [field, program.state[field]]),
  );
  return { ...after, ...first };
}

// Return true when `main.ts` must stop the default operation of the browser:
// the state changed, or the event called a built-in function.
export function prevented(before: State, result: Result): boolean {
  return result.state !== before || result.effects.length > 0;
}

function apply(
  program: Program,
  deck: Deck,
  state: State,
  command: Command,
  event: Event,
): State {
  switch (command[0]) {
    case "set":
      return { ...state, [command[1]]: command[2] };
    case "toggle":
      return { ...state, [command[1]]: !state[command[1]] };
    case "clear":
      return { ...state, [command[1]]: program.state[command[1]] };
    case "assign":
      return { ...state, selected: slideOf(state, deck) };
    case "append":
      return event.kind === "key"
        ? { ...state, digits: state.digits + event.key }
        : state;
    case "step": {
      // A move skips each hidden slide. A move past the first step or the
      // last step of the talk makes no change.
      const index = move(deck, state.index, command[1]);
      return index === undefined ? state : { ...state, index };
    }
    case "goto":
      return command[1] === null ? state : goto(state, command[1], deck);
    case "goto_slide":
      return gotoSlide(
        state,
        command[1] === "selected" ? state.selected : command[1],
        deck,
      );
    case "select":
      return select(state, command[1], deck);
    case "select_by":
      return select(state, state.selected + command[1], deck);
    case "copy":
      return { ...state, [command[1]]: state[command[2]] };
    case "move": {
      // A move past the first step or the last step makes no change.
      const value = state[command[1]] + command[2];
      return value < 0 || value >= deck.steps.length
        ? state
        : { ...state, [command[1]]: value };
    }
    case "go":
      return goto(state, state[command[1]], deck);
    case "go_typed":
      return state.digits === ""
        ? state
        : gotoNumber({ ...state, digits: "" }, Number(state.digits), deck);
    case "builtin":
      return state;
    default: {
      // The type check finds each command that has no branch. The program
      // comes from the renderer with no examination, so a command that the
      // script does not know stops the script at once.
      const unknown: never = command;
      throw new Error(`An unknown command: ${JSON.stringify(unknown)}`);
    }
  }
}

// A move past the first step or the last step makes no change.
function goto(state: State, index: number, deck: Deck): State {
  if (index < 0 || index >= deck.steps.length) {
    return state;
  }
  return { ...state, index };
}

function gotoSlide(state: State, slide: number, deck: Deck): State {
  const index = deck.slides[slide - 1]?.first;
  return index === undefined ? state : { ...state, index };
}

// Go to the first step of the slide of the talk with a number. A hidden slide has no
// number, and a number that no slide has makes no change.
function gotoNumber(state: State, number: number, deck: Deck): State {
  const index = indexOfNumber(deck, number);
  return index === undefined ? state : { ...state, index };
}

// A slide outside the deck makes no change.
function select(state: State, slide: number, deck: Deck): State {
  if (slide < 1 || slide > deck.slides.length) {
    return state;
  }
  return { ...state, selected: slide };
}

// The number of the current slide. A deck with no slide returns 1.
function slideOf(state: State, deck: Deck): number {
  return current(state, deck)?.slide ?? 1;
}

// Go to a slide and a step, and set the fields of a fragment or of a message.
// A change of the step resets the fields of the option `reset` before the
// fields apply. A slide and a step that the deck does not have make no change,
// and the current position with the same fields also makes no change.
function position(
  program: Program,
  state: State,
  slide: number,
  step: number,
  fields: Partial<State>,
  deck: Deck,
): State {
  const index = indexOf(deck, slide, step);
  if (index === undefined) {
    return state;
  }
  const moved = { ...reset(program, state, { ...state, index }), ...fields };
  return same(state, moved) ? state : { ...moved, digits: "" };
}

// The fragment of the address for a state, such as `#4.2` for step 2 of slide
// 4. A reload of the document then shows the same step. A deck with no slide
// returns `#1.1`. A slide with a step 0 returns `#4.0` for that step.
export function toHash(state: State, deck: Deck): string {
  const entry = current(state, deck);
  return `#${entry?.slide ?? 1}.${entry?.step ?? 1}`;
}

// Go to the slide and the step of a fragment. The fragment `#4` is the first
// step of slide 4, and a fragment removes a black or a white screen. A step that the
// slide does not have becomes its nearest step, so `#4.9` on a slide of 3
// steps is step 3 of slide 4, and `#4.0` is step 1 of a slide with no step 0.
// A fragment with a slide that the deck does not have makes no change.
export function fromHash(
  program: Program,
  state: State,
  hash: string,
  deck: Deck,
): State {
  const match = /^#(\d+)(?:\.(\d+))?$/.exec(hash);
  if (match === null) {
    return state;
  }
  const slide = Number(match[1]);
  const found = deck.slides[slide - 1];
  const step = match[2] === undefined ? 0 : Number(match[2]);
  const near =
    found === undefined
      ? step
      : Math.min(
          Math.max(step, found.first_step),
          found.first_step + found.steps - 1,
        );
  return position(
    program,
    state,
    slide,
    near,
    { blank: false, white: false },
    deck,
  );
}

// Go to the position of a message from the other window, and take its fields
// of the option `sync`. Data that is not a message, or that has no slide and
// step of the deck, makes no change. The other fields of the message have no
// effect.
export function follow(
  program: Program,
  state: State,
  data: unknown,
  deck: Deck,
): State {
  if (!isMessage(data)) {
    return state;
  }
  const fields = Object.fromEntries(
    program.sync.flatMap((field) =>
      field in data.fields ? [[field, data.fields[field]]] : [],
    ),
  );
  return position(program, state, data.slide, data.step, fields, deck);
}

// A move to a slide with a higher number goes forward. `slide` and `zoom` use
// the direction, and `fade` does not.
export type Transition = Readonly<{
  kind: Kind;
  direction: "forward" | "back";
}>;

// Tell if a move goes from the last step of the talk to the first step.
function loops(before: State, after: State, deck: Deck): boolean {
  return (
    slideOf(after, deck) < slideOf(before, deck) &&
    deck.steps[before.index]?.next === after.index
  );
}

// The number of the slide that gives the kind of the transition and the mode
// of the morph between two states. `transition` gives the rule.
export function border(before: State, after: State, deck: Deck): number {
  const from = slideOf(before, deck);
  const to = slideOf(after, deck);
  return loops(before, after, deck) ? to : Math.max(from, to);
}

// The transition between two states, or null for no transition. Only a move to
// a different slide in the present view has a transition. A change of the step,
// a black screen, the overview, the menu and the list of keys have no
// transition, because each of the last four covers the slide.
//
// A transition belongs to the border between two slides, so in the two
// directions the kind comes from the slide with the higher number. The style
// sheet plays a move back in reverse. The kind `none` has no transition.
//
// With the option `loop` of the deck, the step after the last step of the
// talk is the first step of the talk. That move goes forward, and its kind
// comes from the slide that it goes to.
export function transition(
  before: State,
  after: State,
  deck: Deck,
): Transition | null {
  const quiet = (state: State) =>
    state.view !== "present" ||
    state.blank ||
    state.overview ||
    state.menu ||
    state.help;
  const from = slideOf(before, deck);
  const to = slideOf(after, deck);
  if (from === to || quiet(before) || quiet(after)) {
    return null;
  }
  const kind: Kind =
    deck.slides[border(before, after, deck) - 1]?.transition ?? "fade";
  if (kind === "none") {
    return null;
  }
  const forward = to > from || loops(before, after, deck);
  return { kind, direction: forward ? "forward" : "back" };
}
