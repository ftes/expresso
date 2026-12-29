import { test } from "node:test";
import assert from "node:assert/strict";
import {
  broken,
  cut,
  first,
  fitted,
  ink,
  label,
  legible,
  overlap,
  past,
  scaled,
  sentence,
  shows,
  smallest,
  union,
  unseen,
  words,
} from "../src/layout.ts";
import type { Box, Problem } from "../src/layout.ts";

const window = { left: 0, top: 0, right: 1920, bottom: 1080 };

test("past returns null for a box inside the window, and for one pixel of rounding", () => {
  assert.equal(
    past({ left: 10, top: 10, right: 1900, bottom: 1000 }, window),
    null,
  );
  assert.equal(
    past({ left: -1, top: 0, right: 1921, bottom: 1080.5 }, window),
    null,
  );
});

test("past returns the edge with the largest distance, in whole pixels", () => {
  assert.deepEqual(
    past({ left: 100, top: 50, right: 2040.4, bottom: 900 }, window),
    {
      edge: "right",
      amount: 120,
    },
  );
  assert.deepEqual(
    past({ left: -30, top: 50, right: 1990, bottom: 900 }, window),
    {
      edge: "right",
      amount: 70,
    },
  );
  assert.deepEqual(
    past({ left: 0, top: -12, right: 100, bottom: 1300 }, window),
    {
      edge: "bottom",
      amount: 220,
    },
  );
});

test("cut returns the part of a text inside the box that cuts it, and null for no part", () => {
  const clip = { left: 992, top: 300, right: 1127, bottom: 330 };
  assert.deepEqual(
    cut({ left: 992, top: 305, right: 1531, bottom: 325 }, clip),
    {
      left: 992,
      top: 305,
      right: 1127,
      bottom: 325,
    },
  );
  assert.deepEqual(
    cut({ left: 1000, top: 305, right: 1050, bottom: 325 }, clip),
    {
      left: 1000,
      top: 305,
      right: 1050,
      bottom: 325,
    },
  );
  assert.equal(
    cut({ left: 1200, top: 305, right: 1300, bottom: 325 }, clip),
    null,
  );
});

test("cut keeps the top and the bottom of a DOMRect, whose sides are on its prototype", () => {
  const rect: Box = Object.create({
    left: 992,
    top: 305,
    right: 1531,
    bottom: 325,
  });
  assert.deepEqual(
    cut(rect, { left: 992, top: 300, right: 1127, bottom: 330 }),
    {
      left: 992,
      top: 305,
      right: 1127,
      bottom: 325,
    },
  );
});

// The digits of a font with an ascent of 9.5 and a descent of 2.5 are 7 high.
const digits = {
  fontBoundingBoxAscent: 9.5,
  fontBoundingBoxDescent: 2.5,
  actualBoundingBoxAscent: 7,
  actualBoundingBoxDescent: 0,
};

test("ink leaves out the space over and under the letters of a line", () => {
  assert.deepEqual(
    ink({ left: 10, top: 100, right: 50, bottom: 112 }, digits),
    { left: 10, top: 102.5, right: 50, bottom: 109.5 },
  );
  // A line at two times the size, such as the text of an SVG.
  assert.deepEqual(
    ink({ left: 10, top: 100, right: 50, bottom: 124 }, digits),
    { left: 10, top: 105, right: 50, bottom: 119 },
  );
});

test("overlap needs more than one pixel in each direction", () => {
  const box = { left: 100, top: 100, right: 140, bottom: 112 };
  const move = (x: number, y: number): Box => ({
    left: box.left + x,
    top: box.top + y,
    right: box.right + x,
    bottom: box.bottom + y,
  });
  assert.equal(overlap(box, box), true);
  assert.equal(overlap(box, move(38, 10)), true);
  assert.equal(overlap(box, move(-38, -10)), true);
  assert.equal(overlap(box, move(39, 0)), false);
  assert.equal(overlap(box, move(0, 11)), false);
  assert.equal(overlap(box, move(60, 0)), false);
  // A box with no width, such as the end of a line of code.
  assert.equal(overlap(box, { ...box, left: 120, right: 120 }), false);
});

test("fitted returns the part of a box that a picture fills", () => {
  const box = { left: 100, top: 0, right: 500, bottom: 200 };
  assert.deepEqual(fitted(box, 100, 100), {
    left: 200,
    top: 0,
    right: 400,
    bottom: 200,
  });
  assert.deepEqual(fitted(box, 800, 200), {
    left: 100,
    top: 50,
    right: 500,
    bottom: 150,
  });
  assert.deepEqual(fitted(box, 40, 20), box);
});

test("fitted returns the box of a picture with no size of its own", () => {
  const box = { left: 100, top: 0, right: 500, bottom: 200 };
  assert.deepEqual(fitted(box, 0, 0), box);
});

test("union returns the smallest box that holds each box, and null for no box", () => {
  assert.equal(union([]), null);
  assert.deepEqual(
    union([
      { left: 10, top: 20, right: 30, bottom: 40 },
      { left: -5, top: 25, right: 15, bottom: 60 },
    ]),
    { left: -5, top: 20, right: 30, bottom: 60 },
  );
});

test("broken counts the lines that are more than one and a half line heights", () => {
  assert.equal(broken([20, 20, 40, 20, 60], 20), 2);
  assert.equal(broken([20, 29], 20), 0);
  assert.equal(broken([], 20), 0);
});

test("broken counts no line when the line height is unknown", () => {
  assert.equal(broken([40, 60], 0), 0);
  assert.equal(broken([40, 60], Number.NaN), 0);
});

test("scaled multiplies the font size by the vertical scale of the matrix", () => {
  assert.equal(scaled(20, { c: 0, d: 0.5 }), 10);
  // A text that turns by a quarter turn keeps its size.
  assert.equal(scaled(20, { c: -0.5, d: 0 }), 10);
  assert.equal(scaled(20, { c: 3, d: 4 }), 100);
});

test("legible is 1/60 of the window height", () => {
  assert.equal(legible(720), 12);
  assert.equal(legible(1080), 18);
  assert.equal(legible(768), 12.8);
});

test("shows returns false for no paint, for a transparent color and for an opacity of zero", () => {
  for (const paint of [
    "none",
    "rgba(255, 0, 0, 0)",
    "color(srgb 1 0 0 / 0)",
    "oklch(0.6 0.2 30 / 0)",
    "color(srgb 1 0 0 / none)",
  ]) {
    assert.equal(shows(paint, "1"), false, paint);
  }
  assert.equal(shows("rgb(255, 0, 0)", "0"), false);
  assert.equal(shows('url("#fade")', "0"), false);
});

test("shows returns true for a color with an alpha and for a gradient", () => {
  for (const paint of [
    "rgb(255, 0, 0)",
    "rgba(255, 0, 0, 0.004)",
    "color(srgb 1 0 0)",
    "oklch(0.6 0.2 0 / 0.5)",
    'url("#fade")',
    'url("#fade") rgba(0, 0, 0, 0)',
  ]) {
    assert.equal(shows(paint, "0.5"), true, paint);
  }
});

test("smallest returns the smallest size under the limit, rounded down to a tenth", () => {
  assert.equal(smallest([20, 11.36, 14], 12), 11.3);
  assert.equal(smallest([6.44], 12), 6.4);
  assert.equal(smallest([11.99], 12), 11.9);
  assert.equal(smallest([15.9, 22], 18), 15.9);
});

test("smallest returns null for no text, for no text under the limit and for a size of zero", () => {
  assert.equal(smallest([], 12), null);
  assert.equal(smallest([12, 30], 12), null);
  assert.equal(smallest([0, 14], 12), null);
  assert.equal(smallest([10], 8), null);
});

test("label names the kind and the start of the text", () => {
  assert.equal(label("math", "  s =\n  o + x "), "math “s = o + x”");
  assert.equal(label("diagram", ""), "diagram");
  assert.equal(label("code", "x".repeat(50)), `code “${"x".repeat(40)}…”`);
});

type Style = Partial<
  Record<"clipPath" | "overflowX" | "width" | "height", string>
>;

// An element with the computed style that `unseen` reads, and with texts and
// elements inside it. `nodes` holds each text node, in the order of the
// document.
type Part = {
  tag: string;
  style: Style;
  parentElement: Part | null;
  nodes: { textContent: string; parentElement: Part }[];
  textContent: string;
  closest: (selector: string) => Part | null;
};

function part(style: Style, ...children: (string | Part)[]): Part {
  return tagged("div", style, ...children);
}

function tagged(
  tag: string,
  style: Style,
  ...children: (string | Part)[]
): Part {
  const nodes: Part["nodes"] = [];
  const element: Part = {
    tag,
    style: {
      clipPath: "none",
      overflowX: "visible",
      width: "auto",
      height: "auto",
      ...style,
    },
    parentElement: null,
    nodes,
    textContent: "",
    closest: (selector) =>
      selector.split(", ").includes(tag)
        ? element
        : (element.parentElement?.closest(selector) ?? null),
  };
  for (const child of children) {
    if (typeof child === "string") {
      nodes.push({ textContent: child, parentElement: element });
    } else {
      child.parentElement = element;
      nodes.push(...child.nodes);
    }
  }
  element.textContent = nodes.map((node) => node.textContent).join("");
  return element;
}

// Give `getComputedStyle` and a tree walker for the elements of `part`.
function stubStyles(): void {
  Object.assign(globalThis, {
    getComputedStyle: (element: Part) => element.style,
    NodeFilter: { SHOW_TEXT: 4 },
    document: {
      createTreeWalker: ({ nodes }: Part) => {
        const rest = [...nodes];
        return { nextNode: () => rest.shift() ?? null };
      },
    },
  });
}

const as = (element: Part): Element => element as unknown as Element;

// The box of a class of the style sheet for a screen reader. The browser gives
// a table the width of its cells, and not the width of 1 px.
const CLIPPED: Style = {
  clipPath: "inset(50%)",
  overflowX: "hidden",
  width: "240px",
  height: "96px",
};

// The box of a class of a deck, with no `clip-path`.
const SMALL: Style = { overflowX: "hidden", width: "1px", height: "1px" };

test("unseen returns true for an element in a box that shows nothing", () => {
  stubStyles();
  for (const style of [CLIPPED, SMALL]) {
    const inside = part({});
    const list = part(style, inside);
    part({}, list);
    assert.equal(unseen(as(list)), true);
    assert.equal(unseen(as(inside)), true);
  }
});

test("unseen returns false for a box that shows a part of its text", () => {
  stubStyles();
  for (const style of [
    {},
    { overflowX: "hidden", width: "200px", height: "1px" },
    { overflowX: "hidden", width: "1px", height: "40px" },
    { width: "1px", height: "1px" },
    { clipPath: "inset(-16px 50% -16px -16px)" },
  ]) {
    assert.equal(unseen(as(part({}, part(style)))), false);
    assert.equal(unseen(as(part(style))), false);
  }
});

test("words leaves out the text for a screen reader", () => {
  stubStyles();
  const box = part({}, "Black on white");
  const list = part(CLIPPED, part({}, "Black on white"));
  assert.equal(words(as(part({}, box, list))), "Black on white");
});

test("words returns the text for a screen reader when there is no other text", () => {
  stubStyles();
  const list = part(CLIPPED, part({}, "a, to b"));
  assert.equal(words(as(part({}, part({}, " \n "), list))).trim(), "a, to b");
  assert.equal(words(as(part({}))), "");
});

test("words leaves out a style sheet, a title and a description, also with no other text", () => {
  stubStyles();
  const aside = (): Part[] => [
    tagged("style", {}, ".a { fill: red; }"),
    tagged("title", {}, "node1"),
    tagged("desc", {}, "A drawing"),
    tagged("metadata", {}, "image/svg+xml"),
  ];
  const text = tagged("text", {}, "alpha");
  assert.equal(words(as(part({}, ...aside(), text))).trim(), "alpha");
  const list = part(CLIPPED, tagged("li", {}, "alpha, to beta"));
  assert.equal(words(as(part({}, ...aside(), list))).trim(), "alpha, to beta");
  assert.equal(words(as(part({}, ...aside()))), "");
});

test("words puts a space between two texts of an SVG, and not inside one text", () => {
  stubStyles();
  const water = tagged("text", {}, "H", tagged("tspan", {}, "2"), "O");
  const line = (text: string): Part => tagged("tspan[x]", {}, text);
  const label = tagged("text", {}, line("Web"), line("server"));
  assert.equal(words(as(part({}, water, label))), " H2O Web server");
  const code = [part({}, "const"), part({}, " a")];
  assert.equal(words(as(part({}, ...code))), "const a");
});

const outside: Problem = {
  slide: 6,
  step: 3,
  kind: "outside",
  edge: "right",
  amount: 120,
  element: "math “s”",
};

const wrap: Problem = {
  slide: 13,
  step: 1,
  kind: "wrap",
  edge: null,
  amount: 2,
  element: "code “m1”",
};

const small: Problem = {
  slide: 22,
  step: 1,
  kind: "small",
  edge: null,
  amount: 6.4,
  limit: 12,
  element: "chart “Widgets”",
};

const under: Problem = {
  slide: 2,
  step: 1,
  kind: "under",
  edge: null,
  amount: 0,
  element: "shape “Report of 2025”",
};

test("sentence tells the slide, the step and the problem", () => {
  assert.equal(
    sentence(under),
    "Slide 2, step 1: the shape “Report of 2025” goes under the slide number",
  );
  assert.equal(
    sentence(outside),
    "Slide 6, step 3: the math “s” goes 120 px past the right edge",
  );
  assert.equal(
    sentence(wrap),
    "Slide 13, step 1: 2 lines break in the code “m1”",
  );
  assert.equal(
    sentence({ ...wrap, amount: 1 }),
    "Slide 13, step 1: 1 line breaks in the code “m1”",
  );
  assert.equal(
    sentence(small),
    "Slide 22, step 1: the text in the chart “Widgets” is 6.4 px, less than 1/60 of the window height (12 px)",
  );
  assert.equal(
    sentence({ ...small, amount: 12.4, limit: 12.8 }),
    "Slide 22, step 1: the text in the chart “Widgets” is 12.4 px, less than 1/60 of the window height (12.8 px)",
  );
});

test("first keeps the first step of each problem", () => {
  const later = { ...outside, step: 4, amount: 130 };
  const other = { ...outside, edge: "bottom" as const };
  assert.deepEqual(
    first([
      ["math", outside],
      ["math", later],
      ["code", wrap],
      ["math", other],
    ]),
    [outside, wrap, other],
  );
});

test("first keeps the problems of two elements with the same name", () => {
  const arrow: Problem = {
    slide: 3,
    step: 1,
    kind: "outside",
    edge: "right",
    amount: 40,
    element: label("shape", ""),
  };
  const far = { ...arrow, amount: 220 };
  assert.deepEqual(
    first([
      [{}, arrow],
      [{}, far],
    ]),
    [arrow, far],
  );
});
