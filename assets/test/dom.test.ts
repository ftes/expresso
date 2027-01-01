import { test } from "node:test";
import assert from "node:assert/strict";
import { apply, deck, mediaPlays } from "../src/dom.ts";
import type { Deck } from "../src/deck.ts";
import type { State, View } from "../src/state.ts";
import { at as atIn, deckOf, json } from "./decks.ts";
import { load } from "./fixtures.ts";
import { nth } from "./nth.ts";
import { fakeBody } from "./page.ts";
import type { FakeBody } from "./page.ts";

// The projections do not depend on the deck, so each test uses the program of
// one deck of the fixture file.
const program = load("1,2").program;

// `dom.ts` reads the global `document` each time a function runs, so a fake
// document is enough to test it. Node has no DOM, and a browser is not
// necessary for these rules. The Playwright recipe of docs/development/browser-tests.md
// covers the parts that need a real browser, such as the CSS.

type FakeElement = {
  id: string;
  dataset: Record<string, string | undefined>;
  style: { display: string };
  textContent?: string;
  // The attributes with no value that `toggleAttribute` wrote.
  flags?: Set<string>;
  toggleAttribute?: (name: string, on: boolean) => void;
  querySelectorAll?: (selector: string) => FakeMedium[];
};

// The parts of a video or of a sound that `mediaPlays` reads.
type FakeMedium = { paused: boolean; ended: boolean; loop: boolean };

type FakeDocument = {
  body: FakeBody;
  readyState: DocumentReadyState;
  slides: FakeElement[];
  list: FakeElement;
  getElementsByClassName: (name: string) => FakeElement[];
  getElementById: (id: string) => FakeElement | null;
  querySelectorAll: (selector: string) => FakeElement[];
};

// A document with a section for each slide, and the list of the steps that
// the renderer writes for the same slides.
function fakeDocument(maxSteps: number[]): FakeDocument {
  const slides: FakeElement[] = maxSteps.map((max, index) => {
    const flags = new Set<string>();
    return {
      id: `slide-${index + 1}`,
      dataset: { maxStep: String(max) },
      style: { display: "none" },
      flags,
      toggleAttribute: (name: string, on: boolean) => {
        if (on) flags.add(name);
        else flags.delete(name);
      },
    };
  });
  const list: FakeElement = {
    id: "expresso-deck",
    dataset: {},
    style: { display: "none" },
    textContent: json(deckOf(maxSteps)),
  };
  const all = [...slides, list];

  const doc: FakeDocument = {
    body: fakeBody(),
    readyState: "complete",
    slides,
    list,
    getElementsByClassName: (name) => (name === "slide" ? slides : []),
    getElementById: (id) => all.find((each) => each.id === id) ?? null,
    querySelectorAll: () => [],
  };

  (globalThis as unknown as { document: unknown }).document = doc;
  return doc;
}

// A state of a deck, with no black screen and no digits.
function at(
  deck: Deck,
  slide: number,
  step: number,
  view: View = "present",
): State {
  return atIn(deck, slide, step, view);
}

test("deck reads the list of the steps from the document", () => {
  fakeDocument([1, 3, 2]);

  assert.deepEqual(deck(), deckOf([1, 3, 2]));
});

test("deck reads an empty list for a document with no slide", () => {
  fakeDocument([]);

  assert.deepEqual(deck(), deckOf([]));
});

test("deck throws for a document with no list", () => {
  const doc = fakeDocument([1]);
  doc.list.id = "";
  assert.throws(() => deck(), {
    message: "The document has no list of the steps",
  });
});

test("apply shows the slide of the state and hides each other slide", () => {
  const doc = fakeDocument([1, 3, 2]);
  const list = deck();

  apply(at(list, 2, 3), list, program);

  assert.deepEqual(
    doc.slides.map((slide) => slide.style.display),
    ["none", "flex", "none"],
  );
});

test("apply writes the step of the state on the slide of the state", () => {
  const doc = fakeDocument([1, 3]);
  const list = deck();

  apply(at(list, 2, 3), list, program);

  assert.equal(nth(doc.slides, 1).dataset.step, "3");
  assert.equal(nth(doc.slides, 0).dataset.step, undefined);
});

test("apply writes data-back on the slide after a step back on it", () => {
  const doc = fakeDocument([1, 3]);
  const list = deck();
  const back = () => nth(doc.slides, 1).flags?.has("data-back");

  apply(at(list, 2, 2), list, program);
  assert.equal(back(), false);

  apply(at(list, 2, 3), list, program);
  assert.equal(back(), false);

  apply(at(list, 2, 2), list, program);
  assert.equal(back(), true);

  // A change with no move, such as the menu, removes the attribute.
  apply(at(list, 2, 2), list, program);
  assert.equal(back(), false);
});

test("apply writes no data-back on a slide that comes from a later slide", () => {
  const doc = fakeDocument([3, 1]);
  const list = deck();

  apply(at(list, 1, 3), list, program);
  apply(at(list, 2, 1), list, program);
  apply(at(list, 1, 2), list, program);

  assert.equal(nth(doc.slides, 0).flags?.has("data-back"), false);
});

test("apply writes data-enter back on a slide that comes from a later slide", () => {
  const doc = fakeDocument([3, 1]);
  const list = deck();
  const enter = () => nth(doc.slides, 0).dataset.enter;

  apply(at(list, 1, 3), list, program);
  assert.equal(enter(), undefined);

  apply(at(list, 2, 1), list, program);
  apply(at(list, 1, 3), list, program);
  assert.equal(enter(), "back");

  // A step on the same slide removes the mark.
  apply(at(list, 1, 2), list, program);
  assert.equal(enter(), undefined);
});

test("apply writes the view on the body", () => {
  const doc = fakeDocument([1]);
  const list = deck();

  apply(at(list, 1, 1, "handout"), list, program);
  assert.equal(doc.body.dataset.view, "handout");

  apply(at(list, 1, 1), list, program);
  assert.equal(doc.body.dataset.view, "present");
});

test("apply writes the view only for a document with no slide", () => {
  const doc = fakeDocument([]);

  apply({ ...at(deckOf([1]), 1, 1), view: "handout" }, deck(), program);

  assert.equal(doc.body.dataset.view, "handout");
});

test("apply throws for a slide that the document does not hold", () => {
  fakeDocument([1]);
  const list = deckOf([1, 1]);

  assert.throws(() => apply(at(list, 2, 1), list, program), {
    message: "The document has no slide 2",
  });
});

test("apply writes data-blank for a black screen, and removes it after", () => {
  const doc = fakeDocument([1]);
  const list = deck();

  apply({ ...at(list, 1, 1), blank: true }, list, program);
  assert.equal(doc.body.dataset.blank, "true");

  apply(at(list, 1, 1), list, program);
  assert.equal("blank" in doc.body.dataset, false);
});

test("apply writes data-white with data-blank for a white screen", () => {
  const doc = fakeDocument([1]);
  const list = deck();

  apply({ ...at(list, 1, 1), blank: true, white: true }, list, program);
  assert.equal(doc.body.dataset.blank, "true");
  assert.equal(doc.body.dataset.white, "true");

  apply(at(list, 1, 1), list, program);
  assert.equal("white" in doc.body.dataset, false);
});

test("apply writes the flags of the state only while they are true", () => {
  const doc = fakeDocument([1]);
  const list = deck();

  apply({ ...at(list, 1, 1), overview: true, help: true }, list, program);
  assert.equal(doc.body.dataset.overview, "true");
  assert.equal(doc.body.dataset.help, "true");
  assert.equal(doc.body.dataset.progress, "true");

  apply({ ...at(list, 1, 1), progress: false }, list, program);
  assert.equal("overview" in doc.body.dataset, false);
  assert.equal("help" in doc.body.dataset, false);
  assert.equal(doc.body.dataset.progress, "false");
});

test("apply writes the part of the deck before the current step into --fraction", () => {
  const doc = fakeDocument([1, 3]);
  const list = deck();

  apply(at(list, 2, 2), list, program);
  assert.equal(doc.body.style.properties["--fraction"], "0.6667");

  const empty = fakeDocument([]);
  apply({ ...at(list, 1, 1), index: 0 }, deckOf([]), program);
  assert.equal(empty.body.style.properties["--fraction"], "0");
});

// A document whose slide 1 holds the media, for `mediaPlays`.
function slideWith(
  media: FakeMedium[],
  readyState: DocumentReadyState = "complete",
): void {
  const doc = fakeDocument([1]);
  doc.readyState = readyState;
  nth(doc.slides, 0).querySelectorAll = (selector) =>
    selector === "video, audio" ? media : [];
}

const playing: FakeMedium = { paused: false, ended: false, loop: false };

test("mediaPlays is true while a medium of the slide plays", () => {
  slideWith([playing]);

  assert.equal(mediaPlays(1), true);
});

test("mediaPlays is false for a medium that is paused or that ended", () => {
  slideWith([
    { ...playing, paused: true },
    { ...playing, ended: true },
  ]);

  assert.equal(mediaPlays(1), false);
});

test("mediaPlays is false for a medium with the loop option", () => {
  slideWith([{ ...playing, loop: true }]);

  assert.equal(mediaPlays(1), false);
});

test("mediaPlays is true for a medium that waits for the load of the document", () => {
  slideWith([{ ...playing, paused: true }], "loading");
  assert.equal(mediaPlays(1), true);

  slideWith([{ ...playing, paused: true, loop: true }], "loading");
  assert.equal(mediaPlays(1), false);
});

test("mediaPlays is false for a slide with no medium or no section", () => {
  slideWith([]);

  assert.equal(mediaPlays(1), false);
  assert.equal(mediaPlays(2), false);
});
