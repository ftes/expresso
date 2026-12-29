// The accessibility check of `?check=a11y`, and the result of each check for
// `mix expresso --check`.
//
// `Expresso.Check` puts axe-core into a copy of the document, and a headless
// browser opens the copy with `?check` or `?check=a11y`. The layout check of
// `layout.ts` runs first. With `?check=a11y`, axe-core then reads the document
// at each step of each slide and in each view. The page writes the result of
// the two checks as JSON into an element `check-result`, and the browser
// writes the document to its standard output.

import { HELP, RULE } from "./background.ts";
import type { Measured } from "./background.ts";
import { owner } from "./layout.ts";

// A violation of a rule of axe-core. `where` names the step or the view,
// `rule` is the id of the rule, `help` is its short description, and
// `elements` names each element that fails. The name of an element of a
// slide is its kind and the start of its text, such as
// `the text area “Grey on grey”`, as the layout check gives it. Another
// element keeps the CSS selector of axe-core.
export type Finding = Readonly<{
  where: string;
  rule: string;
  help: string;
  elements: readonly string[];
}>;

// An element that fails a rule. `slide` is the number of the slide of an
// element of a slide. It is null for a different element, such as an entry of
// the menu, or the name of the deck in the title bar.
export type Failed = Readonly<{ name: string; slide: number | null }>;

// A finding before `first` removes the elements that an earlier one has.
export type Found = Omit<Finding, "elements"> &
  Readonly<{ elements: readonly Failed[] }>;

// The part of the API of axe-core that the check uses.
export type Axe = Readonly<{
  run(
    context: Document | Element,
    options: object,
  ): Promise<{
    violations: readonly {
      id: string;
      help: string;
      nodes: readonly { target: readonly unknown[] }[];
    }[];
  }>;
}>;

// The result for the command: the size of the window, a sentence for each
// problem of the layout, and each violation of axe-core. `accessibility` is
// null when the page did not run axe-core. `error` is the text of an error
// that stopped the check.
export type Result = Readonly<{
  width: number;
  height: number;
  layout: readonly string[];
  accessibility: readonly Finding[] | null;
  error?: string;
}>;

// The axe-core of the page, or undefined for a page without it.
export function engine(): Axe | undefined {
  const value = (window as { axe?: Axe }).axe;
  return typeof value?.run === "function" ? value : undefined;
}

// Only the violations: the other kinds of result take time and the check
// does not read them.
const OPTIONS = { resultTypes: ["violations"] };

// Keep each rule on each element one time, at the first step or view that
// has it. Two findings have the same element when its name and its slide are
// the same. A dimmed line that fails at each step of its slide then gives one
// finding, and the same text on two slides gives two. The menu, the overview
// and the handout view hold a copy of each slide, and a copy has the name and
// the slide of its element, so a view gives only the elements that no step
// gave. A finding holds each name one time, also for two slides, because the
// name does not tell the slide. A finding with no element left goes.
export function first(found: readonly Found[]): Finding[] {
  const seen = new Set<string>();
  const kept: Finding[] = [];
  for (const finding of found) {
    const names = new Set<string>();
    for (const { name, slide } of finding.elements) {
      const key = `${finding.rule} ${slide} ${name}`;
      if (!seen.has(key)) {
        seen.add(key);
        names.add(name);
      }
    }
    if (names.size > 0) {
      kept.push({ ...finding, elements: [...names] });
    }
  }
  return kept;
}

// The name and the slide of the element that a selector of axe-core finds, or
// the selector for an element outside each element of a slide. The `section`
// of a slide in the present view has its number in the id. A page of the
// handout view, which the overview also shows, and a copy in the menu have it
// in `data-slide`.
export function describe(selector: string): Failed {
  let element: Element | null = null;
  try {
    element = document.querySelector(selector);
  } catch {
    // A selector into a frame is not a selector of the document.
  }
  const name = element === null ? null : owner(element);
  if (element === null || name === null) {
    return { name: selector, slide: null };
  }
  const section = element.closest<HTMLElement>(
    ".screen > section, .handout-page, .menu-thumb",
  );
  return {
    name: `the ${name}`,
    slide:
      section === null
        ? null
        : Number(section.dataset.slide ?? section.id.replace("slide-", "")),
  };
}

// The parts of the document outside the slides: the menu, the list of keys,
// and the copies of the slides for the overview and the handout view. A run
// of axe-core reads the whole document, so these parts make each run slow.
const ASIDE = "#menu, #help, .handout";

// Take each part of `ASIDE` out of the document, and return the function
// that puts them back in their places. The presenter does not need them to
// show a step.
export function detach(): () => void {
  const parts = Array.from(document.querySelectorAll(ASIDE)).map(
    (element) => [element, element.parentNode, element.nextSibling] as const,
  );
  for (const [element] of parts) {
    element.remove();
  }
  return (): void => {
    for (const [element, parent, next] of parts.reverse()) {
      parent?.insertBefore(element, next);
    }
  };
}

// Show each step with `show`, and run axe-core on its slide. Then show each
// view, and run axe-core on the document. `views` gives the name of each view
// and the function that shows it. The first view is the present view, so the
// rules of the whole document run one time for it. `name` names the element
// of a selector. The animations take no
// time during the check, because a color in the middle of a transition can
// fail a rule of contrast.
//
// During the steps, the parts of `ASIDE` are out of the document. A step
// shows only its slide, so the parts change nothing for its run.
//
// axe-core gives no contrast for a text on an image or on a gradient. Thus
// `background` measures each text of a slide on the background of the slide,
// at each step, and it returns the name of each text that fails, and if the
// text is in an element of the slide. `background.ts` has the function for the
// browser.
export async function accessibility(
  steps: readonly { slide: number; step: number }[],
  show: (index: number) => void,
  views: readonly (readonly [string, () => void])[],
  axe: Axe,
  name: (selector: string) => Failed = describe,
  background: (slide: Element) => readonly Measured[] = () => [],
): Promise<Finding[]> {
  const root = document.documentElement.style;
  root.setProperty("--dur", "0s");
  root.setProperty("--motion", "0");
  const findings: Found[] = [];
  const read = async (
    where: string,
    context: Document | Element,
  ): Promise<void> => {
    const result = await axe.run(context, OPTIONS);
    for (const violation of result.violations) {
      findings.push({
        where,
        rule: violation.id,
        help: violation.help,
        elements: violation.nodes.map((node) => name(node.target.join(" "))),
      });
    }
  };
  try {
    const restore = detach();
    try {
      for (const [index, { slide, step }] of steps.entries()) {
        show(index);
        const element = document.getElementById(`slide-${slide}`);
        if (element !== null) {
          await read(`Slide ${slide}, step ${step}`, element);
          findings.push({
            where: `Slide ${slide}, step ${step}`,
            rule: RULE,
            help: HELP,
            elements: background(element).map(({ name, owned }) => ({
              name,
              slide: owned ? slide : null,
            })),
          });
        }
      }
    } finally {
      restore();
    }
    for (const [name, open] of views) {
      open();
      await read(name, document);
    }
  } finally {
    root.removeProperty("--dur");
    root.removeProperty("--motion");
  }
  return first(findings);
}

// Write the result into an element `check-result`, and set `data-check` on
// the `body` to `done`. The JSON escapes each `<`, so a text of the deck
// cannot close the element.
export function write(result: Result): void {
  const element = document.createElement("script");
  element.type = "application/json";
  element.id = "check-result";
  element.textContent = JSON.stringify(result).replace(/</g, "\\u003c");
  document.body.append(element);
  document.body.dataset.check = "done";
}
