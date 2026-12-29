// The properties of the code that stays in `state.ts`. The properties of the
// keys and the moves are ExUnit properties in `test/expresso/presenter/`.

import { test } from "node:test";
import assert from "node:assert/strict";
import * as fc from "fast-check";
import {
  accepts,
  DRIFT,
  fresh,
  limit,
  side,
  stamp,
  swipe,
  SWIPE,
} from "../src/state.ts";
import { RUNS } from "./property.ts";

// A time in milliseconds. The small times give two windows the same time.
const time = fc.oneof(fc.nat({ max: 3 }), fc.nat());

test("of two windows at the times p and q, exactly one takes the state of the other", async () => {
  await fc.assert(
    fc.property(time, time, (p, q) => {
      assert.notEqual(accepts(p, q, false), accepts(q, p, true));
    }),
    { numRuns: RUNS },
  );
});

test("stamp is more than the last time, and not less than the clock", async () => {
  await fc.assert(
    fc.property(fc.nat(), fc.nat(), (last, now) => {
      const time = stamp(last, now);
      assert.ok(time > last);
      assert.ok(time >= now);
      assert.ok(time === now || time === last + 1);
    }),
    { numRuns: RUNS },
  );
});

test("a window with an own time more than DRIFT after the clock takes a message stamped at the clock", async () => {
  await fc.assert(
    fc.property(
      fc.nat(),
      fc.nat(),
      fc.nat(),
      fc.boolean(),
      (now, after, last, speaker) => {
        const own = now + DRIFT + 1 + after;
        const incoming = limit(stamp(fresh(last, now), now), now);
        assert.ok(accepts(fresh(own, now), incoming, speaker));
      },
    ),
    { numRuns: RUNS },
  );
});

test("a click on the left third of a window is on the left third, and each other click is on the right", async () => {
  await fc.assert(
    fc.property(
      fc
        .integer({ min: 1, max: 4000 })
        .chain((width) =>
          fc.tuple(fc.constant(width), fc.integer({ min: 0, max: width - 1 })),
        ),
      ([width, x]) => {
        assert.equal(side(x, width), x < width / 3 ? "left_third" : "right");
      },
    ),
    { numRuns: RUNS },
  );
});

test("a swipe has the direction of the finger, a short or a vertical movement is not a swipe, and the opposite swipe has the other direction", async () => {
  await fc.assert(
    fc.property(
      fc.integer({ min: -500, max: 500 }),
      fc.integer({ min: -500, max: 500 }),
      (dx, dy) => {
        const result = swipe(dx, dy);
        const opposite = swipe(-dx, dy);
        if (Math.abs(dx) < SWIPE || Math.abs(dx) <= Math.abs(dy)) {
          assert.equal(result, undefined);
          assert.equal(opposite, undefined);
        } else {
          assert.equal(result, dx < 0 ? "left" : "right");
          assert.equal(opposite, dx < 0 ? "right" : "left");
        }
      },
    ),
    { numRuns: RUNS },
  );
});
