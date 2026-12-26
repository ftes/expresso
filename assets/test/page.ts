// A fake page for the tests of `main.ts`. Node has no DOM, so this module puts
// a fake `document`, `window`, `location`, `history` and `setInterval` on the
// global object.
//
// `main.ts` runs when the module loads, and it reads the page one time.
// Therefore a test file calls `fakePage` in front of the import of `main.ts`.
// Node runs each test file in its own process, so each file gets one page.
//
// The window and the document each keep a list of functions for each event,
// as a browser does. Therefore `main.ts` can register two functions for one
// event, such as `resize`. The document starts with the `readyState`
// `"loading"`, as for a script in the document. `load` of the fake page then
// gives the events of the load.

import assert from "node:assert/strict";
import type { Kind } from "../src/deck.ts";
import { COMMAND_HOLDERS } from "../src/schema.ts";
import { span } from "./decks.ts";
import { key, raw, texts } from "./fixtures.ts";

export type FakeElement = {
  id: string;
  className: string;
  dataset: Record<string, string | undefined>;
  style: {
    display: string;
    width?: string;
    // The place of the dot of the laser pointer, and the box of the layer
    // of the drawing.
    left?: string;
    top?: string;
    height?: string;
    setProperty: (name: string, value: string) => void;
    // The custom properties that `setProperty` got.
    properties: Record<string, string>;
  };
  textContent: string;
  hidden: boolean;
  // A fake element matches no selector. The fake link of a click has its own.
  matches: (selector: string) => boolean;
  children: FakeElement[];
  appendChild: (child: FakeElement) => void;
  replaceChildren: (...children: FakeElement[]) => void;
  // A copy of the element with a copy of each child.
  cloneNode: (deep: boolean) => FakeElement;
  hasAttribute: (name: string) => boolean;
  querySelector: (selector: string) => FakeElement | null;
  // The attributes `data-*` of the element, in its `dataset`, and each other
  // attribute, such as `aria-valuenow`, in `attributes`.
  attributes: Record<string, string>;
  setAttribute: (name: string, value: string) => void;
  getAttribute: (name: string) => string | null;
  removeAttribute: (name: string) => void;
  // Write an attribute with no value, or remove it. The value is the empty
  // text.
  toggleAttribute: (name: string, on: boolean) => void;
};

// The key in `dataset` of an attribute `data-*`, such as `speakerNext` for
// `data-speaker-next`.
function datasetKey(name: string): string {
  assert.ok(name.startsWith("data-"), `the fake page has no attribute ${name}`);
  return name
    .slice("data-".length)
    .replace(/-([a-z])/g, (_all, letter: string) => letter.toUpperCase());
}

// The `body` of a fake document.
export type FakeBody = FakeElement;
export const fakeBody = (): FakeBody => element("", "");

// A fake window of the other side. It keeps each message that it gets, and it
// counts the calls of `focus`. `opener` is the window that opened it.
// `targets` holds the target origin of each message. A new window shows
// `about:blank`, and a load of an address writes `location`.
export type FakeWindow = {
  closed: boolean;
  received: unknown[];
  targets: string[];
  focused: number;
  opener: unknown;
  location: { href: string };
  postMessage: (data: unknown, origin: string) => void;
  focus: () => void;
  close: () => void;
};

type Key = {
  key: string;
  ctrlKey?: boolean;
  altKey?: boolean;
  metaKey?: boolean;
  // True while an input method composes a character.
  isComposing?: boolean;
  // True for a key that the user holds, from the second event on.
  repeat?: boolean;
  // The element that has the focus, such as a field of text.
  target?: unknown;
};

// A click. The window of the fake page is 1200 pixels wide.
type Click = {
  clientX: number;
  // The height of the click in the window, for a click that zooms.
  clientY?: number;
  // The box of the element of the slide under the click, in pixels. A click
  // with no box is outside each element.
  box?: { left: number; top: number; width: number; height: number };
  button?: number;
  ctrlKey?: boolean;
  altKey?: boolean;
  metaKey?: boolean;
  shiftKey?: boolean;
  // The selector that `closest` of the target finds, as for a click on a link.
  inside?: string;
  // The selector that the target itself matches, as for a click on the
  // backdrop of a dialog. Its `closest` returns the target.
  backdrop?: string;
  // The page of the handout view under the click, as for a click on a slide
  // of the overview.
  on?: FakeElement;
  // The link of the `goto` option under the click. It holds the number of its
  // commands in `data-link`.
  link?: FakeElement;
  // An element of the HTML of a deck with `data-commands`, which the renderer
  // did not write. Only the selector `[data-commands]` finds it.
  stray?: FakeElement;
};

// A point on the screen.
type Point = { x: number; y: number };

// The box of the present view in the fake window, and the box of the page of
// the current step in the speaker view.
export const SCREEN_BOX = { left: 0, top: 0, width: 1200, height: 600 };
export const SPEAKER_BOX = { left: 100, top: 50, width: 600, height: 300 };

type Options = {
  hash?: string;
  search?: string;
  opener?: FakeWindow | null;
  // The origin of the document, as `window.origin` gives it. A document from
  // a file has the opaque origin "null", which is the default.
  origin?: string;
  // The notes of each slide, in slide order. A slide without an entry has no
  // notes. Each page of the slide holds the note, after a note of an earlier
  // step with `data-covered`, as the renderer writes it on a page of paper.
  notes?: string[];
  // The value of `data-progress` that the renderer writes on the `body`. The
  // value `"false"` also gives the program the first state with no progress
  // bar.
  progress?: string;
  // The `duration` option of the deck, in minutes.
  duration?: number;
  // The kind of the transition of each slide, in slide order. A slide without
  // an entry fades.
  transitions?: Kind[];
  // The place of each hidden slide in the deck. The first slide is 1.
  hidden?: number[];
  // The time of each step of each slide in milliseconds, in slide order, as
  // the `advance` option gives it. A slide without an entry has no time.
  advance?: (number | null)[];
  // True for a deck with the option `loop`.
  loop?: boolean;
  // True for a browser with the View Transitions API.
  viewTransitions?: boolean;
  // True for a document with a light and a dark variant of its theme.
  variants?: boolean;
  // The windows with a name that are open at the load, such as a speaker
  // view before a reload of the present view.
  windows?: Record<string, FakeWindow>;
  // True for a load that is a reload of the window, as the navigation entry
  // of the browser tells it.
  reload?: boolean;
  // The items of `sessionStorage` at the load. With null, each use of
  // `sessionStorage` throws, as in a frame with a sandbox.
  storage?: Record<string, string> | null;
  // True for a screen that asks for a dark scheme.
  dark?: boolean;
  // The commands of each link of the `goto` option, in the order of the
  // numbers of the links. The renderer writes them into the element
  // `expresso-links`. A page without links has no such element.
  links?: unknown[][];
};

export type FakePage = {
  slides: FakeElement[];
  // The progress bar and the live region of the moves.
  progress: FakeElement;
  announce: FakeElement;
  pages: FakeElement[];
  body: FakeElement;
  location: { hash: string; search: string; readonly href: string };
  document: {
    title: string;
    readyState: DocumentReadyState;
    documentElement: {
      dataset: Record<string, string | undefined>;
      // The custom properties that the zoom writes.
      style: { properties: Record<string, string> };
    };
  };
  // The fragments that `history.replaceState` got, in sequence.
  written: string[];
  // True when `history.replaceState` throws, as WebKit does after 100 calls
  // in 10 seconds.
  throttled: boolean;
  // The new windows of `window.open`, with their address and their name.
  opened: { readonly url: string; name: string; window: FakeWindow }[];
  // The items of `sessionStorage`.
  storage: Map<string, string>;
  // The functions that `setInterval` got. The test calls them.
  timers: (() => void)[];
  // The functions that `requestAnimationFrame` got. The test calls them.
  frames: (() => void)[];
  // Give one key to `main.ts`. The result tells if `main.ts` stopped the
  // default operation of the browser.
  press: (key: string | Key) => boolean;
  // Release the key `Tab` on the element that then has the focus.
  tab: (target: unknown) => void;
  // Give the focus to an element, as the browser does in a press on it.
  focus: (target: unknown) => void;
  // Give one click to `main.ts`. The result tells if `main.ts` stopped the
  // default operation of the browser, such as the address of a link.
  click: (click: number | Click) => boolean;
  // Give a movement of one finger from `start` to `end` to `main.ts`. The
  // movement starts on an element that `closest` finds for the selector
  // `inside`, or on no element.
  swipe: (start: Point, end: Point, inside?: string) => void;
  // Give a movement of two fingers to `main.ts`, as for a zoom. Each finger
  // goes from its start to its end. The first finger touches first, and it
  // lifts first.
  pinch: (first: [Point, Point], second: [Point, Point]) => void;
  // The text of the selection of the page.
  selection: string;
  // True while the document is in full screen.
  fullscreen: boolean;
  // True when the browser refuses full screen.
  refuses: boolean;
  // The kind and the direction of each view transition, in sequence.
  transitions: string[];
  // Run the updates of the view transitions that wait, in sequence.
  flushTransitions: () => void;
  // True when the reader asks for reduced motion.
  reduced: boolean;
  // Type a fragment into the address bar.
  navigate: (hash: string) => void;
  // Change the size of the window. The present view gets the size of the
  // window.
  resize: (width: number, height: number) => void;
  // Read the rest of the document, and then load it: the events
  // `DOMContentLoaded` and `load`.
  load: () => void;
  // Leave the document, as at a reload: the event `pagehide`.
  leave: () => void;
  // Send a message from a window to the page. The origin of the message is
  // the origin of the page when the test gives no origin.
  receive: (data: unknown, source: FakeWindow | null, origin?: string) => void;
  // Give an event of the transition of `transform`, such as
  // `transitionend`, on the element of a selector, such as `.screen`.
  transition: (name: string, selector: string) => void;
  // Move the mouse to a point of the window, or out of the window with null.
  // The window is 1200 pixels wide and 600 pixels high. The present view has
  // the size of the window, and the page of the current step of the speaker
  // view is at `SPEAKER_BOX`.
  point: (point: Point | null) => void;
  // Drag the mouse through the points: a press at the first point, a move to
  // each next point, and a release. The button is the main button, 0, when
  // the drag gives no button.
  drag: (points: Point[], button?: number) => void;
  // Send one event of a finger with an identifier at a point of the window.
  finger: (
    type: "pointerdown" | "pointermove" | "pointerup" | "pointercancel",
    id: number,
    point: Point,
  ) => void;
  element: (id: string) => FakeElement | undefined;
  // The rows of the list of keys that shows, as the names of the keys and the
  // text. The test fails when not exactly one list shows.
  keys: () => { names: string; text: string }[];
};

export function fakeWindow(opener: unknown = null): FakeWindow {
  const window: FakeWindow = {
    closed: false,
    received: [],
    targets: [],
    focused: 0,
    opener,
    location: { href: "about:blank" },
    postMessage: (data, origin) => {
      window.received.push(data);
      window.targets.push(origin);
    },
    focus: () => {
      window.focused++;
    },
    close: () => {
      window.closed = true;
    },
  };
  return window;
}

export function element(
  id: string,
  className = "",
  dataset: Record<string, string | undefined> = {},
): FakeElement {
  const self: FakeElement = {
    id,
    className,
    dataset,
    style: {
      display: "none",
      properties: {},
      setProperty: (name, value) => {
        self.style.properties[name] = value;
      },
    },
    textContent: "",
    hidden: false,
    matches: () => false,
    children: [],
    appendChild: (child) => {
      self.children.push(child);
    },
    replaceChildren: (...children) => {
      self.children = children;
    },
    cloneNode: () => {
      const copy = element(self.id, self.className, { ...self.dataset });
      copy.textContent = self.textContent;
      copy.children = self.children.map((child) => child.cloneNode(true));
      return copy;
    },
    hasAttribute: (name) =>
      name.startsWith("data-")
        ? self.dataset[datasetKey(name)] !== undefined
        : self.attributes[name] !== undefined,
    querySelector: (selector) =>
      self.children.find((child) => `.${child.className}` === selector) ?? null,
    attributes: {},
    setAttribute: (name, value) => {
      if (name.startsWith("data-")) {
        self.dataset[datasetKey(name)] = value;
      } else {
        self.attributes[name] = value;
      }
    },
    getAttribute: (name) =>
      name.startsWith("data-")
        ? (self.dataset[datasetKey(name)] ?? null)
        : (self.attributes[name] ?? null),
    removeAttribute: (name) => {
      if (name.startsWith("data-")) {
        delete self.dataset[datasetKey(name)];
      } else {
        delete self.attributes[name];
      }
    },
    toggleAttribute: (name, on) => {
      if (on) self.setAttribute(name, "");
      else self.removeAttribute(name);
    },
  };
  return self;
}

export function fakePage(
  maxSteps: (number | string)[],
  options: Options = {},
): FakePage {
  const spans = maxSteps.map(span);
  // The renderer writes the first step of the slide into `data-step`.
  const slides = spans.map((each, index) =>
    element(`slide-${index + 1}`, "slide", {
      maxStep: String(each.firstStep + each.entries - 1),
      step: String(each.firstStep),
    }),
  );
  // The list of the steps and the program that the renderer writes for the
  // deck. They come from the fixture file.
  const found = texts(
    key(maxSteps, options.transitions, options.hidden, options.loop),
  );
  const steps = JSON.parse(found.deck);
  steps.duration_ms =
    options.duration === undefined ? null : options.duration * 60_000;
  // An entry is an array, and its first value is the slide. Its last value
  // is the time of the step.
  for (const entry of steps.steps as (number | string | null)[][]) {
    entry[7] = options.advance?.[Number(entry[0]) - 1] ?? null;
  }
  const list = element("expresso-deck");
  list.textContent = JSON.stringify(steps);
  const links = element("expresso-links");
  links.textContent = JSON.stringify(options.links ?? []);
  const program = element("expresso-program");
  // The renderer writes the `progress` of the deck into the first state of the
  // program.
  const code = JSON.parse(found.program);
  code.state.progress = options.progress !== "false";
  program.textContent = JSON.stringify(code);
  // The renderer writes the list of keys as a `dialog` with a section for each
  // mode. The fake dialog and its sections have the parts that `dom.ts` and
  // `search.ts` use.
  const panels = raw.help.map(([mode, rows]) => {
    const panel = Object.assign(element("", "", { mode }), {
      open: false,
      toggleAttribute: (name: string, on: boolean) => {
        if (on) panel.setAttribute(name, "");
        else panel.removeAttribute(name);
      },
    });
    for (const [names, text] of rows) {
      const row = element("");
      const kbd = element("");
      kbd.textContent = names;
      const span = element("");
      span.textContent = text;
      row.appendChild(kbd);
      row.appendChild(span);
      panel.appendChild(row);
    }
    return panel;
  });
  const closers: (() => void)[] = [];
  const help = Object.assign(element("help"), {
    open: false,
    showModal: () => {
      help.open = true;
    },
    close: () => {
      help.open = false;
      for (const closer of closers) closer();
    },
    toggleAttribute: () => undefined,
    addEventListener: (name: string, listener: () => void) => {
      if (name === "close") closers.push(listener);
    },
    querySelector: () => null,
    querySelectorAll: (selector: string) =>
      selector === "details[data-mode]" ? panels : [],
  });
  // The renderer writes the dialog of the time of each slide, with an empty
  // table.
  const times = Object.assign(element("times"), {
    open: false,
    showModal: () => {
      times.open = true;
    },
    close: () => {
      times.open = false;
    },
  });
  const timesParts = ["times-total", "times-rows", "times-code"].map((id) =>
    element(id),
  );
  for (const panel of panels) {
    help.appendChild(panel);
  }
  const handout = element("", "handout");
  let first = 0;
  spans.forEach(({ firstStep, entries }, index) => {
    // Each step has a page, also step 0, because the speaker view reads the
    // notes and the name of a step from its page.
    const max = firstStep + entries - 1;
    for (let step = firstStep; step <= max; step++) {
      // The page of the last step of each slide holds the commands of a click
      // in the overview, as the renderer writes them.
      const commands =
        step === max
          ? JSON.stringify([
              ["goto_slide", index + 1],
              ["set", "overview", false],
            ])
          : undefined;
      // The renderer writes the index of the step in the list of the steps,
      // and marks the page of the last step of each slide.
      const page = element("", "handout-page", {
        slide: String(index + 1),
        step: String(step),
        index: String(first + step - firstStep),
        thumbnail: step === max ? "" : undefined,
        commands,
      });
      const notes = options.notes?.[index];
      if (notes !== undefined) {
        const aside = element("", "notes");
        const covered = element("", "note", { covered: "" });
        covered.textContent = "A note of an earlier step.";
        const note = element("", "note");
        note.textContent = notes;
        aside.appendChild(covered);
        aside.appendChild(note);
        page.appendChild(aside);
      }
      handout.appendChild(page);
    }
    first += entries;
  });
  const pages = [...handout.children];
  // The renderer writes the five elements of the speaker view into the
  // handout view.
  for (const id of [
    "speaker-notes",
    "speaker-position",
    "speaker-timer",
    "speaker-left",
    "speaker-advance",
  ]) {
    handout.appendChild(element(id));
  }
  const body = element("", "");
  if (options.progress !== undefined) {
    body.dataset.progress = options.progress;
  }
  // The renderer writes the progress bar into each document.
  const progress = element("progress");
  const announce = element("announce");
  // The renderer writes the dot of the laser pointer and the layer of the
  // drawing into each document.
  const laser = element("laser");
  const drawing = element("drawing");
  const all = () => [
    list,
    ...(options.links === undefined ? [] : [links]),
    program,
    help,
    times,
    ...timesParts,
    ...slides,
    handout,
    ...handout.children,
    progress,
    announce,
    laser,
    drawing,
    ...body.children,
  ];

  // The functions of each event of the window and of the document. A
  // function with the option `once` runs one time.
  type Listener = { run: (event: unknown) => void; once: boolean };
  type Target = "window" | "document";
  const listeners: Record<Target, Map<string, Listener[]>> = {
    window: new Map(),
    document: new Map(),
  };
  const listen =
    (target: Target) =>
    (
      name: string,
      run: (event: unknown) => void,
      options?: boolean | { once?: boolean },
    ) => {
      const list = listeners[target].get(name) ?? [];
      if (list.some((each) => each.run === run)) {
        return;
      }
      const once = typeof options === "object" && options.once === true;
      listeners[target].set(name, [...list, { run, once }]);
    };
  const call = (target: Target, name: string, event: unknown) => {
    const list = listeners[target].get(name) ?? [];
    assert.ok(
      list.length > 0,
      `main.ts registered no function for ${name} on the ${target}`,
    );
    listeners[target].set(
      name,
      list.filter((each) => !each.once),
    );
    for (const each of list) {
      each.run(event);
    }
  };
  // The box of the present view. It has the size of the window.
  let screen = { ...SCREEN_BOX };

  // The updates of the view transitions that the browser did not run yet.
  const updates: (() => void)[] = [];
  const location = {
    hash: options.hash ?? "",
    search: options.search ?? "",
    get href() {
      return `file:///deck.html${this.search}${this.hash}`;
    },
  };
  const doc = {
    title: "Deck",
    readyState: "loading" as DocumentReadyState,
    body,
    getElementsByClassName: (name: string) =>
      all().filter((each) => each.className === name),
    // Only a selector of one class, with one attribute or none, such as
    // `.handout-page[data-thumbnail]`, or of one attribute, such as
    // `[data-asset-src]`. The fake page has no image, so the selector of the
    // images with a file next to the document finds no element.
    querySelectorAll: (selector: string) => {
      if (selector === "img[loading]") {
        return [];
      }
      const only = /^\[(data-[\w-]+)\]$/.exec(selector);
      if (only) {
        return all().filter((each) => each.getAttribute(only[1]!) !== null);
      }
      const match = /^\.([\w-]+)(?:\[(data-[\w-]+)\])?$/.exec(selector);
      assert.ok(match, `the fake page has no selector ${selector}`);
      const [, className, attribute] = match;
      return all().filter(
        (each) =>
          each.className === className &&
          (attribute === undefined || each.getAttribute(attribute) !== null),
      );
    },
    getElementById: (id: string) =>
      all().find((each) => each.id === id) ?? null,
    // Only the two selectors of the box of the slide. The page of the
    // current step has the mark `data-speaker` of the program. Each other
    // selector finds no element, as before this function.
    querySelector: (selector: string) => {
      if (selector === ".screen") {
        return { getBoundingClientRect: () => screen };
      }
      const current = pages.find((each) => each.dataset.speaker === "current");
      return selector === '.handout-page[data-speaker="current"]' &&
        current !== undefined
        ? { getBoundingClientRect: () => SPEAKER_BOX }
        : null;
    },
    createElement: () => element(""),
    // A path of the drawing. Its attributes `d` and `class` go into
    // `attributes`.
    createElementNS: () => element(""),
    addEventListener: listen("document"),
    get fullscreenElement() {
      return page.fullscreen ? doc.documentElement : null;
    },
    get fullscreenEnabled() {
      return !page.refuses;
    },
    documentElement: {
      dataset: {} as Record<string, string | undefined>,
      // The renderer writes `data-variants` for a theme with a light and a
      // dark variant.
      hasAttribute: (name: string) =>
        name === "data-variants" && options.variants === true,
      // The zoom writes `data-zoomed` and three custom properties.
      setAttribute: (name: string, value: string) => {
        doc.documentElement.dataset[datasetKey(name)] = value;
      },
      removeAttribute: (name: string) => {
        delete doc.documentElement.dataset[datasetKey(name)];
      },
      style: {
        properties: {} as Record<string, string>,
        setProperty: (name: string, value: string) => {
          doc.documentElement.style.properties[name] = value;
        },
      },
      requestFullscreen: async () => {
        page.fullscreen = true;
      },
    },
    // A real browser runs the update later, so the fake browser keeps it
    // until `flushTransitions`. It keeps the kind and the direction that
    // the `html` element had at the start.
    startViewTransition: options.viewTransitions
      ? (update: () => void) => {
          const { transition, direction } = doc.documentElement.dataset;
          page.transitions.push(`${transition} ${direction}`);
          let done = () => {};
          const finished = new Promise<void>((resolve) => (done = resolve));
          updates.push(() => {
            update();
            done();
          });
          return { finished };
        }
      : undefined,
    exitFullscreen: async () => {
      page.fullscreen = false;
    },
  };

  const touch = (point: Point) => ({ clientX: point.x, clientY: point.y });

  const page: FakePage = {
    slides,
    progress,
    announce,
    pages,
    body: doc.body,
    location,
    document: doc,
    written: [],
    throttled: false,
    opened: [],
    storage: new Map(Object.entries(options.storage ?? {})),
    timers: [],
    frames: [],
    press: (key) => {
      let stopped = false;
      const event = typeof key === "string" ? { key } : key;
      call("document", "keydown", {
        ...event,
        preventDefault: () => (stopped = true),
      });
      return stopped;
    },
    tab: (target) => call("document", "keyup", { key: "Tab", target }),
    focus: (target) => call("document", "focusin", { target }),
    click: (click) => {
      const event: Click =
        typeof click === "number" ? { clientX: click } : click;
      // A link of the `goto` option is an interactive element that holds
      // commands. A page of the overview holds commands, and it is not
      // interactive.
      const target = {
        // The element of the slide under the click: an element with a box
        // whose parent holds the elements of a slide.
        parentElement:
          event.box === undefined
            ? null
            : {
                matches: (selector: string) => selector.includes(".slide-main"),
              },
        matches: () => false,
        // The fake element has no kind of node, so the script finds no text
        // and no picture in it, and its own box is the box of its content.
        getBoundingClientRect: () => event.box,
        closest: (selector: string): unknown => {
          if (selector === event.backdrop) {
            return target;
          }
          // Compare each part of a list of selectors exactly, so that "a" does
          // not match the letter a in "textarea".
          const parts = selector.split(/,\s*/);
          const link =
            event.link === undefined
              ? null
              : {
                  ...event.link,
                  matches: (each: string) => each === COMMAND_HOLDERS.link,
                };
          // The selector of the two kinds of element that hold commands.
          if (selector.includes(".handout-page[data-commands]")) {
            return link ?? event.on ?? null;
          }
          if (selector === "[data-commands]") {
            return event.stray ?? null;
          }
          if (
            link !== null &&
            (parts.includes("a") || selector === "a[href]")
          ) {
            return link;
          }
          return event.inside !== undefined && parts.includes(event.inside)
            ? { matches: () => false }
            : null;
        },
      };
      let stopped = false;
      call("document", "click", {
        button: 0,
        ...event,
        target,
        preventDefault: () => (stopped = true),
      });
      return stopped;
    },
    swipe: (start, end, inside) => {
      const target = {
        closest: (selector: string) =>
          inside !== undefined && selector.split(/,\s*/).includes(inside)
            ? { matches: () => false }
            : null,
      };
      call("document", "touchstart", { touches: [touch(start)], target });
      call("document", "touchend", {
        touches: [],
        changedTouches: [touch(end)],
      });
    },
    pinch: ([start, end], [other, last]) => {
      call("document", "touchstart", { touches: [touch(start)] });
      call("document", "touchstart", {
        touches: [touch(start), touch(other)],
      });
      call("document", "touchend", {
        touches: [touch(other)],
        changedTouches: [touch(end)],
      });
      call("document", "touchend", {
        touches: [],
        changedTouches: [touch(last)],
      });
    },
    selection: "",
    fullscreen: false,
    refuses: false,
    transitions: [],
    flushTransitions: () => {
      for (const update of updates.splice(0)) {
        update();
      }
    },
    reduced: false,
    navigate: (hash) => {
      location.hash = hash;
      call("window", "hashchange", {});
    },
    resize: (width, height) => {
      fake.innerWidth = width;
      fake.innerHeight = height;
      screen = { left: 0, top: 0, width, height };
      call("window", "resize", {});
    },
    load: () => {
      doc.readyState = "interactive";
      call("document", "DOMContentLoaded", {});
      doc.readyState = "complete";
      call("window", "load", {});
    },
    leave: () => {
      call("window", "pagehide", { persisted: false });
    },
    receive: (data, source, origin = options.origin ?? "null") => {
      call("window", "message", { data, source, origin });
    },
    transition: (name, selector) => {
      call("document", name, {
        propertyName: "transform",
        target: { matches: (each: string) => each === selector },
      });
    },
    drag: (points, button = 0) => {
      const [first, ...rest] = points;
      assert.ok(first, "a drag needs a point");
      const event = (point: Point) => ({
        pointerType: "mouse",
        pointerId: 1,
        isPrimary: true,
        button,
        clientX: point.x,
        clientY: point.y,
      });
      call("document", "pointerdown", event(first));
      for (const point of rest) {
        call("document", "pointermove", event(point));
      }
      call("document", "pointerup", event(rest[rest.length - 1] ?? first));
    },
    finger: (type, id, point) => {
      call("document", type, {
        pointerType: "touch",
        pointerId: id,
        isPrimary: id === 1,
        button: type === "pointermove" ? -1 : 0,
        clientX: point.x,
        clientY: point.y,
      });
    },
    point: (point) => {
      if (point === null) {
        call("document", "pointerout", {
          pointerType: "mouse",
          relatedTarget: null,
        });
      } else {
        call("document", "pointermove", {
          pointerType: "mouse",
          clientX: point.x,
          clientY: point.y,
        });
      }
    },
    element: (id) => all().find((each) => each.id === id),
    keys: () => {
      assert.ok(help.open, "the list of keys is not open");
      const shown = panels.filter(
        (panel) => panel.dataset.current !== undefined,
      );
      assert.equal(shown.length, 1, "not exactly one list of keys is current");
      return (shown[0]?.children ?? []).map((row) => ({
        names: row.children[0]?.textContent ?? "",
        text: row.children[1]?.textContent ?? "",
      }));
    },
  };

  const named: Record<string, FakeWindow> = { ...options.windows };
  const global = globalThis as unknown as Record<string, unknown>;
  global.document = doc;
  const fake = {
    addEventListener: listen("window"),
    innerWidth: SCREEN_BOX.width,
    innerHeight: SCREEN_BOX.height,
    getSelection: () => ({ isCollapsed: page.selection === "" }),
    matchMedia: (query: string) => ({
      matches:
        (query.includes("reduce") && page.reduced) ||
        (query.includes("dark") && options.dark === true),
    }),
    opener: options.opener ?? null,
    origin: options.origin ?? "null",
    // A name finds the open window with that name, and an address then loads
    // it again. Each other name opens a new window.
    open: (url: string, name: string) => {
      const found = named[name];
      if (found !== undefined && !found.closed) {
        if (url !== "") found.location.href = url;
        return found;
      }
      const window = fakeWindow(global.window);
      if (url !== "") window.location.href = url;
      named[name] = window;
      page.opened.push({
        get url() {
          return window.location.href;
        },
        name,
        window,
      });
      return window;
    },
  };
  global.window = fake;
  if (options.reload === true) {
    Object.defineProperty(globalThis, "performance", {
      configurable: true,
      writable: true,
      value: { getEntriesByType: () => [{ type: "reload" }] },
    });
  }
  // Node can have its own `sessionStorage`, so the property is new.
  Object.defineProperty(globalThis, "sessionStorage", {
    configurable: true,
    get: () => {
      if (options.storage === null) {
        throw new DOMException("the storage is not available", "SecurityError");
      }
      return {
        getItem: (name: string) => page.storage.get(name) ?? null,
        setItem: (name: string, value: string) => {
          page.storage.set(name, value);
        },
        removeItem: (name: string) => {
          page.storage.delete(name);
        },
      };
    },
  });
  global.location = location;
  global.history = {
    replaceState: (_data: unknown, _unused: string, url: string) => {
      if (page.throttled) {
        throw new DOMException("too many calls", "SecurityError");
      }
      page.written.push(url);
      location.hash = url;
    },
  };
  global.setInterval = (callback: () => void) => {
    page.timers.push(callback);
    return 0;
  };
  global.requestAnimationFrame = (callback: () => void) => {
    page.frames.push(callback);
    return page.frames.length;
  };
  return page;
}

// The last message that a fake window got.
export function last(window: FakeWindow): unknown {
  return window.received[window.received.length - 1];
}

// The last message that a fake window got, with the time 1. The time comes
// from the clock, so the function makes sure that the time is a number, and a
// test compares the message with `position` of `messages.ts`.
export function lastPosition(window: FakeWindow): unknown {
  const message = last(window) as Record<string, unknown>;
  assert.equal(typeof message["time"], "number", "a message with no time");
  return { ...message, time: 1 };
}
