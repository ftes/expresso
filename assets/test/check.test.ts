import { test } from "node:test";
import assert from "node:assert/strict";
import {
  accessibility,
  describe,
  detach,
  engine,
  first,
  write,
} from "../src/check.ts";
import type { Axe, Failed, Found } from "../src/check.ts";
import { HELP } from "../src/background.ts";

// A stub of the parts of the document that the check reads: the style of the
// root, the slides by id, and the `body` for the result.
function stubDocument(): {
  properties: Map<string, string>;
  appended: { type: string; id: string; textContent: string }[];
  body: { dataset: Record<string, string> };
} {
  const properties = new Map<string, string>();
  const appended: { type: string; id: string; textContent: string }[] = [];
  const body = {
    dataset: {} as Record<string, string>,
    append: (element: { type: string; id: string; textContent: string }) =>
      appended.push(element),
  };
  (globalThis as { document?: unknown }).document = {
    documentElement: {
      style: {
        setProperty: (name: string, value: string) =>
          properties.set(name, value),
        removeProperty: (name: string) => properties.delete(name),
      },
    },
    getElementById: (id: string) => ({ id }),
    querySelectorAll: () => [],
    createElement: () => ({ type: "", id: "", textContent: "" }),
    body,
  };
  return { properties, appended, body };
}

const found = (where: string, rule: string, ...elements: Failed[]): Found => ({
  where,
  rule,
  help: "Help",
  elements,
});

// An element of the slide with the number, or an element outside each element
// of a slide for null.
const on = (slide: number | null, name: string): Failed => ({ name, slide });

// The place and the names of each finding that `first` keeps.
const kept = (findings: readonly Found[]): [string, ...string[]][] =>
  first(findings).map(({ where, elements }) => [where, ...elements]);

test("first keeps the first finding of each rule on each element of a slide", () => {
  const area = on(1, "the text area “a”");
  assert.deepEqual(
    first([
      found("Slide 1, step 1", "color-contrast", area),
      found("Slide 1, step 2", "color-contrast", area),
      found("Slide 1, step 2", "color-contrast", on(1, "the list “b”")),
      found("The menu", "region", area),
    ]),
    [
      ["Slide 1, step 1", "color-contrast", "the text area “a”"],
      ["Slide 1, step 2", "color-contrast", "the list “b”"],
      ["The menu", "region", "the text area “a”"],
    ].map(([where, rule, name]) => ({
      where,
      rule,
      help: "Help",
      elements: [name],
    })),
  );
});

test("first keeps the elements with the same name on two slides", () => {
  assert.deepEqual(
    kept([
      found("Slide 1, step 1", "color-contrast", on(1, "the list “a”")),
      found("Slide 1, step 2", "color-contrast", on(1, "the list “a”")),
      found("Slide 2, step 1", "color-contrast", on(2, "the list “a”")),
      found("Slide 2, step 2", "color-contrast", on(2, "the list “a”")),
    ]),
    [
      ["Slide 1, step 1", "the list “a”"],
      ["Slide 2, step 1", "the list “a”"],
    ],
  );
});

test("first keeps an element outside each element of a slide one time for the deck", () => {
  assert.deepEqual(
    kept([
      found("Slide 1, step 1", "background-contrast", on(null, "the text “d”")),
      found("Slide 2, step 1", "background-contrast", on(null, "the text “d”")),
      found("The menu", "region", on(null, "#menu > li")),
      found("The overview", "region", on(null, "#menu > li")),
    ]),
    [
      ["Slide 1, step 1", "the text “d”"],
      ["The menu", "#menu > li"],
    ],
  );
});

test("first keeps only the elements of a view that no step gave", () => {
  assert.deepEqual(
    kept([
      found("Slide 1, step 1", "color-contrast", on(1, "the list “a”")),
      found("Slide 2, step 1", "color-contrast", on(2, "the list “b”")),
      found(
        "The overview",
        "color-contrast",
        on(1, "the list “a”"),
        on(2, "the list “b”"),
        on(3, "the list “a”"),
        on(null, "#menu > li"),
      ),
      found("The handout view", "color-contrast", on(3, "the list “a”")),
    ]),
    [
      ["Slide 1, step 1", "the list “a”"],
      ["Slide 2, step 1", "the list “b”"],
      ["The overview", "the list “a”", "#menu > li"],
    ],
  );
});

test("first gives one name for the copies of two slides in a view", () => {
  assert.deepEqual(
    kept([
      found(
        "The overview",
        "color-contrast",
        on(1, "the list “a”"),
        on(2, "the list “a”"),
      ),
      found(
        "The handout view",
        "color-contrast",
        on(1, "the list “a”"),
        on(2, "the list “a”"),
      ),
    ]),
    [["The overview", "the list “a”"]],
  );
});

test("describe names the element of a slide and its slide, and keeps another selector", () => {
  // A text area in a section, or in no section for null.
  const area = (section: { id: string; dataset: object } | null) => {
    const element = {
      classList: {
        contains: (name: string) => name === "text-area",
        0: "text-area",
      },
      tagName: "DIV",
      textContent: "  Grey   on grey  ",
      querySelector: () => null,
      // The text area is not in a `style` or in a similar element, so its text
      // counts for the name.
      closest: (selector: string): unknown => {
        if (selector.includes("style")) return null;
        return selector.includes(".handout-page") ? section : element;
      },
      parentElement: null,
    };
    return element;
  };
  const elements: Record<string, unknown> = {
    "#slide-12 > .text-area": area({ id: "slide-12", dataset: {} }),
    ".handout-page > .text-area": area({ id: "", dataset: { slide: "7" } }),
    ".sources > .text-area": area(null),
    li: { closest: () => null },
  };
  Object.assign(globalThis, {
    document: {
      querySelector: (selector: string) => {
        if (selector === "[") throw new Error("bad selector");
        return elements[selector] ?? null;
      },
      createTreeWalker: (element: { textContent: string }) => {
        const nodes = [
          { textContent: element.textContent, parentElement: element },
        ];
        return { nextNode: () => nodes.shift() ?? null };
      },
    },
    NodeFilter: { SHOW_TEXT: 4 },
    getComputedStyle: () => ({ clipPath: "none", overflowX: "visible" }),
  });
  const name = "the text area “Grey on grey”";
  assert.deepEqual(describe("#slide-12 > .text-area"), { name, slide: 12 });
  assert.deepEqual(describe(".handout-page > .text-area"), { name, slide: 7 });
  assert.deepEqual(describe(".sources > .text-area"), { name, slide: null });
  for (const selector of ["li", ".none", "["]) {
    assert.deepEqual(describe(selector), { name: selector, slide: null });
  }
});

test("detach takes the parts outside the slides out, and puts them back in their places", () => {
  const children: string[] = ["slides", "menu", "help", "handout", "script"];
  const part = (name: string) => ({
    name,
    parentNode: {
      insertBefore: (
        element: { name: string },
        next: { name: string } | null,
      ) => {
        const at =
          next === null ? children.length : children.indexOf(next.name);
        children.splice(at, 0, element.name);
      },
    },
    get nextSibling() {
      const next = children[children.indexOf(name) + 1];
      return next === undefined ? null : { name: next };
    },
    remove: () => children.splice(children.indexOf(name), 1),
  });
  let selector = "";
  (globalThis as { document?: unknown }).document = {
    querySelectorAll: (given: string) => {
      selector = given;
      return ["menu", "help", "handout"].map(part);
    },
  };

  const restore = detach();
  assert.equal(selector, "#menu, #help, .handout");
  assert.deepEqual(children, ["slides", "script"]);
  restore();
  assert.deepEqual(children, ["slides", "menu", "help", "handout", "script"]);
});

test("engine returns undefined for a page without axe-core", () => {
  (globalThis as { window?: unknown }).window = {};
  assert.equal(engine(), undefined);
  const axe = { run: () => Promise.resolve({ violations: [] }) };
  (globalThis as { window?: unknown }).window = { axe };
  assert.equal(engine(), axe);
});

test("accessibility reads the slide of each step, then the document in each view", async () => {
  const { properties } = stubDocument();
  const contexts: unknown[] = [];
  const shown: string[] = [];
  const axe: Axe = {
    run: (context) => {
      contexts.push(context);
      assert.equal(properties.get("--dur"), "0s");
      const id = (context as { id?: string }).id;
      return Promise.resolve({
        violations:
          id === "slide-2"
            ? [
                {
                  id: "color-contrast",
                  help: "Contrast",
                  nodes: [{ target: [".dim"] }],
                },
              ]
            : [],
      });
    },
  };

  const findings = await accessibility(
    [
      { slide: 1, step: 1 },
      { slide: 2, step: 1 },
      { slide: 2, step: 2 },
    ],
    (index) => shown.push(`step ${index}`),
    [["The menu", () => shown.push("menu")]],
    axe,
    (selector) => ({ name: `the element ${selector}`, slide: 2 }),
  );

  assert.deepEqual(shown, ["step 0", "step 1", "step 2", "menu"]);
  assert.deepEqual(contexts.slice(0, 3), [
    { id: "slide-1" },
    { id: "slide-2" },
    { id: "slide-2" },
  ]);
  assert.equal(contexts[3], (globalThis as { document?: unknown }).document);
  assert.deepEqual(findings, [
    {
      where: "Slide 2, step 1",
      rule: "color-contrast",
      help: "Contrast",
      elements: ["the element .dim"],
    },
  ]);
  assert.equal(properties.has("--dur"), false);
});

test("accessibility gives a finding for each step with a text that fails on the background of its slide", async () => {
  stubDocument();
  const axe: Axe = { run: () => Promise.resolve({ violations: [] }) };
  const measured: unknown[] = [];

  const findings = await accessibility(
    [
      { slide: 1, step: 1 },
      { slide: 2, step: 1 },
      { slide: 2, step: 2 },
      { slide: 3, step: 1 },
    ],
    () => undefined,
    [],
    axe,
    (selector) => ({ name: selector, slide: null }),
    (slide) => {
      measured.push(slide);
      const id = (slide as { id?: string }).id;
      return id === "slide-1"
        ? []
        : [
            { name: "the text “The deck”", owned: false },
            { name: "the heading “Dark on dark”", owned: true },
          ];
    },
  );

  assert.deepEqual(measured, [
    { id: "slide-1" },
    { id: "slide-2" },
    { id: "slide-2" },
    { id: "slide-3" },
  ]);
  // The same element at the next step of the slide gives no second finding.
  // The same heading on the next slide gives one, and the name of the deck in
  // the title bar does not.
  const finding = { rule: "background-contrast", help: HELP };
  assert.deepEqual(findings, [
    {
      ...finding,
      where: "Slide 2, step 1",
      elements: ["the text “The deck”", "the heading “Dark on dark”"],
    },
    {
      ...finding,
      where: "Slide 3, step 1",
      elements: ["the heading “Dark on dark”"],
    },
  ]);
});

test("write puts the result into an element, and escapes each <", () => {
  const { appended, body } = stubDocument();
  write({
    width: 1920,
    height: 1080,
    layout: ["Slide 1, step 1: the text “</script>” goes 3 px past"],
    accessibility: null,
  });
  assert.equal(appended[0]?.id, "check-result");
  assert.equal(appended[0]?.type, "application/json");
  assert.ok(!appended[0]?.textContent.includes("<"));
  assert.equal(
    (JSON.parse(appended[0]?.textContent ?? "") as { layout: string[] })
      .layout[0],
    "Slide 1, step 1: the text “</script>” goes 3 px past",
  );
  assert.equal(body.dataset.check, "done");
});
