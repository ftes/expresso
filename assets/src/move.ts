// The moves of the parts of a formula. An `on` entity of a part of a math
// element can take `move_to`, the name of a different part of the same
// formula. The place of a part comes from the fonts of the browser, so
// `Expresso.Element.Math.place/1` cannot measure it. That function writes the
// move as `--x: var(--to-x-name)` and `--y: var(--to-y-name)`, and it gives the
// part the attribute `data-move-to` with the name of each part that it moves
// to. This module measures each distance and sets the two custom properties on
// each element of the part.
//
// The module measures a copy of the formula with the class `math-measure`. The
// style sheet hides the copy and stops each transform and each transition in
// it, so the copy shows each part at its place, and a move that plays does not
// change the result. The copy goes after the formula, so it has the same font
// and the same width, and the module removes it at once.
//
// A distance is in the coordinates of the formula: the module divides the
// distance on the screen by the scale of the slide. It then writes the
// distance in `rem`, so a different root font size, such as the size of paper,
// scales the distance with the formula. A formula that does not show has no
// size, so the module measures it when it shows. The handout of the print
// does not show on a screen, so the module shows it for a moment, with no
// visible change, to measure its formulas. A change of the size of the
// window, or a font that loads, measures each formula again.
//
// The module measures all formulas in phases, so the browser makes a fixed
// number of layouts, not one for each formula. The phases are: put the copies
// in, read the boxes, write the places of the copies, read the boxes again,
// and write the custom properties.
//
// A copy of a part is its own `math` element with the class `math-copy`, after
// the formula, out of the flow. Before the measure, the module puts each copy
// on its source and gives it `data-placed`, so the copy moves from there. A
// source in a script, such as an exponent, is smaller than the copy, so the
// module gives the copy the width of its source with its font size. An element
// inside a copy repeats its source, so it gives no name of a part.

import { union } from "./layout.ts";
import type { Box } from "./layout.ts";

// The distance from the center of one part to the center of a different part.
export type Move = Readonly<{ x: number; y: number }>;

// The distance from the center of `from` to the center of `to`, divided by
// `scale`, with two decimals.
export function distance(from: Box, to: Box, scale: number): Move {
  const round = (value: number): number => Math.round(value * 100) / 100 || 0;
  return {
    x: round((to.left + to.right - from.left - from.right) / 2 / scale),
    y: round((to.top + to.bottom - from.top - from.bottom) / 2 / scale),
  };
}

// The names that an element of a formula has: its attribute `data-part`, from
// `\part` or `\id`, its attribute `data-line`, from a line of a derivation,
// and each of its classes, from `\class`.
export function names(element: {
  getAttribute(name: string): string | null;
}): string[] {
  const part = element.getAttribute("data-part");
  const line = element.getAttribute("data-line");
  const classes = (element.getAttribute("class") ?? "").split(/\s+/);
  return [part, line, ...classes].filter(
    (name): name is string => name !== null && name !== "",
  );
}

// The size of the window and the number of loaded fonts at each measure of a
// formula. A formula with the current key needs no new measure.
const measured = new WeakMap<Element, string>();
let fonts = 0;

// Measure the moves of each formula that shows and that has a part with
// `move_to`. The function works in phases, so the browser makes a small
// number of layouts for all formulas together. A phase only reads, or only
// writes, for all formulas.
export function place(): void {
  const key = `${window.innerWidth}x${window.innerHeight}:${fonts}`;
  const formulas = new Set<HTMLElement>();
  for (const part of document.querySelectorAll("[data-move-to]")) {
    const math = part.closest<HTMLElement>(".math");
    if (math !== null && !math.classList.contains("math-measure")) {
      formulas.add(math);
    }
  }
  const todo = [...formulas].filter((math) => measured.get(math) !== key);
  const shows = (math: HTMLElement): boolean =>
    math.getClientRects().length > 0;
  const hidden = todo.filter((math) => !shows(math) && inHandout(math));
  if (hidden.length === 0) {
    measure(todo.filter(shows), key);
    return;
  }
  // The style sheet lays out the handout with no visible change.
  const root = document.documentElement;
  root.setAttribute("data-measure", "handout");
  try {
    measure(todo.filter(shows), key);
  } finally {
    root.removeAttribute("data-measure");
  }
}

// A formula on a page of the handout, which a screen does not show.
function inHandout(math: HTMLElement): boolean {
  return math.closest(".handout") !== null;
}

// Measure the formulas that show, in phases.
function measure(pending: readonly HTMLElement[], key: string): void {
  if (pending.length === 0) {
    return;
  }
  const unit =
    Number.parseFloat(getComputedStyle(document.documentElement).fontSize) ||
    16;
  const widths = pending.map((math) => math.offsetWidth);
  const copies = pending.map((math, index) => {
    const copy = math.cloneNode(true) as HTMLElement;
    copy.classList.add("math-measure");
    copy.setAttribute("aria-hidden", "true");
    copy.style.width = `${widths[index]}px`;
    math.after(copy);
    return copy;
  });
  try {
    const scales = copies.map(
      (copy) => copy.getBoundingClientRect().width / copy.offsetWidth,
    );
    const measures = pending.flatMap((math, index) => {
      const scale = scales[index] ?? 0;
      return scale > 0 ? [{ math, copy: copies[index], scale }] : [];
    });
    const plans = measures.flatMap(({ math, copy, scale }) =>
      plan(math, copy as HTMLElement, scale, unit),
    );
    adjust(plans);
    const moves = measures.flatMap(({ math, copy, scale }) =>
      read(math, copy as HTMLElement, scale),
    );
    for (const { original, target, x, y } of moves) {
      original.style.setProperty(`--to-x-${target}`, rem(x, unit));
      original.style.setProperty(`--to-y-${target}`, rem(y, unit));
    }
    for (const math of pending) {
      measured.set(math, key);
    }
  } finally {
    for (const copy of copies) {
      copy.remove();
    }
  }
}

// A length in pixels as a length in `rem`, with three decimals.
function rem(pixels: number, unit: number): string {
  return `${Math.round((pixels / unit) * 1000) / 1000}rem`;
}

// Measure each formula again at the next `place`, because a font loaded.
export function forget(): void {
  fonts += 1;
}

// An element inside a copy of a part, but not the copy itself.
function inCopy(element: Element): boolean {
  const copy = element.closest("math.math-copy");
  return copy !== null && copy !== element;
}

// The elements of a formula with a name, without the elements inside a copy.
function named(elements: readonly Element[], name: string): Element[] {
  return elements.filter(
    (element) => !inCopy(element) && names(element).includes(name),
  );
}

const box = (selected: readonly Element[]): Box | null =>
  union(selected.map((element) => element.getBoundingClientRect()));

// The copy of a part that needs a place: the copy in the copy of the
// formula, its twin in the formula, and the measures of the source.
type Plan = {
  math: HTMLElement;
  part: HTMLElement;
  original: HTMLElement;
  from: Box;
  holder: DOMRect;
  size: DOMRect;
  ratio: number;
  scale: number;
  unit: number;
};

// Read the data to put each copy of a part on the center of its source. The
// function writes nothing.
function plan(
  math: HTMLElement,
  copy: HTMLElement,
  scale: number,
  unit: number,
): Plan[] {
  const elements = Array.from(copy.querySelectorAll("*"));
  const plans: Plan[] = [];
  for (const part of copy.querySelectorAll<HTMLElement>("math.math-copy")) {
    const from = box(named(elements, part.getAttribute("data-copy-of") ?? ""));
    const holder = part.parentElement?.getBoundingClientRect();
    const original = math.querySelector<HTMLElement>(
      `math.math-copy[data-part="${CSS.escape(part.getAttribute("data-part") ?? "")}"]`,
    );
    if (from === null || holder === undefined || original === null) {
      continue;
    }
    const size = part.getBoundingClientRect();
    const ratio = size.width > 0 ? (from.right - from.left) / size.width : 1;
    plans.push({
      math,
      part,
      original,
      from,
      holder,
      size,
      ratio,
      scale,
      unit,
    });
  }
  return plans;
}

// Put each copy of a part on the center of its source, with the width of
// its source, in the copy of the formula and in the formula. The function
// writes the font sizes of all plans, reads the sizes again in one layout,
// and then writes the places.
function adjust(plans: readonly Plan[]): void {
  const scaled = plans.filter(({ ratio }) => Math.abs(ratio - 1) > 0.01);
  for (const { part, original, ratio } of scaled) {
    // The clone keeps the font size of the last measure.
    const em = (Number.parseFloat(part.style.fontSize) || 1) * ratio;
    for (const each of [part, original]) {
      each.style.fontSize = `${Math.round(em * 1000) / 1000}em`;
    }
  }
  for (const each of scaled) {
    each.size = each.part.getBoundingClientRect();
  }
  for (const item of plans) {
    const { math, part, original, from, holder, size, scale, unit } = item;
    const center = (low: number, high: number): number => (low + high) / 2;
    const left =
      (center(from.left, from.right) - holder.left - size.width / 2) / scale;
    const top =
      (center(from.top, from.bottom) - holder.top - size.height / 2) / scale;
    for (const each of [part, original]) {
      each.style.left = rem(left, unit);
      each.style.top = rem(top, unit);
    }
    original.setAttribute("data-placed", "");
    cover(math, original);
  }
}

// The copy of a link between the lines of a derivation stays on the linked
// sub-term, so the sub-term under it does not show. A browser with no script
// shows the sub-term.
function cover(math: HTMLElement, copy: HTMLElement): void {
  const covers = copy.getAttribute("data-covers");
  if (covers === null) {
    return;
  }
  for (const element of named(Array.from(math.querySelectorAll("*")), covers)) {
    element.setAttribute("data-covered", "");
  }
}

// A custom property of a part with `move_to`.
type Property = {
  original: HTMLElement | SVGElement;
  target: string;
  x: number;
  y: number;
};

// Read the custom properties of each part with `move_to`. The elements of
// one part have the same `data-el`, so the part moves as one: from the
// center of the box of all its elements to the center of the box of all the
// elements of the other part. The function writes nothing.
function read(math: HTMLElement, copy: HTMLElement, scale: number): Property[] {
  const elements = Array.from(copy.querySelectorAll("*"));
  const parts = new Map<string, Element[]>();
  for (const element of copy.querySelectorAll("[data-move-to]")) {
    const el = element.getAttribute("data-el") ?? "";
    parts.set(el, [...(parts.get(el) ?? []), element]);
  }
  const moves: Property[] = [];
  for (const [el, part] of parts) {
    const from = box(part);
    const targets = (part[0]?.getAttribute("data-move-to") ?? "").split(" ");
    const originals = Array.from(
      math.querySelectorAll<HTMLElement | SVGElement>(
        `[data-el="${CSS.escape(el)}"]`,
      ),
    );
    for (const target of targets.filter((name) => name !== "")) {
      const to = box(named(elements, target));
      if (from === null || to === null) {
        continue;
      }
      const { x, y } = distance(from, to, scale);
      for (const original of originals) {
        moves.push({ original, target, x, y });
      }
    }
  }
  return moves;
}
