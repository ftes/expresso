// The code that reads the document and writes to it.
//
// `interpreter.ts` does not touch the document, and this module does not
// decide the next state. `main.ts` connects the two.

import { move, parse } from "./deck.ts";
import { path as linePath } from "./drawing.ts";
import type { Line } from "./drawing.ts";
import type { Deck } from "./deck.ts";
import { helpMode } from "./interpreter.ts";
import { search } from "./search.ts";
import type { Transition } from "./interpreter.ts";
import { visible } from "./morph.ts";
import type { Pair } from "./morph.ts";
import { links as linkCommands, parse as parseProgram } from "./program.ts";
import type { Program, Projections } from "./program.ts";
import type { Commands, WrittenLinks } from "./schema.ts";
import { label } from "./rehearse.ts";
import type { Row } from "./rehearse.ts";
import { fromAddress } from "./scheme.ts";
import type { Scheme } from "./scheme.ts";
import { clock, position } from "./speaker.ts";
import type { Pace } from "./speaker.ts";
import { current } from "./state.ts";
import type { State, View } from "./state.ts";
import type { Box } from "./laser.ts";
import type { Scale } from "./zoom.ts";

// Read the list of the steps from the element `expresso-deck`, where the
// renderer writes it as JSON. A document with no list is a defect of the
// renderer, so an error here is correct.
export function deck(): Deck {
  const element = document.getElementById("expresso-deck");
  if (element === null) {
    throw new Error("The document has no list of the steps");
  }
  return parse(element.textContent ?? "");
}

// Read the program of the presenter from the element `expresso-program`, where
// the renderer writes it as JSON. A document with no program is a defect of the
// renderer, so an error here is correct.
export function program(): Program {
  const element = document.getElementById("expresso-program");
  if (element === null) {
    throw new Error("The document has no program of the presenter");
  }
  return parseProgram(element.textContent ?? "");
}

// The commands of the links of the `goto` option, from the first call. The
// renderer writes them as JSON into the element `expresso-links`, in the
// order of the numbers that the links hold in `data-link`. A deck with no link
// has no such element. The renderer writes this list and the script into the
// same document, so the script trusts the list, as it trusts the program.
let written: WrittenLinks | undefined;

// Return the commands of the link with a number, or null for a number that the
// renderer did not write.
export function link(number: string | undefined): Commands | null {
  if (written === undefined) {
    const element = document.getElementById("expresso-links");
    written = element === null ? [] : linkCommands(element.textContent ?? "[]");
  }
  if (number === undefined || !/^\d+$/.test(number)) {
    return null;
  }
  return written[Number(number)] ?? null;
}

// The number of the last transition with pairs, and the transition that
// gave each element its name.
let transitions = 0;
const owners = new WeakMap<Element, number>();

// Run a change of the document as a transition, or run it at once. The
// browser needs the View Transitions API, and the reader must not ask for
// reduced motion. The kind and the direction go on the `html` element, and
// the style sheet gives each kind its animation.
//
// The function `pairs` returns the pairs of the morph. `animate` calls it only
// for a transition that runs, because the pairs of two codes cost time. The
// pairs get their names: an element of the old slide that shows before the
// change, and its partner after the update when the partner shows. A change
// with a pair fades the rest of the slide, whatever its kind, because a slide
// or a zoom would move against the pairs. The names go away at the end of the
// transition.
//
// A key press during a transition starts a second transition, and the browser
// stops the first one. The second transition can name the partners of the
// first one before the end of the first one, so a transition removes only
// the names that it gave and that no later transition gave again.
export function animate(
  change: Transition | null,
  update: () => void,
  pairs: () => readonly Pair[] = () => [],
): void {
  const reduced = window.matchMedia?.(
    "(prefers-reduced-motion: reduce)",
  ).matches;
  if (
    change === null ||
    reduced === true ||
    typeof document.startViewTransition !== "function"
  ) {
    update();
    return;
  }
  const named = pairs().filter((pair) => visible(pair.from));
  document.documentElement.dataset.transition =
    named.length > 0 ? "fade" : change.kind;
  document.documentElement.dataset.direction = change.direction;
  if (named.length === 0) {
    document.startViewTransition(update);
    return;
  }
  const owner = ++transitions;
  for (const pair of named) {
    name(pair.from, pair.name, owner);
  }
  const transition = document.startViewTransition(() => {
    for (const pair of named) {
      unname(pair.from, owner);
    }
    update();
    for (const pair of named) {
      if (visible(pair.to)) {
        name(pair.to, pair.name, owner);
      }
    }
  });
  void transition.finished.finally(() => {
    for (const pair of named) {
      unname(pair.to, owner);
    }
  });
}

function name(element: Element, value: string, owner: number): void {
  (element as HTMLElement).style.viewTransitionName = value;
  owners.set(element, owner);
}

// Remove the name of an element, but only when the transition gave the name.
function unname(element: Element, owner: number): void {
  if (owners.get(element) === owner) {
    (element as HTMLElement).style.viewTransitionName = "";
    owners.delete(element);
  }
}

// Read a slide by its number. A missing slide is a defect of the renderer, so
// an error here is correct.
function slide(number: number): HTMLElement {
  const element = document.getElementById(`slide-${number}`);
  if (element === null) {
    throw new Error(`The document has no slide ${number}`);
  }
  return element;
}

// Apply a state to the document. The function applies the projections of the
// program, and `Expresso.Presenter.Projection` tells what each projection
// does. It shows the slide of the current step at that step, and it hides each
// other slide. The generated style block reads `data-step`, and
// docs/overlays.md gives the CSS contract. The slide gets `data-back` after a
// step back on it, and it loses the attribute at the next change. The slide
// gets `data-enter="back"` when it comes into view from a later slide. A deck with no slide gets the
// projections only. The list of keys shows the rows of the mode under it, and
// the speaker view writes the texts of its elements.
export function apply(state: State, deck: Deck, program: Program): void {
  project(program.project, state, deck);
  progress(current(state, deck)?.fraction ?? 0);
  menu(state.menu);
  help(state.help ? helpMode(program, state) : undefined);
  // A deck can hold no slide. The view still changes, and the function must
  // not read a slide that the document does not have.
  const entry = current(state, deck);
  const shown = entry === undefined ? undefined : slide(entry.slide);
  // A step back on the slide that shows. The style sheet reads `data-back`,
  // and a text with the effect `type` then shows at once.
  const back =
    entry !== undefined &&
    shown !== undefined &&
    shown.style.display !== "none" &&
    Number(shown.dataset.step) > entry.step;
  // The number of the slide that shows before this change, if one shows.
  let before: number | undefined;
  for (let number = 1; number <= deck.slides.length; number++) {
    const element = slide(number);
    if (element.style.display === "flex") {
      before = number;
    }
    element.style.display = "none";
  }
  if (entry === undefined || shown === undefined) {
    return;
  }
  shown.dataset.step = String(entry.step);
  shown.toggleAttribute("data-back", back);
  // A slide that comes into view from a later slide gets `data-enter="back"`.
  // The style sheet then shows the value of a stat with steps at once.
  if (before !== undefined && before > entry.slide) {
    shown.dataset.enter = "back";
  } else {
    delete shown.dataset.enter;
  }
  shown.style.display = "flex";
  if (state.view === "speaker") {
    speaker(state, deck);
  }
}

// Write each projection of the program. A mark goes on each element of its
// selector whose number agrees with the first of its values, and each other
// element of the selector loses the attribute.
function project(rules: Projections, state: State, deck: Deck): void {
  const body = document.body;
  for (const { field, name, flag } of rules.attributes) {
    const value = state[field];
    if (!flag) {
      body.setAttribute(name, String(value));
    } else if (value === true) {
      body.setAttribute(name, "true");
    } else {
      body.removeAttribute(name);
    }
  }
  const entry = current(state, deck);
  for (const { name, entry: key } of rules.properties) {
    body.style.setProperty(name, String(entry?.[key] ?? 0));
  }
  for (const { attribute, selector, key, values, scroll } of rules.marks) {
    let first: Element | null = null;
    for (const element of document.querySelectorAll(selector)) {
      const number = Number(element.getAttribute(`data-${key}`));
      // An offset of a step counts the steps of the talk, so the mark of the
      // next step skips each hidden slide.
      const found = values.find(([, field, offset]) =>
        key === "index" && offset !== 0
          ? move(deck, Number(state[field]), offset) === number
          : Number(state[field]) + offset === number,
      );
      if (found === undefined) {
        element.removeAttribute(attribute);
      } else {
        element.setAttribute(attribute, found[0]);
        first ??= element;
      }
    }
    // `nearest` scrolls only when the element is not in view, so a move of
    // the cursor inside the view does not move the list.
    if (scroll && first !== null && first.checkVisibility?.() !== false) {
      first.scrollIntoView?.({ block: "nearest" });
    }
  }
}

// The progress bar tells a screen reader the part of the deck before the
// current step, as its width shows it.
function progress(fraction: number): void {
  document
    .getElementById("progress")
    ?.setAttribute("aria-valuenow", String(Math.round(fraction * 100)));
}

// The menu is a `listbox`. The projections mark the row of the cursor with
// `data-cursor` and the row of the current step with `data-current`, and this
// function gives the same rows their ARIA state. The list takes the focus
// while the menu is open, so a screen reader reads the row of the cursor. The
// button of the menu tells a screen reader if the menu is open.
function menu(open: boolean): void {
  document
    .getElementById?.("menu-button")
    ?.setAttribute("aria-expanded", String(open));
  const list = document.querySelector?.<HTMLElement>("#menu [role=listbox]");
  if (list === null || list === undefined) {
    return;
  }
  let cursor = "";
  for (const row of list.querySelectorAll<HTMLElement>("[role=option]")) {
    const selected = row.hasAttribute("data-cursor");
    row.setAttribute("aria-selected", String(selected));
    if (selected) {
      cursor = row.id;
    }
    if (row.hasAttribute("data-current")) {
      row.setAttribute("aria-current", "step");
    } else {
      row.removeAttribute("aria-current");
    }
  }
  list.setAttribute("aria-activedescendant", cursor);
  if (open && document.activeElement !== list) {
    list.focus({ preventScroll: true });
  } else if (!open && document.activeElement === list) {
    list.blur();
  }
}

// Tell a screen reader the position after a move. A move to a different slide
// gives the label that the renderer writes on the page of the step, such as
// "Slide 3 of 12, step 1 of 2: Supervisors". A move inside a slide gives the
// step, such as "Step 2 of 2".
export function announce(
  state: State,
  deck: Deck,
  slideChanged: boolean,
): void {
  const region = document.getElementById("announce");
  const entry = current(state, deck);
  if (region === null || entry === undefined) {
    return;
  }
  if (slideChanged) {
    const page = pages().find(
      (each) => Number(each.dataset.index) === state.index,
    );
    region.textContent = page?.getAttribute("aria-label") ?? "";
    return;
  }
  const found = deck.slides[entry.slide - 1];
  const last = (found?.first_step ?? 1) + (found?.steps ?? 1) - 1;
  region.textContent =
    (found?.steps ?? 1) > 1 ? `Step ${entry.step} of ${last}` : "";
}

// Tell a screen reader the slide that the overview selects, such as
// "Slide 3 of 12: Supervisors". The renderer writes that name with no step in
// `data-overview-label` on the page of the last step of each slide, which is
// the page that the overview shows. Enter goes to step 1 of the slide, so the
// name gives no step. At the opening of the overview, the text starts with
// "Overview".
export function announceOverview(selected: number, opened: boolean): void {
  const region = document.getElementById("announce");
  if (region === null) {
    return;
  }
  const page = pages().find(
    (each) =>
      each.dataset.thumbnail !== undefined &&
      Number(each.dataset.slide) === selected,
  );
  const label = page?.dataset.overviewLabel ?? "";
  region.textContent = opened ? `Overview. ${label}` : label;
}

// The notes of the page of the current step go into the element
// `speaker-notes`, and the position goes into the element `speaker-position`.
// The renderer writes the index of each step on its page in `data-index`.
function speaker(state: State, deck: Deck): void {
  const page = pages().find(
    (each) => Number(each.dataset.index) === state.index,
  );
  notes(page?.querySelector(".notes") ?? null);
  text(
    "speaker-position",
    position(current(state, deck), state.blank, state.white),
  );
}

// Put a copy of each note of a page into the element `speaker-notes`. The
// renderer writes each note as HTML into the `aside` of the page, from the
// Markdown of the deck. A note with `data-covered` is a note of an earlier
// step, which the page shows only on paper, so the speaker view leaves it
// out. A page with no notes gives an empty element.
//
// A link of a note opens in a new window, so the speaker view, its timer
// and the times of the rehearsal stay.
function notes(aside: Element | null): void {
  const target = document.getElementById("speaker-notes");
  if (target === null) {
    return;
  }
  const copies = Array.from(aside?.children ?? [])
    .filter((note) => !note.hasAttribute("data-covered"))
    .map((note) => note.cloneNode(true) as Element);
  for (const link of copies.flatMap((copy) =>
    Array.from(copy.querySelectorAll?.("a[href]") ?? []),
  )) {
    link.setAttribute("target", "_blank");
    link.setAttribute("rel", "noopener noreferrer");
  }
  target.replaceChildren(...copies);
}

// The box of the slide in this window: the present view in the present
// view, and the page of the current step in the speaker view. Each other
// view has no such box. `laser.ts` tells how the laser pointer uses it.
//
// The zoom changes this box, because the box is the box of the element after
// its transform. A place on the slide is thus the same part of the slide with
// a zoom and with no zoom. With a zoom, this box is larger than the part of
// the slide that shows, so `main.ts` uses only the places in `shown` of
// `zoom.ts`.
export function slideBox(view: View): DOMRect | null {
  const selector = slideSelector(view);
  const element = selector === null ? null : document.querySelector(selector);
  return element?.getBoundingClientRect() ?? null;
}

// The selector of the element that holds the slide of a view, or null for a
// view with no such element.
function slideSelector(view: View): string | null {
  switch (view) {
    case "present":
      return ".screen";
    case "speaker":
      return '.handout-page[data-speaker="current"]';
    default:
      return null;
  }
}

// Tell if the target of an event is the element that holds the slide of a
// view. The transition of the zoom runs on that element.
export function isSlideBox(target: EventTarget | null, view: View): boolean {
  const selector = slideSelector(view);
  const element = target as Element | null;
  return selector !== null && element?.matches?.(selector) === true;
}

// The elements that hold the elements of a slide: the body of the slide, and
// a column of a `columns` element.
const HOLDERS = ".slide-main, .column";

// The box of the content of the element of the slide under the target of a
// click, or null when the target is in no element. The element is the nearest
// parent of the target that a holder holds, so a click on a word of a code
// element gives the code element. A spacer has no content, so it gives no
// box.
//
// An element such as a code element or a text box takes the full width of
// the slide, and its content can be much smaller. The zoom is for the
// content, so the box is the box of the text, the pictures and the tables
// that show.
export function elementBox(target: Element | null): Box | null {
  for (let node = target; node; node = node.parentElement) {
    if (node.parentElement?.matches(HOLDERS) === true) {
      return node.matches(".spacer") ? null : contentBox(node);
    }
  }
  return null;
}

// The elements that give their own box: a picture, and a table, whose lines
// and cells are a part of its content. The script does not look at the
// content of such an element.
const WHOLE = "img, svg, video, canvas, iframe, math, table";

// The box that holds the text, the pictures and the tables of an element, or
// the box of the element when it has none.
function contentBox(element: Element): Box {
  const boxes: DOMRect[] = [];
  collect(element, boxes);
  const marks = boxes.filter((box) => box.width > 0 && box.height > 0);
  if (marks.length === 0) {
    return element.getBoundingClientRect();
  }
  const left = Math.min(...marks.map((box) => box.left));
  const top = Math.min(...marks.map((box) => box.top));
  return {
    left,
    top,
    width: Math.max(...marks.map((box) => box.right)) - left,
    height: Math.max(...marks.map((box) => box.bottom)) - top,
  };
}

// The elements that only a screen reader reads. The style sheet cuts each one
// to 1 px, and `shows` does not see the cut.
const READER_ONLY =
  ".stat-text, .tree-list, .graph-list, .chart-table, .table-caption-hidden, .slide-hidden-heading";

// Add the boxes of the content of a node to a list: the lines of a text,
// and the box of each picture and of each table. A text or a picture that
// does not show, such as an element of a later step or a text for a screen
// reader, gives no box.
function collect(node: Node, boxes: DOMRect[]): void {
  if (node.nodeType === TEXT) {
    const parent = node.parentElement;
    if (node.textContent?.trim() && parent !== null && shows(parent)) {
      const range = document.createRange();
      range.selectNodeContents(node);
      boxes.push(...Array.from(range.getClientRects()));
    }
  } else if (node.nodeType === ELEMENT) {
    const element = node as Element;
    if (element.matches(READER_ONLY)) {
      return;
    }
    if (!element.matches(WHOLE)) {
      element.childNodes.forEach((child) => collect(child, boxes));
    } else if (shows(element)) {
      boxes.push(element.getBoundingClientRect());
    }
  }
}

// The values of `nodeType` for an element and for a text.
const ELEMENT = 1;
const TEXT = 3;

// Tell if an element shows: it has a box, and no rule hides it or makes it
// fully transparent. A browser without `checkVisibility` shows each element.
function shows(element: Element): boolean {
  return (
    element.checkVisibility?.({
      checkOpacity: true,
      checkVisibilityCSS: true,
    }) ?? true
  );
}

// Write the zoom of the slide for the style sheet, or remove it with null.
// The `html` element gets `data-zoomed`, and the custom properties
// `--zoom-scale`, `--zoom-x` and `--zoom-y`. The style sheet makes the
// transform of the slide from them. The properties stay after the zoom, so
// the transition to the full slide starts from the last transform.
// `zoom.ts` gives the rules.
export function showZoom(zoom: Scale | null): void {
  const root = document.documentElement;
  if (zoom === null) {
    root.removeAttribute("data-zoomed");
    return;
  }
  root.style.setProperty("--zoom-scale", rounded(zoom.scale));
  root.style.setProperty("--zoom-x", rounded(zoom.x));
  root.style.setProperty("--zoom-y", rounded(zoom.y));
  root.setAttribute("data-zoomed", "");
}

// A number with no more than four digits after the point, as text.
function rounded(value: number): string {
  return String(Math.round(value * 10000) / 10000);
}

// Put the dot of the laser pointer at a point of the window, in pixels, or
// hide it with null. The renderer writes the element `laser`, and the style
// sheet shows it only with `data-shown` and while the pointer is on.
export function laser(point: { left: number; top: number } | null): void {
  const dot = document.getElementById("laser");
  if (dot === null) {
    return;
  }
  if (point === null) {
    dot.removeAttribute("data-shown");
    return;
  }
  dot.style.left = `${point.left}px`;
  dot.style.top = `${point.top}px`;
  dot.setAttribute("data-shown", "");
}

// The size of the present window, or null before its first message. The
// speaker view lays out its pages at this size.
let mirrored: Readonly<{ width: number; height: number }> | null = null;

// Lay out the pages of the speaker view at the size of the present window,
// and scale each page to its place. A null size gives the own layout back.
// The function returns true when the layout changed.
export function mirror(
  size: Readonly<{ width: number; height: number }> | null,
): boolean {
  const root = document.documentElement;
  const same =
    mirrored?.width === size?.width && mirrored?.height === size?.height;
  mirrored = size;
  if (size === null) {
    delete root.dataset.mirrored;
    for (const name of [
      "--mirror-width",
      "--mirror-height",
      "--mirror-zoom-current",
      "--mirror-zoom-next",
    ]) {
      root.style.removeProperty(name);
    }
    return !same;
  }
  const fit = (part: number): number =>
    Math.min(
      (part * window.innerWidth) / size.width,
      (part * window.innerHeight) / size.height,
    );
  root.style.setProperty("--mirror-width", `${size.width}px`);
  root.style.setProperty("--mirror-height", `${size.height}px`);
  root.style.setProperty("--mirror-zoom-current", String(fit(0.6)));
  root.style.setProperty("--mirror-zoom-next", String(fit(0.37)));
  root.dataset.mirrored = `${size.width}x${size.height}`;
  return !same;
}

// The width of the slide in CSS pixels before the scale: the width of the
// present window, or the own width.
function slideWidth(): number {
  return mirrored?.width ?? window.innerWidth;
}

// Write the lines of the drawing of the current slide into the element
// `drawing`, and put that element on the box of the slide. The element is an
// SVG whose box goes from 0 to 1 in each direction, as the points of a line
// do. `--draw-scale` is the size of the slide in this window as a part of
// the window, so a line in the speaker view is as thin as its slide is
// small. `drawing.ts` tells how the presenter draws a line.
//
// A path takes the namespace of the element `drawing`, which the parser of
// the browser made as SVG. The script then holds no address of that
// namespace, and the document names no address of a network.
export function showDrawing(lines: readonly Line[], view: View): void {
  const layer = document.getElementById("drawing");
  if (layer === null) {
    return;
  }
  const box = slideBox(view);
  if (box !== null) {
    layer.style.left = `${box.left}px`;
    layer.style.top = `${box.top}px`;
    layer.style.width = `${box.width}px`;
    layer.style.height = `${box.height}px`;
    layer.style.setProperty(
      "--draw-scale",
      String(slideWidth() > 0 ? box.width / slideWidth() : 1),
    );
  }
  layer.replaceChildren(
    ...lines.map((line) => {
      const path = document.createElementNS(layer.namespaceURI, "path");
      path.setAttribute("d", linePath(line));
      path.setAttribute("class", `drawing-${line.tool}`);
      return path;
    }),
  );
}

// Open the list of keys at the section of a mode, or close it with no mode.
// The renderer writes the `dialog` element `help` with a `details` element for
// each mode, and each one has the name of its mode in `data-mode`.
// `showModal` makes the slide inert and moves the focus to the search field.
// The list opens with an empty search and with only the section of the mode
// open. `main.ts` writes the state again when the browser closes the dialog,
// such as at `Escape`.
function help(name: string | undefined): void {
  const dialog = document.getElementById("help") as HTMLDialogElement | null;
  if (dialog === null || dialog.showModal === undefined) {
    return;
  }
  if (name === undefined) {
    if (dialog.open) {
      dialog.close();
    }
    return;
  }
  if (dialog.open) {
    return;
  }
  search(dialog, "");
  for (const section of dialog.querySelectorAll<HTMLDetailsElement>(
    "details[data-mode]",
  )) {
    const current = section.dataset.mode === name;
    section.open = current;
    section.toggleAttribute("data-current", current);
  }
  dialog.showModal();
}

// True while the dialog `times` is open, or for an event on the dialog. The
// browser closes the dialog before a click on its backdrop, and the target of
// that click is the dialog.
export function onTimes(event: { target: unknown }): boolean {
  const dialog = document.getElementById("times") as HTMLDialogElement | null;
  const target = event.target as Element | null | undefined;
  return dialog?.open === true || target?.closest?.("#times") != null;
}

// Open the dialog `times` with a row for each slide and the lines of the
// `advance` option, or close an open dialog. The renderer writes the dialog
// with an empty table. The browser closes the dialog at `Escape`.
// `rehearse.ts` gives the rows and the lines.
export function showTimes(
  table: readonly Row[],
  summary: string,
  lines: string,
): void {
  const dialog = document.getElementById("times") as HTMLDialogElement | null;
  const body = document.getElementById("times-rows");
  if (dialog === null || body === null || dialog.showModal === undefined) {
    return;
  }
  if (dialog.open) {
    dialog.close();
    return;
  }
  text("times-total", summary);
  text("times-code", lines);
  body.replaceChildren(
    ...table.map((row) => {
      const cells = [
        row.number === null ? `${label(row)}, hidden` : label(row),
        String(row.steps.length),
        row.time > 0 ? clock(row.time) : "No time",
      ];
      const line = document.createElement("tr");
      line.replaceChildren(
        ...cells.map((value, index) => {
          const cell = document.createElement(index === 0 ? "th" : "td");
          if (index === 0) {
            cell.setAttribute("scope", "row");
          }
          cell.textContent = value;
          return cell;
        }),
      );
      return line;
    }),
  );
  dialog.showModal();
}

// Tell if a video or a sound of a slide of the present view plays now. A
// medium with the `loop` option does not end, so it does not count. The
// clock of the steps does not end a step while this function is true, so a
// clip plays to its end. `advance.ts` gives the rules of the clock. A medium
// starts when the browser read the whole document, so each medium counts
// before then. Without this rule, a step whose time ended during a reload
// ended before its clip started.
export function mediaPlays(slide: number): boolean {
  const media = document
    .getElementById(`slide-${slide}`)
    ?.querySelectorAll?.("video, audio");
  const loading = document.readyState === "loading";
  return Array.from(media ?? []).some((each) => {
    const medium = each as HTMLMediaElement;
    return !medium.loop && (loading || (!medium.paused && !medium.ended));
  });
}

// Write the time left of the step into the element `speaker-advance`. The
// text is empty for a step that waits for a key, and the element then does
// not show. `advance.ts` gives the text.
export function stepLeft(text: string): void {
  const element = document.getElementById("speaker-advance");
  if (element !== null && element.textContent !== text) {
    element.textContent = text;
  }
}

// Write the time left and the pace into the element `speaker-left`. The style
// sheet gives the pace its color. A talk with no length gets no text, and the
// style sheet then hides the element.
export function timeLeft(value: string, current: Pace | null): void {
  const element = document.getElementById("speaker-left");
  if (element === null) {
    return;
  }
  element.textContent = value;
  if (current === null) {
    delete element.dataset.pace;
  } else {
    element.dataset.pace = current;
  }
}

// The variant that the key `t` chose for this document, or null for the
// variant of the screen. `scheme.ts` gives the rules.
export function scheme(): Scheme {
  return fromAddress(document.documentElement.dataset.scheme ?? null);
}

// Show a variant of the theme, or the variant of the screen for null. A
// document with one variant has no `data-variants`, and it keeps its theme.
export function showScheme(value: Scheme): void {
  const root = document.documentElement;
  if (!root.hasAttribute("data-variants")) {
    return;
  }
  if (value === null) {
    delete root.dataset.scheme;
  } else {
    root.dataset.scheme = value;
  }
}

// Write a text into an element of the speaker view. The text is not HTML.
export function text(id: string, value: string): void {
  const element = document.getElementById(id);
  if (element !== null) {
    element.textContent = value;
  }
}

// The pages of the handout view. The renderer gives each page the class
// `handout-page` and the attributes `data-slide` and `data-step`.
function pages(): HTMLElement[] {
  return Array.from(document.querySelectorAll<HTMLElement>(".handout-page"));
}
