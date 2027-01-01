import { test } from "node:test";
import assert from "node:assert/strict";
import { distance, forget, names, place } from "../src/move.ts";
import type { Box } from "../src/layout.ts";

const box = (left: number, top: number, right: number, bottom: number) => ({
  left,
  top,
  right,
  bottom,
});

test("distance goes from the center of one box to the center of the other", () => {
  assert.deepEqual(distance(box(0, 0, 10, 10), box(100, 20, 120, 40), 1), {
    x: 105,
    y: 25,
  });
  assert.deepEqual(distance(box(100, 20, 120, 40), box(0, 0, 10, 10), 1), {
    x: -105,
    y: -25,
  });
});

test("distance divides by the scale of the slide, with two decimals", () => {
  assert.deepEqual(distance(box(0, 0, 10, 10), box(100, 0, 110, 10), 2), {
    x: 50,
    y: 0,
  });
  assert.deepEqual(distance(box(0, 0, 0, 0), box(10, 0, 10, 0), 3), {
    x: 3.33,
    y: 0,
  });
});

test("a box at the same center gives zero, and not minus zero", () => {
  const { x, y } = distance(box(0, 0, 10, 10), box(-5, -5, 15, 15), -1);
  assert.ok(Object.is(x, 0) && Object.is(y, 0));
});

test("names gives the data-part and each class of an element", () => {
  const element = (attributes: Record<string, string>) => ({
    getAttribute: (name: string) => attributes[name] ?? null,
  });
  assert.deepEqual(
    names(element({ "data-part": "redex", class: "math-part  arg" })),
    ["redex", "math-part", "arg"],
  );
  assert.deepEqual(names(element({})), []);
});

// A fake element for `place`, because Node has no DOM. `cloneNode` copies the
// inline style, as a browser does. A clone gets the box function of its
// source.
type Rect = { left: number; top: number; width: number; height: number };

// The fake counts the layouts that a browser makes. A write to the document
// makes the layout old. The next read of a box then forces a new layout.
const layout = { old: false, count: 0 };

function read(): void {
  if (layout.old) {
    layout.old = false;
    layout.count += 1;
  }
}

class FakeStyle {
  #values: Record<string, string> = {};
  get fontSize(): string {
    return this.#values.fontSize ?? "";
  }
  set fontSize(value: string) {
    this.#values.fontSize = value;
    layout.old = true;
  }
  get width(): string {
    return this.#values.width ?? "";
  }
  set width(value: string) {
    this.#values.width = value;
    layout.old = true;
  }
  get left(): string {
    return this.#values.left ?? "";
  }
  set left(value: string) {
    this.#values.left = value;
    layout.old = true;
  }
  get top(): string {
    return this.#values.top ?? "";
  }
  set top(value: string) {
    this.#values.top = value;
    layout.old = true;
  }
  properties: Record<string, string> = {};
  setProperty(name: string, value: string): void {
    this.properties[name] = value;
  }
}

class FakeElement {
  parentElement: FakeElement | null = null;
  children: FakeElement[] = [];
  style = new FakeStyle();
  readonly classList = {
    add: (name: string): void => {
      layout.old = true;
      this.setAttribute("class", `${this.getAttribute("class") ?? ""} ${name}`);
    },
    contains: (name: string): boolean => this.classes().includes(name),
  };
  readonly tag: string;
  readonly attributes: Map<string, string>;
  readonly rect: (element: FakeElement) => Rect;

  constructor(
    tag: string,
    attributes: Record<string, string>,
    rect: (element: FakeElement) => Rect,
    children: FakeElement[] = [],
  ) {
    this.tag = tag;
    this.attributes = new Map(Object.entries(attributes));
    this.rect = rect;
    for (const child of children) {
      child.parentElement = this;
      this.children.push(child);
    }
  }

  get offsetWidth(): number {
    read();
    return this.rect(this).width;
  }

  classes(): string[] {
    return (this.getAttribute("class") ?? "").split(/\s+/);
  }

  getAttribute(name: string): string | null {
    return this.attributes.get(name) ?? null;
  }

  setAttribute(name: string, value: string): void {
    layout.old = true;
    this.attributes.set(name, value);
  }

  // A selector such as `*`, `.math`, `[data-move-to]` or
  // `math.math-copy[data-part="x"]`.
  matches(selector: string): boolean {
    const parts =
      /^(\*|[a-z]+)?(?:\.([\w-]+))?(?:\[([\w-]+)(?:="([^"]*)")?\])?$/.exec(
        selector,
      );
    assert.ok(parts !== null, `the fake has no selector ${selector}`);
    const [, tag, name, attribute, value] = parts;
    return (
      (tag === undefined || tag === "*" || tag === this.tag) &&
      (name === undefined || this.classes().includes(name)) &&
      (attribute === undefined ||
        (value === undefined
          ? this.attributes.has(attribute)
          : this.getAttribute(attribute) === value))
    );
  }

  closest(selector: string): FakeElement | null {
    return this.matches(selector)
      ? this
      : (this.parentElement?.closest(selector) ?? null);
  }

  querySelectorAll(selector: string): FakeElement[] {
    return this.children.flatMap((child) => [
      ...(child.matches(selector) ? [child] : []),
      ...child.querySelectorAll(selector),
    ]);
  }

  querySelector(selector: string): FakeElement | null {
    return this.querySelectorAll(selector)[0] ?? null;
  }

  cloneNode(deep: boolean): FakeElement {
    const clone = new FakeElement(
      this.tag,
      Object.fromEntries(this.attributes),
      this.rect,
      deep ? this.children.map((child) => child.cloneNode(true)) : [],
    );
    Object.assign(clone.style, this.style, {
      properties: { ...this.style.properties },
    });
    return clone;
  }

  after(node: FakeElement): void {
    const parent = this.parentElement;
    assert.ok(parent !== null);
    layout.old = true;
    node.parentElement = parent;
    parent.children.splice(parent.children.indexOf(this) + 1, 0, node);
  }

  remove(): void {
    const parent = this.parentElement;
    if (parent !== null) {
      layout.old = true;
      parent.children.splice(parent.children.indexOf(this), 1);
      this.parentElement = null;
    }
  }

  getBoundingClientRect(): Box & { width: number } {
    read();
    const { left, top, width, height } = this.rect(this);
    return { left, top, right: left + width, bottom: top + height, width };
  }

  removeAttribute(name: string): void {
    layout.old = true;
    this.attributes.delete(name);
  }

  getClientRects(): Rect[] {
    read();
    const rect = this.rect(this);
    return rect.width > 0 ? [rect] : [];
  }
}

const at = (left: number, width: number) => (): Rect => ({
  left,
  top: 0,
  width,
  height: 20,
});

test("a second measure multiplies the font size of a copy", () => {
  // The width of the copy at 1em. A font that loads changes it.
  let natural = 100;
  const em = (element: FakeElement): number =>
    Number.parseFloat(element.style.fontSize) || 1;
  const copy = new FakeElement(
    "math",
    {
      class: "math-copy math-part part-copy",
      "data-part": "x@copy",
      "data-copy-of": "x",
      "data-move-to": "y",
    },
    (element) => ({
      left: 0,
      top: 0,
      width: natural * em(element),
      height: 20,
    }),
  );
  const formula = new FakeElement("math", {}, at(0, 200), [
    new FakeElement("mi", { "data-part": "x" }, at(10, 50)),
    new FakeElement("mi", { "data-part": "y" }, at(100, 50)),
  ]);
  const math = new FakeElement("span", { class: "math" }, at(0, 200), [
    formula,
    copy,
  ]);
  const body = new FakeElement("body", {}, at(0, 1280), [math]);
  Object.assign(globalThis, {
    document: body,
    window: { innerWidth: 1280, innerHeight: 720 },
    CSS: { escape: (value: string) => value },
    getComputedStyle: () => ({ fontSize: "16px" }),
  });

  place();
  assert.equal(copy.style.fontSize, "0.5em");

  // The copy of the formula keeps the size of the first measure, so the ratio
  // of 50 to 45 multiplies 0.5em.
  natural = 90;
  forget();
  place();
  assert.equal(copy.style.fontSize, "0.556em");
});

test("place makes a fixed number of layouts for any number of formulas", () => {
  const formulas = Array.from({ length: 6 }, (_, index) => {
    const copy = new FakeElement(
      "math",
      {
        class: "math-copy math-part part-copy",
        "data-part": "x@copy",
        "data-copy-of": "x",
        "data-move-to": "y",
        "data-el": `e${index}`,
      },
      (element) => ({
        left: 0,
        top: 0,
        width: 100 * (Number.parseFloat(element.style.fontSize) || 1),
        height: 20,
      }),
    );
    const formula = new FakeElement("math", {}, at(0, 200), [
      new FakeElement("mi", { "data-part": "x" }, at(10, 50)),
      new FakeElement("mi", { "data-part": "y" }, at(100, 50)),
    ]);
    return new FakeElement("span", { class: "math" }, at(0, 200), [
      formula,
      copy,
    ]);
  });
  const body = new FakeElement("body", {}, at(0, 1280), formulas);
  Object.assign(globalThis, {
    document: body,
    window: { innerWidth: 1000, innerHeight: 600 },
    CSS: { escape: (value: string) => value },
    getComputedStyle: () => ({ fontSize: "16px" }),
  });

  layout.old = true;
  layout.count = 0;
  place();
  assert.ok(
    layout.count <= 4,
    `place made ${layout.count} layouts for 6 formulas`,
  );
});

test("place shows the handout for a moment to measure its formulas, in rem", () => {
  const root = new FakeElement("html", {}, at(0, 1280));
  // A page of the handout has a size only while the root has the attribute.
  const size = (width: number) => (): Rect =>
    root.getAttribute("data-measure") === "handout"
      ? { left: 0, top: 0, width, height: 20 }
      : { left: 0, top: 0, width: 0, height: 0 };
  const formula = new FakeElement("math", {}, size(200), [
    new FakeElement(
      "mi",
      { "data-part": "x", "data-move-to": "y", "data-el": "a" },
      () => ({ ...size(50)(), left: 10 }),
    ),
    new FakeElement("mi", { "data-part": "y" }, () => ({
      ...size(50)(),
      left: 130,
    })),
  ]);
  const math = new FakeElement("span", { class: "math" }, size(200), [formula]);
  const handout = new FakeElement("div", { class: "handout" }, size(1280), [
    math,
  ]);
  const body = new FakeElement("body", {}, at(0, 1280), [handout]);
  Object.assign(globalThis, {
    document: Object.assign(body, { documentElement: root }),
    window: { innerWidth: 1280, innerHeight: 720 },
    CSS: { escape: (value: string) => value },
    getComputedStyle: () => ({ fontSize: "40px" }),
  });

  forget();
  place();
  const [part] = formula.querySelectorAll("mi");
  // The part moves by 120px, which is 3rem at a root font size of 40px.
  assert.equal(part?.style.properties["--to-x-y"], "3rem");
  assert.equal(root.getAttribute("data-measure"), null);
});
