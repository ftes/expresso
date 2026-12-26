// The types and the decoders of the values that Elixir writes for the script,
// and the constants of the script.
//
// `Expresso.Test.SchemaWriter` writes this file from the forms of
// `Expresso.Presenter.Schema`. Do not change it by hand. After a change of a
// form, write the file again:
//
//     EXPRESSO_SCHEMA=write mix test test/expresso/presenter/schema_test.exs

import {
  boolean,
  integer,
  list,
  literal,
  nullable,
  number,
  object,
  oneOf,
  openObject,
  openPartial,
  partial,
  string,
  tuple,
  union,
} from "./decode.ts";
import type { Decoder } from "./decode.ts";

// A view of the presenter.
export type View = "present" | "handout" | "speaker";
export const VIEWS: readonly View[] = ["present", "handout", "speaker"];
export const decodeView: Decoder<View> = /* @__PURE__ */ oneOf(VIEWS);

// A field of the state.
export type Field = "index" | "view" | "blank" | "white" | "digits" | "help" | "progress" | "every" | "overview" | "selected" | "undim" | "menu" | "cursor" | "laser" | "draw" | "highlighter" | "zoom" | "paused";
export const FIELDS: readonly Field[] = ["index", "view", "blank", "white", "digits", "help", "progress", "every", "overview", "selected", "undim", "menu", "cursor", "laser", "draw", "highlighter", "zoom", "paused"];
export const decodeField: Decoder<Field> = /* @__PURE__ */ oneOf(FIELDS);

// A field of the state that holds true or false.
export type BooleanField = "blank" | "white" | "help" | "progress" | "every" | "overview" | "undim" | "menu" | "laser" | "draw" | "highlighter" | "zoom" | "paused";
export const BOOLEAN_FIELDS: readonly BooleanField[] = ["blank", "white", "help", "progress", "every", "overview", "undim", "menu", "laser", "draw", "highlighter", "zoom", "paused"];
export const decodeBooleanField: Decoder<BooleanField> = /* @__PURE__ */ oneOf(BOOLEAN_FIELDS);

// A field of the state that holds a number.
export type NumberField = "index" | "selected" | "cursor";
export const NUMBER_FIELDS: readonly NumberField[] = ["index", "selected", "cursor"];
export const decodeNumberField: Decoder<NumberField> = /* @__PURE__ */ oneOf(NUMBER_FIELDS);

// A field of the state that holds the index of a step.
export type IndexField = "index" | "cursor";
export const INDEX_FIELDS: readonly IndexField[] = ["index", "cursor"];
export const decodeIndexField: Decoder<IndexField> = /* @__PURE__ */ oneOf(INDEX_FIELDS);

// The state of the presenter. The program holds its first value.
export type State = Readonly<{
  index: number;
  view: View;
  blank: boolean;
  white: boolean;
  digits: string;
  help: boolean;
  progress: boolean;
  every: boolean;
  overview: boolean;
  selected: number;
  undim: boolean;
  menu: boolean;
  cursor: number;
  laser: boolean;
  draw: boolean;
  highlighter: boolean;
  zoom: boolean;
  paused: boolean;
}>;
export const decodeState: Decoder<State> = /* @__PURE__ */ object({
  index: /* @__PURE__ */ integer(0),
  view: decodeView,
  blank: boolean,
  white: boolean,
  digits: /* @__PURE__ */ string(/^[0-9]*$/),
  help: boolean,
  progress: boolean,
  every: boolean,
  overview: boolean,
  selected: /* @__PURE__ */ integer(1),
  undim: boolean,
  menu: boolean,
  cursor: /* @__PURE__ */ integer(0),
  laser: boolean,
  draw: boolean,
  highlighter: boolean,
  zoom: boolean,
  paused: boolean,
});

// A built-in function of the browser.
export type Builtin = "open_speaker" | "fullscreen" | "reset_timer" | "switch_scheme" | "clear_drawing" | "zoom_out" | "show_times";
export const BUILTINS: readonly Builtin[] = ["open_speaker", "fullscreen", "reset_timer", "switch_scheme", "clear_drawing", "zoom_out", "show_times"];
export const decodeBuiltin: Decoder<Builtin> = /* @__PURE__ */ oneOf(BUILTINS);

// A part of the window under a click.
export type Region = "left_third" | "right";
export const REGIONS: readonly Region[] = ["left_third", "right"];
export const decodeRegion: Decoder<Region> = /* @__PURE__ */ oneOf(REGIONS);

// The direction of a swipe.
export type Direction = "left" | "right";
export const DIRECTIONS: readonly Direction[] = ["left", "right"];
export const decodeDirection: Decoder<Direction> = /* @__PURE__ */ oneOf(DIRECTIONS);

// A command of the program. `Expresso.Presenter.Definition` tells what each
// command does.
export type Command =
  | readonly ["set", "index", number]
  | readonly ["set", "view", View]
  | readonly ["set", "blank", boolean]
  | readonly ["set", "white", boolean]
  | readonly ["set", "digits", string]
  | readonly ["set", "help", boolean]
  | readonly ["set", "progress", boolean]
  | readonly ["set", "every", boolean]
  | readonly ["set", "overview", boolean]
  | readonly ["set", "selected", number]
  | readonly ["set", "undim", boolean]
  | readonly ["set", "menu", boolean]
  | readonly ["set", "cursor", number]
  | readonly ["set", "laser", boolean]
  | readonly ["set", "draw", boolean]
  | readonly ["set", "highlighter", boolean]
  | readonly ["set", "zoom", boolean]
  | readonly ["set", "paused", boolean]
  | readonly ["toggle", BooleanField]
  | readonly ["clear", Field]
  | readonly ["assign", "selected", readonly ["entry", "slide"]]
  | readonly ["append", "digits"]
  | readonly ["step", number]
  | readonly ["goto", number | null]
  | readonly ["goto_slide", "selected" | number]
  | readonly ["select", number]
  | readonly ["select_by", number]
  | readonly ["copy", IndexField, IndexField]
  | readonly ["move", IndexField, number]
  | readonly ["go", IndexField]
  | readonly ["go_typed"]
  | readonly ["builtin", Builtin];
export const decodeCommand: Decoder<Command> = /* @__PURE__ */ union(
  "command",
  /* @__PURE__ */ tuple(/* @__PURE__ */ literal("set"), /* @__PURE__ */ literal("index"), /* @__PURE__ */ integer(0)),
  /* @__PURE__ */ tuple(/* @__PURE__ */ literal("set"), /* @__PURE__ */ literal("view"), decodeView),
  /* @__PURE__ */ tuple(/* @__PURE__ */ literal("set"), /* @__PURE__ */ literal("blank"), boolean),
  /* @__PURE__ */ tuple(/* @__PURE__ */ literal("set"), /* @__PURE__ */ literal("white"), boolean),
  /* @__PURE__ */ tuple(/* @__PURE__ */ literal("set"), /* @__PURE__ */ literal("digits"), /* @__PURE__ */ string(/^[0-9]*$/)),
  /* @__PURE__ */ tuple(/* @__PURE__ */ literal("set"), /* @__PURE__ */ literal("help"), boolean),
  /* @__PURE__ */ tuple(/* @__PURE__ */ literal("set"), /* @__PURE__ */ literal("progress"), boolean),
  /* @__PURE__ */ tuple(/* @__PURE__ */ literal("set"), /* @__PURE__ */ literal("every"), boolean),
  /* @__PURE__ */ tuple(/* @__PURE__ */ literal("set"), /* @__PURE__ */ literal("overview"), boolean),
  /* @__PURE__ */ tuple(/* @__PURE__ */ literal("set"), /* @__PURE__ */ literal("selected"), /* @__PURE__ */ integer(1)),
  /* @__PURE__ */ tuple(/* @__PURE__ */ literal("set"), /* @__PURE__ */ literal("undim"), boolean),
  /* @__PURE__ */ tuple(/* @__PURE__ */ literal("set"), /* @__PURE__ */ literal("menu"), boolean),
  /* @__PURE__ */ tuple(/* @__PURE__ */ literal("set"), /* @__PURE__ */ literal("cursor"), /* @__PURE__ */ integer(0)),
  /* @__PURE__ */ tuple(/* @__PURE__ */ literal("set"), /* @__PURE__ */ literal("laser"), boolean),
  /* @__PURE__ */ tuple(/* @__PURE__ */ literal("set"), /* @__PURE__ */ literal("draw"), boolean),
  /* @__PURE__ */ tuple(/* @__PURE__ */ literal("set"), /* @__PURE__ */ literal("highlighter"), boolean),
  /* @__PURE__ */ tuple(/* @__PURE__ */ literal("set"), /* @__PURE__ */ literal("zoom"), boolean),
  /* @__PURE__ */ tuple(/* @__PURE__ */ literal("set"), /* @__PURE__ */ literal("paused"), boolean),
  /* @__PURE__ */ tuple(/* @__PURE__ */ literal("toggle"), decodeBooleanField),
  /* @__PURE__ */ tuple(/* @__PURE__ */ literal("clear"), decodeField),
  /* @__PURE__ */ tuple(/* @__PURE__ */ literal("assign"), /* @__PURE__ */ literal("selected"), /* @__PURE__ */ tuple(/* @__PURE__ */ literal("entry"), /* @__PURE__ */ literal("slide"))),
  /* @__PURE__ */ tuple(/* @__PURE__ */ literal("append"), /* @__PURE__ */ literal("digits")),
  /* @__PURE__ */ tuple(/* @__PURE__ */ literal("step"), /* @__PURE__ */ integer()),
  /* @__PURE__ */ tuple(/* @__PURE__ */ literal("goto"), /* @__PURE__ */ nullable(/* @__PURE__ */ integer(0))),
  /* @__PURE__ */ tuple(/* @__PURE__ */ literal("goto_slide"), /* @__PURE__ */ union("\"selected\" | number", /* @__PURE__ */ literal("selected"), /* @__PURE__ */ integer(1))),
  /* @__PURE__ */ tuple(/* @__PURE__ */ literal("select"), /* @__PURE__ */ integer(0)),
  /* @__PURE__ */ tuple(/* @__PURE__ */ literal("select_by"), /* @__PURE__ */ integer()),
  /* @__PURE__ */ tuple(/* @__PURE__ */ literal("copy"), decodeIndexField, decodeIndexField),
  /* @__PURE__ */ tuple(/* @__PURE__ */ literal("move"), decodeIndexField, /* @__PURE__ */ integer()),
  /* @__PURE__ */ tuple(/* @__PURE__ */ literal("go"), decodeIndexField),
  /* @__PURE__ */ tuple(/* @__PURE__ */ literal("go_typed")),
  /* @__PURE__ */ tuple(/* @__PURE__ */ literal("builtin"), decodeBuiltin),
);

// The commands of an event, or of an element under a click.
export type Commands = readonly Command[];
export const decodeCommands: Decoder<Commands> = /* @__PURE__ */ list(decodeCommand);

// A mode as the renderer writes it. Each pair holds each event that has the
// same commands.
export type WrittenMode = Readonly<{
  name: string;
  when: Readonly<{
    index?: number;
    view?: View;
    blank?: boolean;
    white?: boolean;
    digits?: string;
    help?: boolean;
    progress?: boolean;
    every?: boolean;
    overview?: boolean;
    selected?: number;
    undim?: boolean;
    menu?: boolean;
    cursor?: number;
    laser?: boolean;
    draw?: boolean;
    highlighter?: boolean;
    zoom?: boolean;
    paused?: boolean;
  }>;
  any: Commands | null;
  other: Commands | null;
  element: Commands | null;
  keys: readonly (readonly [readonly string[], Commands])[];
  click: readonly (readonly [readonly Region[], Commands])[];
  swipe: readonly (readonly [readonly Direction[], Commands])[];
}>;
export const decodeWrittenMode: Decoder<WrittenMode> = /* @__PURE__ */ object({
  name: /* @__PURE__ */ string(),
  when: /* @__PURE__ */ partial({
    index: /* @__PURE__ */ integer(0),
    view: decodeView,
    blank: boolean,
    white: boolean,
    digits: /* @__PURE__ */ string(/^[0-9]*$/),
    help: boolean,
    progress: boolean,
    every: boolean,
    overview: boolean,
    selected: /* @__PURE__ */ integer(1),
    undim: boolean,
    menu: boolean,
    cursor: /* @__PURE__ */ integer(0),
    laser: boolean,
    draw: boolean,
    highlighter: boolean,
    zoom: boolean,
    paused: boolean,
  }),
  any: /* @__PURE__ */ nullable(decodeCommands),
  other: /* @__PURE__ */ nullable(decodeCommands),
  element: /* @__PURE__ */ nullable(decodeCommands),
  keys: /* @__PURE__ */ list(/* @__PURE__ */ tuple(/* @__PURE__ */ list(/* @__PURE__ */ string()), decodeCommands)),
  click: /* @__PURE__ */ list(/* @__PURE__ */ tuple(/* @__PURE__ */ list(decodeRegion), decodeCommands)),
  swipe: /* @__PURE__ */ list(/* @__PURE__ */ tuple(/* @__PURE__ */ list(decodeDirection), decodeCommands)),
});

// A projection to an attribute of the body, as the renderer writes it: the
// field, the name of the attribute, and true when the attribute is present only
// while the field is true.
export type WrittenAttribute =
  | readonly [BooleanField, string, true]
  | readonly [Field, string, false];
export const decodeWrittenAttribute: Decoder<WrittenAttribute> = /* @__PURE__ */ union(
  "written_attribute",
  /* @__PURE__ */ tuple(decodeBooleanField, /* @__PURE__ */ string(/^data-/), /* @__PURE__ */ literal(true)),
  /* @__PURE__ */ tuple(decodeField, /* @__PURE__ */ string(/^data-/), /* @__PURE__ */ literal(false)),
);
export type Attribute = Readonly<{
  field: BooleanField | Field;
  name: string;
  flag: true | false;
}>;
export function fromWrittenAttribute([field, name, flag]: WrittenAttribute): Attribute {
  return { field, name, flag };
}

// A projection to a custom property of the body, as the renderer writes it: the
// name of the property, and the value of the current entry that it holds.
export type WrittenProperty = readonly [string, "fraction" | "done"];
export const decodeWrittenProperty: Decoder<WrittenProperty> = /* @__PURE__ */ tuple(/* @__PURE__ */ string(/^--/), /* @__PURE__ */ oneOf(["fraction", "done"]));
export type Property = Readonly<{
  name: string;
  entry: "fraction" | "done";
}>;
export function fromWrittenProperty([name, entry]: WrittenProperty): Property {
  return { name, entry };
}
export function toWrittenProperty({ name, entry }: Property): WrittenProperty {
  return [name, entry];
}

// A projection that marks elements, as the renderer writes it: the attribute,
// the selector of the elements, the key that each element compares, the value
// of each mark, and true when the first marked element scrolls into view.
export type WrittenMark = readonly [string, string, "slide" | "index", readonly (readonly [string, NumberField, number])[], boolean];
export const decodeWrittenMark: Decoder<WrittenMark> = /* @__PURE__ */ tuple(/* @__PURE__ */ string(/^data-/), /* @__PURE__ */ string(), /* @__PURE__ */ oneOf(["slide", "index"]), /* @__PURE__ */ list(/* @__PURE__ */ tuple(/* @__PURE__ */ string(), decodeNumberField, /* @__PURE__ */ integer())), boolean);
export type Mark = Readonly<{
  attribute: string;
  selector: string;
  key: "slide" | "index";
  values: readonly (readonly [string, NumberField, number])[];
  scroll: boolean;
}>;
export function fromWrittenMark([attribute, selector, key, values, scroll]: WrittenMark): Mark {
  return { attribute, selector, key, values, scroll };
}
export function toWrittenMark({ attribute, selector, key, values, scroll }: Mark): WrittenMark {
  return [attribute, selector, key, values, scroll];
}

// The projections as the renderer writes them. `Expresso.Presenter.Projection`
// tells what each one does.
export type WrittenProjections = Readonly<{
  attributes: readonly WrittenAttribute[];
  properties: readonly WrittenProperty[];
  marks: readonly WrittenMark[];
}>;
export const decodeWrittenProjections: Decoder<WrittenProjections> = /* @__PURE__ */ object({
  attributes: /* @__PURE__ */ list(decodeWrittenAttribute),
  properties: /* @__PURE__ */ list(decodeWrittenProperty),
  marks: /* @__PURE__ */ list(decodeWrittenMark),
});

// The program of the presenter for one deck, as the renderer writes it.
export type WrittenProgram = Readonly<{
  state: State;
  sync: readonly Field[];
  reset: readonly Field[];
  modes: readonly WrittenMode[];
  project: WrittenProjections;
}>;
export const decodeWrittenProgram: Decoder<WrittenProgram> = /* @__PURE__ */ object({
  state: decodeState,
  sync: /* @__PURE__ */ list(decodeField),
  reset: /* @__PURE__ */ list(decodeField),
  modes: /* @__PURE__ */ list(decodeWrittenMode),
  project: decodeWrittenProjections,
});

// The kind of the transition into a slide: a built-in kind, or a transition of
// the CSS of the deck.
export type Kind = string;
export const decodeKind: Decoder<Kind> = /* @__PURE__ */ string(/^[A-Za-z0-9-]+$/);

// One slide of the deck: the index of its first entry, the number of its first
// step (0 or 1), its number of entries, the transition into it, its number in
// the talk, or null for a hidden slide, and its name, or null.
export type Slide = Readonly<{
  first: number;
  first_step: number;
  steps: number;
  transition: Kind;
  number: number | null;
  name: string | null;
}>;
export const decodeSlide: Decoder<Slide> = /* @__PURE__ */ object({
  first: /* @__PURE__ */ integer(0),
  first_step: /* @__PURE__ */ integer(0),
  steps: /* @__PURE__ */ integer(1),
  transition: decodeKind,
  number: /* @__PURE__ */ nullable(/* @__PURE__ */ integer(1)),
  name: /* @__PURE__ */ nullable(/* @__PURE__ */ string()),
});

// One step of the deck as the renderer writes it: the slide, the step, the
// fraction, the done part, the position, the index of the step before it and of
// the step after it in the talk, or null, and the time of the step in
// milliseconds, or null for a step that waits for a key.
export type WrittenEntry = readonly [number, number, number, number, string, number | null, number | null, number | null];
export const decodeWrittenEntry: Decoder<WrittenEntry> = /* @__PURE__ */ tuple(/* @__PURE__ */ integer(1), /* @__PURE__ */ integer(0), /* @__PURE__ */ number(0, 1), /* @__PURE__ */ number(0, 1), /* @__PURE__ */ string(), /* @__PURE__ */ nullable(/* @__PURE__ */ integer(0)), /* @__PURE__ */ nullable(/* @__PURE__ */ integer(0)), /* @__PURE__ */ nullable(/* @__PURE__ */ integer(1)));
export type Entry = Readonly<{
  slide: number;
  step: number;
  fraction: number;
  done: number;
  position: string;
  previous: number | null;
  next: number | null;
  advance: number | null;
}>;
export function fromWrittenEntry([slide, step, fraction, done, position, previous, next, advance]: WrittenEntry): Entry {
  return { slide, step, fraction, done, position, previous, next, advance };
}
export function toWrittenEntry({ slide, step, fraction, done, position, previous, next, advance }: Entry): WrittenEntry {
  return [slide, step, fraction, done, position, previous, next, advance];
}

// The steps and the slides of a deck, as the renderer writes them.
export type WrittenDeck = Readonly<{
  steps: readonly WrittenEntry[];
  slides: readonly Slide[];
  duration_ms: number | null;
}>;
export const decodeWrittenDeck: Decoder<WrittenDeck> = /* @__PURE__ */ object({
  steps: /* @__PURE__ */ list(decodeWrittenEntry),
  slides: /* @__PURE__ */ list(decodeSlide),
  duration_ms: /* @__PURE__ */ nullable(/* @__PURE__ */ integer(1)),
});

// The source of each embed of a deck, in the order of the numbers of the
// elements, as the renderer writes it.
export type WrittenEmbeds = readonly (Readonly<{
  kind: "src" | "srcdoc";
  value: string;
}>)[];
export const decodeWrittenEmbeds: Decoder<WrittenEmbeds> = /* @__PURE__ */ list(/* @__PURE__ */ object({
  kind: /* @__PURE__ */ oneOf(["src", "srcdoc"]),
  value: /* @__PURE__ */ string(),
}));

// The commands of each link of the `goto` option of a deck, in the order of the
// numbers of the links, as the renderer writes it.
export type WrittenLinks = readonly Commands[];
export const decodeWrittenLinks: Decoder<WrittenLinks> = /* @__PURE__ */ list(decodeCommands);

// The source of each video of a deck, in the order of the numbers of the
// elements, as the renderer writes it: a data URI, or the relative address of a
// copy of the file next to the document, for an element with external true.
export type WrittenVideos = readonly string[];
export const decodeWrittenVideos: Decoder<WrittenVideos> = /* @__PURE__ */ list(/* @__PURE__ */ string(/^(data:video\/(webm|mp4);base64,|[^:\/][^:]*\.(webm|mp4)$)/));

// The source of each sound of a deck, in the order of the numbers of the
// elements, as the renderer writes it: a data URI, or the relative address of a
// copy of the file next to the document, for an element with external true.
export type WrittenAudios = readonly string[];
export const decodeWrittenAudios: Decoder<WrittenAudios> = /* @__PURE__ */ list(/* @__PURE__ */ string(/^(data:audio\/(mpeg|mp4|ogg|wav);base64,|[^:\/][^:]*\.(mp3|m4a|ogg|oga|wav)$)/));

// The variant of a theme with a light and a dark variant that the key t chose,
// or null for the variant of the screen.
export type Scheme = "light" | "dark" | null;
export const decodeScheme: Decoder<Scheme> = /* @__PURE__ */ nullable(/* @__PURE__ */ oneOf(["light", "dark"]));

// The message that one window of the presenter sends to the other window.
// `fields` holds the fields of the option `sync` of the presenter. The other
// window ignores a key that it does not know.
export type Message = Readonly<{
  expresso: "position";
  slide: number;
  step: number;
  fields: Readonly<{
    index?: number;
    view?: View;
    blank?: boolean;
    white?: boolean;
    digits?: string;
    help?: boolean;
    progress?: boolean;
    every?: boolean;
    overview?: boolean;
    selected?: number;
    undim?: boolean;
    menu?: boolean;
    cursor?: number;
    laser?: boolean;
    draw?: boolean;
    highlighter?: boolean;
    zoom?: boolean;
    paused?: boolean;
  }>;
  scheme: Scheme;
  time: number;
}>;
export const decodeMessage: Decoder<Message> = /* @__PURE__ */ openObject({
  expresso: /* @__PURE__ */ literal("position"),
  slide: /* @__PURE__ */ integer(),
  step: /* @__PURE__ */ integer(),
  fields: /* @__PURE__ */ openPartial({
    index: /* @__PURE__ */ integer(0),
    view: decodeView,
    blank: boolean,
    white: boolean,
    digits: /* @__PURE__ */ string(/^[0-9]*$/),
    help: boolean,
    progress: boolean,
    every: boolean,
    overview: boolean,
    selected: /* @__PURE__ */ integer(1),
    undim: boolean,
    menu: boolean,
    cursor: /* @__PURE__ */ integer(0),
    laser: boolean,
    draw: boolean,
    highlighter: boolean,
    zoom: boolean,
    paused: boolean,
  }),
  scheme: decodeScheme,
  time: /* @__PURE__ */ number(),
});

// The message that the speaker view sends to the present view after its load,
// and the present view to the speaker view after its reload. The other window
// answers with a message of its state.
export type Request = Readonly<{
  expresso: "request";
}>;
export const decodeRequest: Decoder<Request> = /* @__PURE__ */ openObject({
  expresso: /* @__PURE__ */ literal("request"),
});

// The message that the present view sends to the speaker view with the size of
// its window in CSS pixels. The speaker view lays out the current slide at that
// size, so a part of the slide holds the same content in each window.
export type Size = Readonly<{
  expresso: "size";
  width: number;
  height: number;
}>;
export const decodeSize: Decoder<Size> = /* @__PURE__ */ openObject({
  expresso: /* @__PURE__ */ literal("size"),
  width: /* @__PURE__ */ number(1, 100000),
  height: /* @__PURE__ */ number(1, 100000),
});

// The message that a window sends after its answer to a request, when the step
// that shows has a time. `used` is the time in milliseconds that the step used.
// The window that sent the request then continues the clock of that step.
export type StepClock = Readonly<{
  expresso: "clock";
  slide: number;
  step: number;
  used: number;
}>;
export const decodeStepClock: Decoder<StepClock> = /* @__PURE__ */ openObject({
  expresso: /* @__PURE__ */ literal("clock"),
  slide: /* @__PURE__ */ integer(),
  step: /* @__PURE__ */ integer(),
  used: /* @__PURE__ */ number(0, undefined),
});

// The message that one window of the presenter sends to the other window when
// the laser pointer moves. `x` and `y` are the place of the dot as a part of
// the width and of the height of the slide, from 0 to 1. Each is null when the
// pointer is not on the slide.
export type Pointer = Readonly<{
  expresso: "pointer";
  x: number | null;
  y: number | null;
}>;
export const decodePointer: Decoder<Pointer> = /* @__PURE__ */ openObject({
  expresso: /* @__PURE__ */ literal("pointer"),
  x: /* @__PURE__ */ nullable(/* @__PURE__ */ number(0, 1)),
  y: /* @__PURE__ */ nullable(/* @__PURE__ */ number(0, 1)),
});

// One line of the drawing of a slide: the tool, and each point of the line as a
// part of the width and of the height of the slide, from 0 to 1.
export type Line = Readonly<{
  tool: "pen" | "highlighter";
  points: readonly (readonly [number, number])[];
}>;
export const decodeLine: Decoder<Line> = /* @__PURE__ */ object({
  tool: /* @__PURE__ */ oneOf(["pen", "highlighter"]),
  points: /* @__PURE__ */ list(/* @__PURE__ */ tuple(/* @__PURE__ */ number(0, 1), /* @__PURE__ */ number(0, 1))),
});

// The message that one window of the presenter sends to the other window when
// the drawing of the current slide changes. `slide` is the number of that
// slide, and the other window drops a message for a different slide. `lines`
// holds each line of the drawing, and an empty list removes the drawing.
export type Drawing = Readonly<{
  expresso: "drawing";
  slide: number;
  lines: readonly Line[];
}>;
export const decodeDrawing: Decoder<Drawing> = /* @__PURE__ */ openObject({
  expresso: /* @__PURE__ */ literal("drawing"),
  slide: /* @__PURE__ */ integer(1),
  lines: /* @__PURE__ */ list(decodeLine),
});

// A rectangle on a slide: the place of its top left corner, its width and its
// height, each as a part of the width or of the height of the slide, from 0 to
// 1.
export type Area = Readonly<{
  x: number;
  y: number;
  width: number;
  height: number;
}>;
export const decodeArea: Decoder<Area> = /* @__PURE__ */ object({
  x: /* @__PURE__ */ number(0, 1),
  y: /* @__PURE__ */ number(0, 1),
  width: /* @__PURE__ */ number(0, 1),
  height: /* @__PURE__ */ number(0, 1),
});

// The message that one window of the presenter sends to the other window when
// the zoom of the current slide changes. `slide` and `step` give the step that
// shows, and the other window drops a message for a different step. `area` is
// the part of the slide that fills the window, and null shows the full slide.
export type Zoom = Readonly<{
  expresso: "zoom";
  slide: number;
  step: number;
  area: Area | null;
}>;
export const decodeZoom: Decoder<Zoom> = /* @__PURE__ */ openObject({
  expresso: /* @__PURE__ */ literal("zoom"),
  slide: /* @__PURE__ */ integer(1),
  step: /* @__PURE__ */ integer(0),
  area: /* @__PURE__ */ nullable(decodeArea),
});

// A kind of element: the class of its root tag, and its name.
export type ElementKind = readonly [string, string];
export const decodeElementKind: Decoder<ElementKind> = /* @__PURE__ */ tuple(/* @__PURE__ */ string(), /* @__PURE__ */ string());

// Each kind of element that the script finds by the class of its root tag, in
// the order of the search. `Expresso.Element.kinds/0` tells how the script uses
// them.
export const ELEMENT_KINDS: readonly ElementKind[] = [
  ["slide-heading-container","heading"],
  ["text-box","text-box"],
  ["text-area","text-area"],
  ["image","image"],
  ["list","list"],
  ["table","table"],
  ["quotation","quotation"],
  ["code","code"],
  ["math","math"],
  ["diagram","diagram"],
  ["video","video"],
  ["embed","embed"],
  ["audio","audio"],
  ["qr-code","qr-code"],
  ["shape","shape"],
  ["chart","chart"],
  ["tree","tree"],
  ["callout","callout"],
  ["toc","toc"],
  ["stat","stat"],
  ["icon","icon"],
  ["columns","columns"],
  ["column","column"],
  ["footnote","footnote"],
];

// The selectors of the three kinds of element that hold the commands of a
// click: a link of the `goto` option, a page of the overview and a row of the
// menu. A link holds the number of its commands in the element
// `expresso-links`, and a page and a row hold their commands in
// `data-commands`. The script reads commands only from these elements.
export const COMMAND_HOLDERS: Readonly<{
  link: string;
  page: string;
  row: string;
}> = {"link":"a.goto[data-link]","page":".handout-page[data-commands]","row":"#menu .menu-slide[data-commands], #menu .menu-step[data-commands]"};
