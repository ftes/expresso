import { test } from "node:test";
import assert from "node:assert/strict";
import { count } from "../src/chart.ts";

// A fake number. It records each read of its style and of its animations.
interface Fake {
  textContent: string;
  dataset: Record<string, string>;
  reads: number;
  getClientRects(): { length: number };
  getAnimations(): unknown[];
  computedStyleMap(): { get(name: string): { value: number } };
}

function fake(shows: boolean): Fake {
  const one: Fake = {
    textContent: "0",
    dataset: {},
    reads: 0,
    getClientRects: () => ({ length: shows ? 1 : 0 }),
    getAnimations: () => {
      one.reads += 1;
      return [];
    },
    computedStyleMap: () => {
      one.reads += 1;
      return { get: () => ({ value: 5 }) };
    },
  };
  return one;
}

function install(numbers: Fake[]): { frames: (() => void)[] } {
  const frames: (() => void)[] = [];
  const g = globalThis as unknown as Record<string, unknown>;
  g.document = {
    querySelectorAll: (selector: string) =>
      selector === ".chart-count" ? numbers : [],
  };
  g.requestAnimationFrame = (callback: () => void) => frames.push(callback);
  g.CSSUnitValue = Object;
  return { frames };
}

test("count reads only the numbers that show", () => {
  const hidden = Array.from({ length: 50 }, () => fake(false));
  const visible = fake(true);
  const { frames } = install([...hidden, visible]);

  count();
  for (let step = 0; step < 5 && frames.length > 0; step += 1) {
    frames.shift()!();
  }

  assert.ok(visible.reads > 0);
  assert.equal(
    hidden.reduce((sum, one) => sum + one.reads, 0),
    0,
  );
});

test("count starts no run when no number shows", () => {
  const { frames } = install([fake(false), fake(false)]);
  count();
  assert.equal(frames.length, 0);
});
