// The entry of the presenter. esbuild bundles this file and its imports into
// one script, and `Expresso.Renderer` writes that script into the document.
//
// The renderer writes the program of the presenter into the document, and
// `interpreter.ts` runs it for each key, click and swipe. The program holds the
// commands of each key. The fragment of the address holds the slide and the
// step, so a reload shows the same step. A key with the Control, Alt or
// Meta modifier goes to the browser, because the browser uses these keys.
//
// The key `s` opens the speaker view: the same document in a second window,
// with `?speaker` in the address. Each window sends its position to the other
// window with `postMessage`. `BroadcastChannel` is not reliable for a document
// that a browser opens from a file.
//
// A click or a tap on the right two thirds of the window goes to the next
// step, and on the left third to the previous step. A swipe to the left goes
// to the next step, and a swipe to the right to the previous step. `side` and
// `swipe` in `state.ts` find the part of the window and the direction, and the
// program holds the commands of each. A click on a link, a button or a form
// field goes to the browser, and so does a click that ends a selection of text.
//
// The key `o` shows an overview of the slides in this window. A click or a
// tap on a slide of the overview goes to step 1 of that slide.
//
// The key `f` puts the document in full screen, or takes it out of full
// screen. The key `Escape` of the browser also takes it out.
//
// The key `t` shows the other variant of a theme with a light and a dark
// variant, in the two windows. `?scheme=light` or `?scheme=dark` in the
// address chooses a variant at the load. `scheme.ts` gives the rules.
//
// The renderer writes the list of the steps into the document, and `deck.ts`
// reads it. The state holds the index of the current step in that list.
//
// The deck option `duration` gives the length of the talk, and
// `?duration=` in the address replaces it. The speaker view then shows the
// time left under the timer, and the style sheet gives the pace its color.
//
// A move to a different slide in the present view runs a transition of the
// slide: `fade`, `slide` or `zoom`. The option of the slide or of the deck
// gives the kind, and `transition` in `interpreter.ts` holds the rules. A
// browser without the View Transitions API, and a reader who asks for reduced
// motion, get no transition.
//
// `?all` in the address shows every step in the handout view and on paper, as
// the key `a` of the handout view does. A print or a PDF of such an address
// then gets every step with no key. The speaker view opens with the same
// address, so it also shows every step.
//
// A frame of the embed element gets its source when its slide shows in the
// present view, after the load of the document. The speaker view and the
// handout view load no page. `embed.ts` gives the rules.
//
// A video of the video element plays while its slide and its step show in the
// present view, and a black screen, the menu and the overview pause it. The
// speaker view and the handout view show its poster. `video.ts` gives the
// rules. A sound of the audio element plays with the same rules, and
// `audio.ts` gives the rest.
//
// An image with `external true` has `loading="lazy"`, so the browser asks
// for its file when the image comes near the window. When the browser is idle
// after the load, the presenter asks for each other file in the background.
// The handout view, a print and the layout check ask for each file at once,
// and the check waits for each image. `images.ts` gives the rules.
//
// A number of a chart with the `count` option counts from one frame to the
// next after each change of the step. `chart.ts` gives the rules.
//
// The key `l` turns the laser pointer on and off. While it is on, a dot goes
// with the mouse or with a finger, in the two windows, and a click or a swipe
// does not change the step. `laser.ts` gives the rules.
//
// The key `x` turns the drawing on and off. While it is on, a drag of the
// mouse or of a finger draws a line on the slide, in the two windows. The key
// `h` changes the pen to the highlighter, and the key `c` removes the drawing.
// A change of the slide also removes it. `drawing.ts` gives the rules.
//
// A click with the Alt key makes the part of the slide under the mouse fill
// the window, in the two windows, and the next such click shows the full
// slide again. The key `z` turns on a zoom where a click with no key does the
// same. `Escape` and a change of the step show the full slide. `zoom.ts`
// gives the rules.
//
// The option `advance` of a slide or of the deck gives each step a time. The
// present view goes to the next step when the time ends, and the speaker
// view shows the time left. The key `a` stops and starts the clock, and
// `?paused` in the address stops it at the load. `advance.ts` gives the
// rules.
//
// The speaker view records the time that each step used while its timer
// runs, and the key `e` shows a table of the time of each slide, with the
// lines of the `advance` option. `?rehearse` in the address is a rehearsal:
// the clock of the steps does not run. `rehearse.ts` gives the rules.
//
// `?check` in the address of the present view runs the layout check after the
// load of the document, of its fonts and of each image. The check shows each
// step, finds the elements that go past an edge of the window and the lines of
// code that break, and writes a report into the document. `layout.ts` gives
// the rules. `?check=a11y` then runs axe-core at each step and in each view,
// when the document holds it. `check.ts` gives the rules, and the result of
// the two checks for `mix expresso --check`.

import {
  border,
  follow,
  fromHash,
  prevented,
  run,
  toHash,
  transition,
} from "./interpreter.ts";
import type { Event } from "./interpreter.ts";
import { commands } from "./program.ts";
import type { Builtin } from "./program.ts";
import { load as loadEmbeds } from "./embed.ts";
import { play as playVideos } from "./video.ts";
import { play as playAudios } from "./audio.ts";
import { idle, load as loadImages } from "./images.ts";
import { count, settleCounts } from "./chart.ts";
import { forget, place } from "./move.ts";
import { modeOf, pairs } from "./morph.ts";
import type { Pair } from "./morph.ts";
import { search } from "./search.ts";
import { audit, report, sentence } from "./layout.ts";
import type { Problem } from "./layout.ts";
import { accessibility, engine, write } from "./check.ts";
import { measure } from "./background.ts";
import { clock, left, pace, talkLength } from "./speaker.ts";
import {
  due,
  ended,
  isClock,
  LOOK,
  left as stepTime,
  message as clockMessage,
  resume,
  runs,
  start as startClock,
  text as stepText,
  update as updateClock,
  used,
} from "./advance.ts";
import {
  accepts,
  current,
  fresh,
  isMessage,
  isRequest,
  isSize,
  limit,
  message,
  size as sizeMessage,
  request,
  side,
  stamp,
  swipe,
  synced,
} from "./state.ts";
import type { State } from "./state.ts";
import {
  animate,
  apply,
  announce,
  announceOverview,
  deck as readDeck,
  elementBox,
  isSlideBox,
  laser,
  link,
  mediaPlays,
  onTimes,
  program as readProgram,
  scheme,
  mirror,
  showDrawing,
  showScheme,
  showTimes,
  showZoom,
  slideBox,
  stepLeft,
  text,
  timeLeft,
} from "./dom.ts";
import {
  drawing,
  extend,
  fits as drawingFits,
  isDrawing,
  message as drawingMessage,
  nearest,
  start as startLine,
  tool,
} from "./drawing.ts";
import type { Line } from "./drawing.ts";
import {
  isPointer,
  placeIn,
  placeOf,
  pointer,
  pointing,
  pointOf,
} from "./laser.ts";
import type { Place } from "./laser.ts";
import {
  fits as zoomFits,
  isZoom,
  message as zoomMessage,
  nearestIn,
  scaleOf,
  shown,
  target as zoomTarget,
  within,
  zoomable,
  zooming,
} from "./zoom.ts";
import type { Area } from "./zoom.ts";
import {
  begin,
  code as advanceLines,
  counted,
  HINT,
  move as moveTimes,
  rows,
  summary,
  waiting,
} from "./rehearse.ts";
import { fromAddress, next } from "./scheme.ts";
import { restore as restoreAssets } from "./assets.ts";
import { COMMAND_HOLDERS } from "./schema.ts";

// Each view gets its copy of the large files before the first render.
restoreAssets(document);

const deck = readDeck();
const program = readProgram();
const parameters = new URLSearchParams(location.search);
const isSpeaker = parameters.has("speaker");
// The program holds the first state, with the `progress` of the deck. The
// address gives the view, `every` and `paused`.
let state: State = {
  ...program.state,
  view: isSpeaker ? "speaker" : "present",
  every: parameters.has("all"),
  paused: parameters.has("paused"),
};

// The other window. The speaker view gets it from `window.opener`, and the
// present view gets it from `window.open`.
let partner: Window | null = isSpeaker
  ? (window.opener as Window | null)
  : null;

// The name of the window of the speaker view, and the name of the record in
// `sessionStorage` that this window is open.
const SPEAKER = "expresso-speaker";

// The target origin of each message to the other window. A page of a
// different site can load into that window, and it then gets no message. A
// document from a file has the origin "null", or "file://" in Safari. Neither
// works as a target, so such a document sends to "*".
const targetOrigin =
  window.origin === "null" || window.origin === "file://" ? "*" : window.origin;

// The timer of the speaker view starts at the first change of the slide or
// the step after the load. The step of the address at the load is not such a
// change, so a speaker view that opens at slide 3 also waits for a key. The
// key `r` sets the timer back to the start.
let started: number | null = null;

// True after the first state of the address shows.
let loaded = false;

// The lines of the drawing of the slide that shows, the line that the
// pointer draws now, or null, and the identifier of that pointer. The first
// state of the address shows before each later part of this file, so the
// values are here.
let lines: readonly Line[] = [];
let stroke: Line | null = null;
let strokePointer: number | null = null;

// The part of the slide that fills the window, or null for the full slide.
// The first state of the address shows before each later part of this file,
// so the value is here.
let zoomed: Area | null = null;

// The clock of the step that shows. `advance.ts` gives the rules.
let stepClock = startClock(state.index, runs(state), Date.now());

// True from the request of the present view after its reload until the time of
// the step arrives. The present view takes that time only then. The clock of
// the speaker view continues while the handout view of the present view stops
// the clock there, so a time that the present view did not ask for can end the
// step too early.
let clockAsked = false;

// True for a rehearsal: the clock of the steps does not run, so each step
// shows until the presenter presses a key.
const rehearsing = parameters.has("rehearse");

// The time that each step used while the timer of the speaker view runs.
// `rehearse.ts` gives the rules.
let times = waiting(state.index);

// The length of the talk, from the list of the steps or the address
// parameter `?duration=`. The speaker view opens with the address of the
// present view, so it gets the same parameter.
const total = talkLength(deck.duration, parameters.get("duration"));

// Write the timer, and the time left and the pace of a talk with a length.
function tick(): void {
  const elapsed = started === null ? 0 : Date.now() - started;
  text("speaker-timer", clock(elapsed));
  if (total !== null) {
    const done = current(state, deck)?.done ?? 0;
    timeLeft(left(elapsed, total), pace(elapsed, total, done));
  }
  const remaining = stepTime(stepClock, current(state, deck), Date.now());
  stepLeft(rehearsing ? HINT : stepText(remaining, runs(state)));
}

// Go to the next step when the time of the step ended. The present view
// calls this function four times each second, so a clock that the computer
// stopped for some time, such as in a window that does not show, also
// moves. The move is the move of a fragment of the address, so it gives each
// field of the option `reset` its first value, as each change of the step
// does. A step does not end while a video or a sound of its slide plays, so
// a clip that is longer than the time of its step plays to its end. The next
// step starts its time when the step ended, so a late look adds no time.
function advance(): void {
  const entry = current(state, deck);
  const next = entry?.next == null ? undefined : deck.steps[entry.next];
  const now = Date.now();
  if (
    entry !== undefined &&
    next !== undefined &&
    due(stepClock, entry, now) &&
    !mediaPlays(entry.slide)
  ) {
    const at = ended(stepClock, entry, now);
    show(
      fromHash(program, state, `#${next.slide}.${next.step}`, deck),
      true,
      at,
    );
  }
}

// The time of the state of this window. `state.ts` gives the rule of the time.
let time = 0;

// Send the position, the fields of the option `sync` and the variant of the
// theme to the other window, with a new time.
function send(): void {
  const now = Date.now();
  time = stamp(fresh(time, now), now);
  if (partner !== null && !partner.closed) {
    partner.postMessage(
      message(program, state, deck, time, scheme()),
      targetOrigin,
    );
  }
}

// Send the size of this window in CSS pixels to the speaker view. The speaker
// view lays out its pages at this size, so a part of the slide holds the same
// content in the two windows. `docs/architecture.md` gives the design.
function sendSize(): void {
  if (!isSpeaker && partner !== null && !partner.closed) {
    partner.postMessage(
      sizeMessage(window.innerWidth, window.innerHeight),
      targetOrigin,
    );
  }
}
// The size of the present window, as the speaker view got it.
let presentSize: Readonly<{ width: number; height: number }> | null = null;
window.addEventListener("resize", () => {
  if (isSpeaker) {
    // The scale of each page depends on the size of this window.
    mirror(presentSize);
  } else {
    sendSize();
  }
});

// The pairs of the morph from the slide of one state to the slide of another.
// `assets/src/morph.ts` gives the rules.
function morphs(before: State, after: State): Pair[] {
  const from = current(before, deck)?.slide;
  const to = current(after, deck)?.slide;
  const old =
    from === undefined ? null : document.getElementById(`slide-${from}`);
  const next = to === undefined ? null : document.getElementById(`slide-${to}`);
  if (from === undefined || to === undefined || old === null || next === null) {
    return [];
  }
  const mode = modeOf(border(before, after, deck) === to ? next : old);
  return pairs(old, next, mode);
}

// Apply a new state, and write its fragment. `replaceState` adds no entry to
// the history, so the back button of the browser does not go through the
// steps. A change of this window goes to the other window. A change from the
// other window and the state of the address at the load do not go to it. A
// message holds only the position, the fields of the option `sync` and the
// variant of the theme. A change to other data, such as the overview, sends no
// message. The state of the address at the load shows at once, with no
// transition and no text in the live region. `at` is the time for the clock
// of the steps.
function show(changed: State, local = true, at = Date.now()): void {
  if (changed === state) {
    return;
  }
  const before = state;
  const moved = changed.index !== state.index;
  const slideChanged =
    current(changed, deck)?.slide !== current(state, deck)?.slide;
  const sent = synced(program, state, changed);
  const change = loaded ? transition(state, changed, deck) : null;
  state = changed;
  stepClock = updateClock(stepClock, state.index, runs(state), at);
  if (moved) {
    times = moveTimes(times, state.index, Date.now());
  }
  // The browser runs the update of a transition later. The update then reads
  // the state of that time, so a fast second key does not show an old state.
  animate(
    change,
    () => {
      apply(state, deck, program);
      count();
      place();
    },
    () => morphs(before, changed),
  );
  if (moved && loaded) {
    announce(state, deck, slideChanged);
  }
  // The overview changes `selected` and not the step, so a screen reader
  // hears the selected slide at each change of it. A close of the overview
  // with no move gives the position again.
  if (
    state.overview &&
    (!before.overview || state.selected !== before.selected)
  ) {
    announceOverview(state.selected, !before.overview);
  } else if (before.overview && !state.overview && !moved) {
    announce(state, deck, true);
  }
  writeHash();
  if (local && sent) {
    send();
  }
  // The dot of the laser pointer goes away when the pointer turns off, and
  // while a view with no slide covers the slide. The next move of the mouse
  // shows it again.
  if (!pointing(state)) {
    laser(null);
  }
  // The drawing belongs to the slide that shows, so a change of the slide
  // removes it. The other window removes its own drawing at the same change.
  // A change with no drawing mode ends the line that the pointer draws.
  if (slideChanged) {
    lines = [];
    stroke = null;
  } else if (!drawing(state)) {
    finishStroke();
  }
  // The zoom belongs to the step that shows, so a change of the step shows
  // the full slide again, and so does the end of the zoom of the key `z`.
  // The other window gets the same change of the state, so it needs no
  // message of the zoom.
  if (moved || (before.zoom && !state.zoom)) {
    zoomTo(null, false);
  }
  showDrawing(shownLines(), state.view);
  if (document.readyState === "complete") {
    embeds();
  }
  // With `loop`, the `next` of the last step is the first step. A key for the
  // previous step does not make this move.
  videos(
    state.index < before.index && current(before, deck)?.next === state.index,
  );
  images();
  if (isSpeaker && loaded && moved && started === null) {
    started = Date.now();
    times = begin(state.index, started);
    tick();
  }
}

// Write the fragment of the state when it changes. WebKit counts each call of
// `replaceState`, and it throws after 100 calls in 10 seconds, such as for a
// held key. The rest of `show` must run after a refusal.
function writeHash(): void {
  const hash = toHash(state, deck);
  if (location.hash === hash) {
    return;
  }
  try {
    history.replaceState(null, "", hash);
  } catch {
    // The next change writes the fragment.
  }
}

// Load the pages of the current slide. The present view of this window shows
// the slide, so the speaker view loads no page. The layout check and the
// export of the PDF and the PNG files load no page, because the content of a
// third-party page is not trusted and their browser has no operating system
// sandbox. The fallback of each embed shows in its place.
const noEmbeds = parameters.has("check") || parameters.has("noembeds");
function embeds(): void {
  const entry = current(state, deck);
  if (
    !noEmbeds &&
    !isSpeaker &&
    state.view === "present" &&
    entry !== undefined
  ) {
    loadEmbeds(entry.slide);
  }
}

// Play the videos and the sounds of the current slide. Only the present view
// of this window plays them, so the speaker view and the handout view show
// the poster of a video and play no sound. `wrapped` is true for the move of
// `loop` from the last step to the first step. `media.ts` gives the rules.
function videos(wrapped = false): void {
  const entry = current(state, deck);
  const present = !isSpeaker && state.view === "present";
  const slide = present && entry !== undefined ? entry.slide : null;
  const covered = state.blank || state.menu || state.overview;
  playVideos(slide, entry?.step ?? 1, covered, wrapped);
  playAudios(slide, entry?.step ?? 1, covered, wrapped);
}

// The handout view shows each page, so it asks for the file of each image
// with `external true`. A page of the handout view then shows its image when
// the presenter goes to it, and a print of the view has each image.
function images(): void {
  if (state.view === "handout") {
    void loadImages();
  }
}

// Open the speaker view, or show the window of the speaker view again. The
// name of the window makes sure that a second `s` opens no second window. The
// address gives the variant of the theme that this window shows. A second `s`
// does not change the address of an open speaker view, because a new address
// loads the window again, and its timer then starts again at 0:00. After a
// reload of this window, `partner` is null, but the speaker view can be open.
// `window.open` with no address returns that window and does not load it
// again. Each other window, such as a new one at `about:blank`, gets the
// address.
function openSpeaker(): void {
  if (partner !== null && !partner.closed) {
    partner.focus();
    return;
  }
  const found = window.open("", SPEAKER);
  partner = found;
  recordPartner();
  if (found === null) {
    return;
  }
  if (!empty(found) && opened(found)) {
    found.focus();
    send();
    return;
  }
  const address = new URL(location.href);
  address.searchParams.set("speaker", "");
  const chosen = scheme();
  if (chosen === null) {
    address.searchParams.delete("scheme");
  } else {
    address.searchParams.set("scheme", chosen);
  }
  address.hash = toHash(state, deck);
  found.location.href = address.href;
}

// Tell if the browser loaded this document again from the same address.
function reloaded(): boolean {
  const entry = performance.getEntriesByType("navigation")[0] as
    PerformanceNavigationTiming | undefined;
  return entry?.type === "reload";
}

// Write a record that the speaker view is open, or remove it, for the next
// load of this tab. `sessionStorage` belongs to one tab, and it stays after a
// reload. The present view calls this function when it gets its partner, and at
// the event `pagehide`, because the presenter can close the speaker view. The
// event alone is not sufficient: WebKit does not give it for a reload that comes
// before the event `load`. A browser can refuse the storage, for example in a
// frame with a sandbox. The next load then finds no record.
function recordPartner(): void {
  try {
    if (partner !== null && !partner.closed) {
      sessionStorage.setItem(SPEAKER, "open");
    } else {
      sessionStorage.removeItem(SPEAKER);
    }
  } catch {
    // The next message of the speaker view makes the connection.
  }
}

// Tell if this tab has the record of an open speaker view.
function partnerRecorded(): boolean {
  try {
    return sessionStorage.getItem(SPEAKER) !== null;
  } catch {
    return false;
  }
}

// After a reload of the present view, find the speaker view again. Without a
// partner, the timed advance would move this window alone, and the speaker
// view would not know it. `window.open` with no address returns the open
// speaker view and does not load it again. A browser that blocks the call
// gives null, and the next message of the speaker view makes the connection.
// The call opens an empty window when no speaker view is open, so this
// function makes the call only with the record of an open speaker view. The
// record can be old, for example after a crash of the browser. This function
// then closes the empty window and removes the record. It asks only after a
// reload, because the record at a first load can come from a different deck in
// the same tab. The speaker view answers the request with its state, which
// holds the field `paused`, and with the time that the step used.
function reconnect(): void {
  if (isSpeaker || !reloaded() || !partnerRecorded()) {
    return;
  }
  const found = window.open("", SPEAKER);
  if (found === null) {
    return;
  }
  if (empty(found)) {
    found.close();
    recordPartner();
    return;
  }
  if (opened(found)) {
    partner = found;
    clockAsked = true;
    found.postMessage(request(), targetOrigin);
  }
}

// Tell if a window shows no document yet. A browser refuses to read the
// address of a document from another origin, such as from another file.
function empty(other: Window): boolean {
  try {
    return other.location.href === "about:blank";
  } catch {
    return false;
  }
}

// Put the document in full screen, or take it out. A browser can refuse, for
// example in a frame, and the document then stays as it is.
function fullscreen(): void {
  if (document.fullscreenElement) {
    document.exitFullscreen().catch(() => undefined);
  } else if (document.fullscreenEnabled) {
    document.documentElement.requestFullscreen().catch(() => undefined);
  }
}

// Show the other variant of a theme with a light and a dark variant, in this
// window and in the other window. A document with one variant has no
// `data-variants`, and the key then changes nothing.
function switchScheme(): void {
  if (!document.documentElement.hasAttribute("data-variants")) {
    return;
  }
  const dark =
    window.matchMedia?.("(prefers-color-scheme: dark)").matches === true;
  showScheme(next(scheme(), dark));
  send();
}

// The address can choose a variant, such as `?scheme=dark`. The speaker view
// gets the variant of the present view in this way.
showScheme(fromAddress(parameters.get("scheme")));

if (isSpeaker) {
  document.title = `Speaker view: ${document.title}`;
  tick();
  setInterval(tick, 250);
}

// The present view moves the steps of a deck with a time. The layout check
// shows each step itself, so it runs with no clock.
if (
  !isSpeaker &&
  !rehearsing &&
  !parameters.has("check") &&
  deck.steps.some((step) => step.advance !== null)
) {
  setInterval(advance, LOOK);
}

// The first application of the state gives the progress bar its width. The
// numbers of a chart with the `count` option get the values of their step.
apply(state, deck, program);
count();
place();

// A part of a formula with `move_to` moves by a distance that `move.ts`
// measures. A new size of the window and a font that loads change the
// distance. A drag of the window edge sends many `resize` events in one
// frame, so the measure waits for the next frame, and one measure serves all
// the events of the frame.
let placeQueued = false;
window.addEventListener("resize", () => {
  if (!placeQueued) {
    placeQueued = true;
    requestAnimationFrame(() => {
      placeQueued = false;
      place();
    });
  }
});
if ("fonts" in document) {
  const again = (): void => {
    forget();
    place();
  };
  document.fonts.addEventListener("loadingdone", again);
  void document.fonts.ready.then(again);
}

// The state of the address sends no message. Before this rule, a reload of
// the speaker view sent its old state, and the present view lost its black
// screen. The speaker view asks the present view for its state, and the
// answer of the present view moves the speaker view.
show(fromHash(program, state, location.hash, deck), false);
loaded = true;
if (isSpeaker && partner !== null && !partner.closed) {
  partner.postMessage(request(), targetOrigin);
}
reconnect();
if (!isSpeaker) {
  window.addEventListener("pagehide", recordPartner);
}

// `show` does nothing when the fragment gives no new step, so the video of the
// first step needs its own call, and so do the images of a handout view.
videos();
images();

// The lists of the videos and of the sounds come after this script in the
// document, because they hold each file. The presenter thus starts before
// the browser received a large file, and the call above finds no list. The
// video of the current step plays when the browser read the whole document.
if (document.readyState === "loading") {
  document.addEventListener("DOMContentLoaded", () => videos(), { once: true });
}

// The pages load after the document, so the slides show at once. A page that
// loads slowly then does not hold the load of the document.
if (document.readyState === "complete") {
  embeds();
} else {
  window.addEventListener("load", embeds, { once: true });
}
window.addEventListener("online", embeds);

// The first slide shows before the load of the document. When the browser is
// idle after the load, the presenter asks for the file of each image with
// `external true`, so a slide later in the talk shows its image at once. A
// print also asks for each file. The print does not wait for a file that it
// asks for, but the background load usually has each file before then.
const background = (): void => idle(() => void loadImages());
if (document.readyState === "complete") {
  background();
} else {
  window.addEventListener("load", background, { once: true });
}
window.addEventListener("beforeprint", () => void loadImages());

// The layout check measures each step, and then it shows the current step
// again. The images of a document load after the script, so the check waits
// for the load of the document. An image with `external true` loads only near
// the window, so the check also asks for each such file, and it waits until
// each image is complete. A lazy image has no size before then, and the check
// does not find an image that is too large. An error of the check shows the
// current step again and goes to the console, as each problem of the check
// does. The result then holds the error and each problem of the layout that
// the check found before it. A number that counts gets the text of each step
// at once, and it counts to the text of the current step after the check.
//
// A browser loads a font face only for a layout that needs it, and each slide
// but one has no layout. The check thus loads each face first, such as the
// math font of a formula on a later slide.
function check(): void {
  let problems: readonly Problem[] = [];
  const faces: Promise<unknown>[] = [];
  document.fonts.forEach((face) => {
    faces.push(face.load().catch(() => undefined));
  });
  Promise.all(faces)
    .then(() => document.fonts.ready)
    .then(() => {
      forget();
      return loadImages();
    })
    .then(async () => {
      const show = (index: number): void => {
        apply({ ...state, index }, deck, program);
        settleCounts();
        place();
      };
      // The audit leaves the last step on the screen. Each check shows the
      // current step again after it ends. A change of the step here, with the
      // animations on, would start transitions that axe-core then reads.
      problems = audit(deck.steps, show);
      report(problems);
      const axe = parameters.get("check") === "a11y" ? engine() : undefined;
      const findings =
        axe === undefined
          ? null
          : await accessibility(
              deck.steps,
              show,
              views(),
              axe,
              undefined,
              measure,
            );
      apply(state, deck, program);
      count();
      write({
        width: window.innerWidth,
        height: window.innerHeight,
        layout: problems.map(sentence),
        accessibility: findings,
      });
    })
    .catch((reason: unknown) => {
      apply(state, deck, program);
      count();
      console.error("Expresso layout check failed:", reason);
      write({
        width: window.innerWidth,
        height: window.innerHeight,
        layout: problems.map(sentence),
        accessibility: null,
        error: String(reason),
      });
    });
}

// The views that the accessibility check reads after the steps, each with
// the function that shows it.
function views(): (readonly [string, () => void])[] {
  const open = (changed: State) => (): void => {
    apply(changed, deck, program);
    settleCounts();
  };
  return [
    ["The present view", open(state)],
    ["The menu", open({ ...state, menu: true })],
    ["The list of keys", open({ ...state, help: true })],
    ["The overview", open({ ...state, overview: true })],
    ["The handout view", open({ ...state, view: "handout" })],
  ];
}

if (parameters.has("check") && !isSpeaker) {
  if (document.readyState === "complete") {
    check();
  } else {
    window.addEventListener("load", check, { once: true });
  }
}

// Call a built-in function of the program.
function call(builtin: Builtin): void {
  switch (builtin) {
    case "open_speaker":
      openSpeaker();
      break;
    case "fullscreen":
      fullscreen();
      break;
    case "reset_timer":
      started = null;
      times = waiting(state.index);
      tick();
      break;
    case "switch_scheme":
      switchScheme();
      break;
    case "clear_drawing":
      lines = [];
      stroke = null;
      redraw();
      break;
    case "zoom_out":
      zoomTo(null);
      break;
    case "show_times": {
      const table = rows(deck, counted(times, Date.now()));
      showTimes(table, summary(table), advanceLines(table));
      break;
    }
    default: {
      // The type check finds each built-in function that has no branch. The
      // program comes from the renderer with no examination, so a function
      // that the script does not know stops the script at once.
      const unknown: never = builtin;
      throw new Error(
        `An unknown built-in function: ${JSON.stringify(unknown)}`,
      );
    }
  }
}

// Run one event with the program. The browser does not use a key or a click
// that changes the state or calls a built-in function. The browser uses each
// other key, so the arrow keys and the space bar scroll the pages of the
// handout view. The browser also follows a link of the `goto` option that the
// program does not use, such as in the handout view.
function handle(input: Event, event?: UIEvent): void {
  const result = run(program, deck, state, input);
  // A held key that the program ignores still stops the default operation of
  // the browser, as its first event did. Thus a held space bar does not scroll.
  const first =
    input.kind === "key" && input.repeat === true
      ? run(program, deck, state, { ...input, repeat: false })
      : result;
  if (prevented(state, first)) {
    event?.preventDefault();
  }
  show(result.state);
  for (const builtin of result.effects) {
    call(builtin);
  }
}

// A key with Control, Alt or Meta goes to the browser, and so does a key in a
// field of text, such as the search of the list of keys. A key on an element
// inside the list of keys also goes to the browser, so `Tab` moves the focus
// to a section, and `Enter` or the space bar opens it. `Escape` in the list
// closes the dialog, and the browser then sends `close`. A key in the table
// of the times goes to the browser too, so the step does not change under
// the table, and `Escape` closes it. A modifier key or a lock key alone, and
// a key while an input method composes a character, also go to the browser.
// Thus Shift between two digits keeps the digits.
const ALONE = new Set([
  "Shift",
  "CapsLock",
  "Control",
  "Alt",
  "AltGraph",
  "Meta",
  "NumLock",
  "Dead",
  "Process",
  "Unidentified",
]);
document.addEventListener("keydown", (event: KeyboardEvent) => {
  if (event.ctrlKey || event.altKey || event.metaKey) {
    return;
  }
  if (event.isComposing || ALONE.has(event.key)) {
    return;
  }
  const target = event.target as Element | null;
  const inside = (selector: string) => target?.closest?.(selector) != null;
  if (inside(EDITABLE) || inside("#help") || inside("#times")) {
    return;
  }
  // `Enter` and the space bar on the button of the menu press the button.
  if (inside(MENU_BUTTON) && (event.key === "Enter" || event.key === " ")) {
    return;
  }
  if (target !== tabbed) {
    tabbed = null;
  }
  if (
    OPERATE.has(event.key) &&
    inside(CONTROLS) &&
    (tabbed !== null || target?.matches(":focus"))
  ) {
    return;
  }
  handle(
    { kind: "key", key: event.key, code: event.code, repeat: event.repeat },
    event,
  );
});

// The controls of a sound or of a video. After `Tab` moved the focus to them,
// they use the keys of `OPERATE`, and each other key goes to the program.
//
// After a press of a mouse, a pen or a finger, the next key goes to the
// program. Chromium gives the focus to the button of the controls under the
// pointer, and the document then gets no key and no event of the pointer. It
// gets `focusin` in the press, so the medium loses the focus there. This does
// not stop the press or a drag. The menu of the controls takes the focus when
// it opens, and `:focus-within` does not match for it, so the menu stays open.
//
// Firefox sends no `focusin` for the controls, and the medium does not match
// `:focus`. The document gets each key there, so `tabbed` holds the element
// that had the focus at the end of the last `Tab`.
const CONTROLS = "audio[controls], video[controls]";
const OPERATE = new Set([
  " ",
  "Enter",
  "ArrowLeft",
  "ArrowRight",
  "ArrowUp",
  "ArrowDown",
]);
let tabbed: EventTarget | null = null;
document.addEventListener("keyup", (event: KeyboardEvent) => {
  if (event.key === "Tab") {
    tabbed = event.target;
  }
});
document.addEventListener("focusin", (event: FocusEvent) => {
  const target = event.target as HTMLElement;
  if (target.matches(CONTROLS) && target.matches(":active:focus-within")) {
    target.blur();
  }
});

// The button of the menu, for a touch screen with no keyboard. The style
// sheet shows it only when the main pointer is coarse. A click on it is the
// key `m`, so the program decides what it does, and the button opens the
// same menu as the key. The click does not go on to the handler of the
// document, so it does not zoom or change the step. A press on it does not
// start a line of the drawing.
const MENU_BUTTON = "#menu-button";
const menuButton = document.getElementById("menu-button");
menuButton?.addEventListener("click", (event: MouseEvent) => {
  event.stopPropagation();
  handle({ kind: "key", key: "m" }, event);
});
menuButton?.addEventListener("pointerdown", (event: PointerEvent) => {
  event.stopPropagation();
});

const EDITABLE = "input, textarea, select, [contenteditable]";

// The list of keys is a `dialog`. The browser closes it at `Escape` and at a
// click outside it, and the state then follows. The search runs at each
// change of the text.
const keys = document.getElementById("help");
keys?.addEventListener("close", () => {
  if (state.help) {
    show({ ...state, help: false });
  }
});
keys?.addEventListener("input", (event: globalThis.Event) => {
  const field = event.target as HTMLInputElement | null;
  if (field?.id === "help-filter") {
    search(keys, field.value);
  }
});

// The three kinds of element that hold commands: a link of the `goto` option,
// a page of the overview and a row of the menu. `schema.ts` gives them.
const { link: LINK, page: PAGE, row: ROW } = COMMAND_HOLDERS;

// The elements that use a click themselves.
const INTERACTIVE =
  "a, button, input, select, textarea, label, summary, audio, video, iframe, [contenteditable]";

// A browser that does not know `closedby` does not close the table of the
// times at a click on its backdrop, so the script closes it. A click on the
// padding also has the dialog as its target.
function closeTimesAtBackdrop(event: MouseEvent): void {
  const target = event.target as Element | null;
  const table = target?.closest?.("#times");
  if (table && table === target && outside(table, event)) {
    (table as HTMLDialogElement).close();
  }
}

// True for a click that goes to the browser: a click with a modifier or with
// a button other than the main button, a click on an interactive element, and
// a click that ends a selection of text. A link with commands is not such an
// element, because the program decides what a click on it does.
function ignores(event: MouseEvent): boolean {
  if (event.button !== 0) {
    return true;
  }
  if (event.ctrlKey || event.altKey || event.metaKey || event.shiftKey) {
    return true;
  }
  closeTimesAtBackdrop(event);
  const target = event.target as Element | null;
  if (browserTarget(target)) {
    return true;
  }
  return window.getSelection?.()?.isCollapsed === false;
}

// True for a target whose click or swipe goes to the browser: an element
// inside the list of keys, the table of the times or an interactive element.
function browserTarget(target: Element | null): boolean {
  // The backdrop of the list of keys has the dialog itself as its target, and
  // a click or a swipe there closes the list.
  const list = target?.closest?.("#help");
  if (list && list !== target) {
    return true;
  }
  // A click in the table of the times selects its text, and a click on its
  // backdrop closes it. A swipe scrolls its lines. These do not change the
  // step.
  if (target?.closest?.("#times")) {
    return true;
  }
  const interactive = target?.closest?.(INTERACTIVE);
  return interactive != null && !interactive.matches(LINK);
}

// True for a click outside the box of an element, such as on a backdrop.
function outside(element: Element, event: MouseEvent): boolean {
  const box = element.getBoundingClientRect();
  return (
    event.clientX < box.left ||
    event.clientX > box.right ||
    event.clientY < box.top ||
    event.clientY > box.bottom
  );
}

// The commands of the nearest element under a click that holds commands, or
// null. The renderer writes them on the page of the last step of each slide,
// for the overview, and on each row of the menu. A link of the `goto` option
// holds only its number in `data-link`, and the renderer writes the commands
// of each link into the element `expresso-links`. Thus the HTML of a deck can
// give a link no commands that the compiler did not make. The script reads
// commands only from these three kinds of element. The selectors examine only
// the tag, the class, the id and the attribute, so these names are reserved.
// In the overview, the style sheet stops a click on the content of a page, so
// the click finds the page and not a link on it.
function element(event: MouseEvent) {
  const target = event.target as Element | null;
  const holder = target?.closest?.(`${LINK}, ${PAGE}, ${ROW}`) as
    HTMLElement | null | undefined;
  if (holder?.matches(LINK)) {
    return link(holder.dataset.link);
  }
  const text = holder?.dataset.commands;
  return text === undefined ? null : commands(text);
}

// The place on the slide of a point of the window, or null for a point
// outside the part of the slide that shows. With a zoom, the box of the slide
// is larger than that part, and in the speaker view it covers the notes.
function placeAt(x: number, y: number): Place | null {
  const place = placeIn(x, y, slideBox(state.view));
  return place !== null && within(place, shown(zoomed)) ? place : null;
}

// Put the dot of the laser pointer at a place on the slide, or hide it. The
// place comes from the mouse of this window, or from the other window.
function point(place: Place | null): void {
  const box = slideBox(state.view);
  const visible =
    place !== null &&
    box !== null &&
    pointing(state) &&
    within(place, shown(zoomed));
  laser(visible ? pointOf(place, box) : null);
}

// Move the dot to the mouse or to the finger, and send its place to the
// other window. The place is a part of the slide, so the dot is on the same
// part of the slide in a window of a different size. The dialog of the times
// covers the slide, so a move on it does not move the dot.
function track(event: PointerEvent): void {
  if (!pointing(state) || onTimes(event)) {
    return;
  }
  trackPlace(placeAt(event.clientX, event.clientY));
}

function trackPlace(place: Place | null): void {
  point(place);
  if (partner !== null && !partner.closed) {
    partner.postMessage(pointer(place), targetOrigin);
  }
}

function shownLines(): readonly Line[] {
  return stroke === null ? lines : [...lines, stroke];
}

// Show the drawing in this window, and send it to the other window.
function redraw(): void {
  showDrawing(shownLines(), state.view);
  if (partner !== null && !partner.closed) {
    partner.postMessage(
      drawingMessage(shownLines(), current(state, deck)),
      targetOrigin,
    );
  }
}

// Put the line that the pointer draws with the lines of the drawing.
function finishStroke(): void {
  if (stroke !== null) {
    lines = [...lines, stroke];
    stroke = null;
  }
  strokePointer = null;
}

// The end of the line, when the pointer that draws it lifts. A second finger
// does not end it.
function endStroke(event: PointerEvent): void {
  if (event.pointerId === strokePointer) {
    finishStroke();
  }
}

// Start a line at the pointer, when the drawing is on and the pointer is on
// the slide. A press with the Alt key is the start of a click that zooms, so
// it draws no line. A press on the dialog of the times draws no line. While a
// line is open, a press of a second finger draws no line.
function startStroke(event: PointerEvent): void {
  if (!drawing(state) || event.button !== 0 || event.altKey || onTimes(event)) {
    return;
  }
  if (stroke !== null && event.pointerId !== strokePointer) {
    return;
  }
  const place = placeAt(event.clientX, event.clientY);
  if (place !== null) {
    finishStroke();
    stroke = startLine(tool(state), place);
    strokePointer = event.pointerId;
    redraw();
  }
}

// Add the place of the pointer to the line. A drag past an edge of the part
// of the slide that shows continues along that edge. A move of a second finger
// adds no point.
function continueStroke(event: PointerEvent): void {
  const box = slideBox(state.view);
  if (stroke === null || box === null || event.pointerId !== strokePointer) {
    return;
  }
  const place = nearest(event.clientX, event.clientY, box);
  const longer = extend(stroke, nearestIn(place, shown(zoomed)));
  if (longer !== stroke) {
    stroke = longer;
    redraw();
  }
}

document.addEventListener("pointermove", (event: PointerEvent) => {
  track(event);
  continueStroke(event);
});
document.addEventListener("pointerdown", (event: PointerEvent) => {
  pressedOverlay = overlayOpen();
  track(event);
  startStroke(event);
});
// The end of a drag. The line stays in the drawing of the slide.
document.addEventListener("pointerup", endStroke);
document.addEventListener("pointercancel", endStroke);
// The browser can drag an image or a link. That drag stops the pointer
// events, so it stops the line and the dot.
document.addEventListener("dragstart", (event: DragEvent) => {
  if (drawing(state) || pointing(state)) {
    event.preventDefault();
  }
});
// The box of the slide changes with the size of the window.
window.addEventListener("resize", () => {
  showDrawing(shownLines(), state.view);
});

// Show an area of the slide, or the full slide with null. A change from this
// window goes to the other window. The drawing is on the box of the slide,
// so it moves with the slide.
function zoomTo(area: Area | null, local = true): void {
  if (area === zoomed) {
    return;
  }
  zoomed = area;
  showZoom(area === null ? null : scaleOf(area));
  showDrawing(shownLines(), state.view);
  if (local && partner !== null && !partner.closed) {
    partner.postMessage(zoomMessage(area, current(state, deck)), targetOrigin);
  }
}

// True for a click that zooms: a click of the main button with the Alt key,
// or with no key while the zoom is on. The window must show a slide. A click
// on the dialog of the times does not zoom.
function zooms(event: MouseEvent): boolean {
  if (
    event.button !== 0 ||
    event.ctrlKey ||
    event.metaKey ||
    event.shiftKey ||
    onTimes(event)
  ) {
    return false;
  }
  return event.altKey ? zoomable(state) : zooming(state);
}

// Zoom to the element of the slide under a click, or around the point of a
// click outside each element. A click on a zoomed slide shows the full slide
// again. A click outside the part of the slide that shows, such as on the
// notes of the speaker view, does nothing.
function zoomAt(event: MouseEvent): void {
  const slide = slideBox(state.view);
  const place = placeAt(event.clientX, event.clientY);
  if (slide === null || place === null) {
    return;
  }
  // The browser saves the target of a link at a click with the Alt key.
  event.preventDefault();
  if (zoomed !== null) {
    zoomTo(null);
    return;
  }
  const element = elementBox(event.target as Element | null);
  zoomTo(zoomTarget(place, element, slide));
}

// The transition of the zoom moves the slide for some time. The drawing is
// on the box of the slide, so it follows that box at each frame until the
// transition ends. In a view with no slide, such as the handout view, `settle`
// finds no slide, so the frames stop there.
let moving = false;

function followSlide(): void {
  showDrawing(shownLines(), state.view);
  moving &&= slideBox(state.view) !== null;
  if (moving) {
    requestAnimationFrame(followSlide);
  }
}

document.addEventListener("transitionrun", (event: TransitionEvent) => {
  const slide = isSlideBox(event.target, state.view);
  if (slide && event.propertyName === "transform" && !moving) {
    moving = true;
    requestAnimationFrame(followSlide);
  }
});

function settle(event: TransitionEvent): void {
  if (isSlideBox(event.target, state.view)) {
    moving = false;
    showDrawing(shownLines(), state.view);
  }
}

document.addEventListener("transitionend", settle);
document.addEventListener("transitioncancel", settle);

// The mouse left the window, so the dot goes away in the two windows. A
// finger that leaves the screen keeps the dot at its place.
document.addEventListener("pointerout", (event: PointerEvent) => {
  if (
    pointing(state) &&
    event.pointerType === "mouse" &&
    event.relatedTarget === null
  ) {
    trackPlace(null);
  }
});

// True when the last press began while the table of the times or the list of
// keys was open. Light dismiss of an older Chromium closes the dialog at
// `pointerup`, so the click of a tap then has the element under the finger as
// its target. This click must not change the step.
let pressedOverlay = false;

function overlayOpen(): boolean {
  return ["times", "help"].some(
    (id) => (document.getElementById(id) as HTMLDialogElement | null)?.open,
  );
}

document.addEventListener("pointercancel", () => {
  pressedOverlay = false;
});

document.addEventListener("click", (event: MouseEvent) => {
  if (pressedOverlay) {
    pressedOverlay = false;
    closeTimesAtBackdrop(event);
    return;
  }
  if (zooms(event)) {
    zoomAt(event);
    return;
  }
  // While the laser pointer is on, a click moves the dot only. While the
  // drawing is on, a click draws. Thus the browser does not follow a link.
  if (pointing(state) || drawing(state)) {
    const target = event.target as Element | null;
    if (target?.closest?.("a[href]")) {
      event.preventDefault();
    }
    return;
  }
  if (ignores(event)) {
    return;
  }
  handle(
    {
      kind: "click",
      region: side(event.clientX, window.innerWidth),
      element: element(event),
    },
    event,
  );
});

// The start of a movement of one finger, or null. A second finger, as for a
// zoom, stops the swipe. A movement that starts on a target of the browser,
// such as a slider or the lines of the table of the times, is not a swipe.
let touched: { x: number; y: number } | null = null;

document.addEventListener(
  "touchstart",
  (event: TouchEvent) => {
    const finger = event.touches[0];
    touched =
      event.touches.length === 1 &&
      finger !== undefined &&
      !browserTarget(event.target as Element | null)
        ? { x: finger.clientX, y: finger.clientY }
        : null;
  },
  { passive: true },
);

document.addEventListener(
  "touchend",
  (event: TouchEvent) => {
    const finger = event.changedTouches[0];
    const start = touched;
    touched = null;
    // While the laser pointer is on, a movement of a finger moves the dot.
    // While the drawing is on, it draws a line. While the zoom is on, only a
    // tap has an effect.
    if (
      start === null ||
      finger === undefined ||
      pointing(state) ||
      drawing(state) ||
      zooming(state)
    ) {
      return;
    }
    const direction = swipe(finger.clientX - start.x, finger.clientY - start.y);
    if (direction !== undefined) {
      handle({ kind: "swipe", direction });
    }
  },
  { passive: true },
);

// The presenter can also type a fragment into the address bar.
window.addEventListener("hashchange", () => {
  show(fromHash(program, state, location.hash, deck));
});

// Tell if a window is a window that this window opened. The speaker view has
// this window as its `opener`. A frame of the document, such as the page of an
// embed, has no opener, so it cannot become the partner of the present view.
function opened(source: Window | null): boolean {
  try {
    return source !== null && source.opener === window;
  } catch {
    return false;
  }
}

// A message from the other window. A message from each other window, or from
// a different origin, has no effect. After a reload, the present view
// finds the speaker view again. If the browser blocked that search, the next
// message of the speaker view makes the connection. The present view answers
// a request of the speaker view with its full state and its own time. The
// speaker view answers a request of the present view with its state. For a
// step with a time, each window also sends the time that the step used.
window.addEventListener("message", (event: MessageEvent<unknown>) => {
  const source = event.source as Window | null;
  // A page of a different site in the other window keeps the identity of
  // that window, so the source alone does not identify the other window.
  if (event.origin !== window.origin) {
    return;
  }
  if (partner === null && !isSpeaker && opened(source)) {
    partner = source;
    recordPartner();
  }
  if (partner === null || source !== partner) {
    return;
  }
  if (isRequest(event.data)) {
    const entry = current(state, deck);
    const now = Date.now();
    if (isSpeaker) {
      // The present view asks after its reload. The speaker view then has the
      // state that the presenter saw last, such as a stopped clock.
      time = stamp(fresh(time, now), now);
      partner.postMessage(
        message(program, state, deck, time, scheme()),
        targetOrigin,
      );
    } else {
      // The size comes first, so the speaker view has the layout of the
      // slide when the state arrives.
      sendSize();
      const own = fresh(time, now);
      partner.postMessage(
        message(program, state, deck, own, scheme()),
        targetOrigin,
      );
      // A speaker view that loads after a line also gets the drawing, and
      // one that loads after a zoom gets the zoom.
      if (shownLines().length > 0) {
        partner.postMessage(drawingMessage(shownLines(), entry), targetOrigin);
      }
      if (zoomed !== null) {
        partner.postMessage(zoomMessage(zoomed, entry), targetOrigin);
      }
    }
    // The clock comes after the state, which can move the other window to a
    // different step.
    if (entry !== undefined && stepTime(stepClock, entry, now) !== null) {
      partner.postMessage(
        clockMessage(entry, used(stepClock, now)),
        targetOrigin,
      );
    }
    return;
  }
  // The size of the present window. The speaker view lays out its pages at
  // this size. The measure of a formula depends on the layout, so it starts
  // again.
  if (isSize(event.data)) {
    if (isSpeaker) {
      presentSize = event.data;
      if (mirror(presentSize)) {
        forget();
        place();
        showDrawing(shownLines(), state.view);
      }
    }
    return;
  }
  // The place of the laser pointer of the other window. The message holds no
  // state, so it has no time.
  if (isPointer(event.data)) {
    point(placeOf(event.data));
    return;
  }
  // The drawing of the other window. It replaces the drawing of this window,
  // and an empty list removes it. A message for a different slide crossed a
  // change of the slide, so this window drops it.
  if (isDrawing(event.data)) {
    if (!drawingFits(event.data, current(state, deck))) {
      return;
    }
    lines = event.data.lines;
    stroke = null;
    showDrawing(lines, state.view);
    return;
  }
  // The zoom of the other window. Null shows the full slide. A message for a
  // different step crossed a change of the step, so this window drops it.
  if (isZoom(event.data)) {
    if (zoomFits(event.data, current(state, deck))) {
      zoomTo(event.data.area, false);
    }
    return;
  }
  // The time that the step of the other window used. It comes after the
  // state in the answer to a request, so the step of this window agrees with
  // it. A message for a different step crossed a change of the step, so this
  // window drops it.
  if (isClock(event.data)) {
    const entry = current(state, deck);
    if (
      (isSpeaker || clockAsked) &&
      entry?.slide === event.data.slide &&
      entry.step === event.data.step
    ) {
      stepClock = resume(state.index, event.data.used, runs(state), Date.now());
    }
    clockAsked = false;
    return;
  }
  if (!isMessage(event.data)) {
    return;
  }
  const now = Date.now();
  const incoming = limit(event.data.time, now);
  if (!accepts(fresh(time, now), incoming, isSpeaker)) {
    return;
  }
  time = incoming;
  showScheme(event.data.scheme);
  show(follow(program, state, event.data, deck), false);
});
