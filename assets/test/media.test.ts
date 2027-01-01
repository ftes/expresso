import { test } from "node:test";
import assert from "node:assert/strict";
import { player } from "../src/media.ts";
import type { Media } from "../src/media.ts";

// A fake video with no overlay.
function video(): Media {
  const fake = {
    dataset: { video: "0" },
    paused: true,
    currentTime: 0,
    src: "",
    parentElement: null,
    closest: () => null,
    blur: () => {},
    play: () => {
      fake.paused = false;
      return Promise.resolve();
    },
    pause: () => {
      fake.paused = true;
    },
  };
  return fake;
}

// A fake document with one slide. `player` reads the global `document`.
function page(readyState: string, medium: Media): Record<string, unknown> {
  const elements: Record<string, unknown> = {
    "slide-1": { querySelectorAll: () => [medium] },
  };
  (globalThis as { document?: unknown }).document = {
    readyState,
    getElementById: (id: string) => elements[id] ?? null,
  };
  return elements;
}

const list = { textContent: '["data:video/webm;base64,AAAA"]' };

// The list of the files comes after the script in the document, so the first
// call of a player can come before the browser received the list.
test("a player looks for its list again while the browser reads the document", () => {
  const medium = video();
  const elements = page("loading", medium);
  const play = player("expresso-videos", "video");

  play(1, 1, false);
  assert.equal(medium.src, "");
  assert.equal(medium.paused, true);

  elements["expresso-videos"] = list;
  play(1, 1, false);
  assert.equal(medium.src, "data:video/webm;base64,AAAA");
  assert.equal(medium.paused, false);
});

// The browser adds the text of the list as it receives it, so a call while the
// browser reads the document can find a part of the list.
test("a player looks again for a list that the browser did not read to the end", () => {
  const medium = video();
  const elements = page("loading", medium);
  elements["expresso-videos"] = { textContent: '["data:video/webm;base64,AA' };
  const play = player("expresso-videos", "video");

  assert.doesNotThrow(() => play(1, 1, false));
  assert.equal(medium.src, "");
  assert.equal(medium.paused, true);

  elements["expresso-videos"] = list;
  play(1, 1, false);
  assert.equal(medium.src, "data:video/webm;base64,AAAA");
  assert.equal(medium.paused, false);
});

test("a player reads its list one time", () => {
  const medium = video();
  const elements = page("loading", medium);
  elements["expresso-videos"] = list;
  const play = player("expresso-videos", "video");

  play(1, 1, false);
  elements["expresso-videos"] = {
    textContent: '["data:video/webm;base64,BBBB"]',
  };
  medium.src = "";
  play(1, 1, false);
  assert.equal(medium.src, "data:video/webm;base64,AAAA");
});

// A deck with no video has no list. After the browser read the document, the
// player does not look again.
test("a player keeps the answer for a complete document with no list", () => {
  const medium = video();
  const elements = page("interactive", medium);
  const play = player("expresso-videos", "video");

  play(1, 1, false);
  elements["expresso-videos"] = list;
  play(1, 1, false);
  assert.equal(medium.src, "");
});

// With `loop`, the step after the last step is the first step. A deck with one
// slide stays on the same slide, so the wrap must start a medium that ended.
test("a player starts an ended medium again at the wrap of the loop", () => {
  const medium = video();
  page("complete", medium);
  const elements = (globalThis as { document: { getElementById: unknown } })
    .document;
  const lookup = elements.getElementById as (id: string) => unknown;
  (globalThis as { document?: unknown }).document = {
    readyState: "complete",
    getElementById: (id: string) =>
      id === "expresso-videos" ? list : lookup(id),
  };
  const play = player("expresso-videos", "video");
  let plays = 0;
  const original = medium.play;
  medium.play = () => {
    plays += 1;
    return original();
  };

  play(1, 1, false);
  assert.equal(plays, 1);
  medium.paused = true; // The medium ended.
  play(1, 2, false);
  play(1, 3, false);
  assert.equal(plays, 1);
  play(1, 2, false);
  play(1, 1, false);
  assert.equal(plays, 1);
  play(1, 1, false, true);
  assert.equal(plays, 2);
  assert.equal(medium.paused, false);
});

test("a player does not rewind a medium that plays at the wrap of the loop", () => {
  const medium = video();
  page("complete", medium);
  const lookup = (
    globalThis as { document: { getElementById: (id: string) => unknown } }
  ).document.getElementById;
  (globalThis as { document?: unknown }).document = {
    readyState: "complete",
    getElementById: (id: string) =>
      id === "expresso-videos" ? list : lookup(id),
  };
  const play = player("expresso-videos", "video");

  play(1, 1, false);
  medium.currentTime = 5;
  play(1, 2, false);
  play(1, 1, false, true);
  assert.equal(medium.currentTime, 5);
});

// A medium that hides can have the focus, and the browser then keeps the next
// key of the presenter.
test("a player takes the focus from a medium that hides, and not from one that shows", () => {
  const medium = video();
  const elements = page("complete", medium);
  elements["expresso-videos"] = list;
  const play = player("expresso-videos", "video");
  let blurs = 0;
  medium.blur = () => (blurs += 1);

  play(1, 1, false);
  play(1, 2, false);
  assert.equal(blurs, 0);

  // A black screen covers the slide.
  play(1, 2, true);
  assert.equal(blurs, 1);
  play(1, 2, false);
  assert.equal(blurs, 1);

  // The presenter paused the medium, and then went to the next slide.
  medium.paused = true;
  play(2, 1, false);
  assert.equal(blurs, 2);
});
