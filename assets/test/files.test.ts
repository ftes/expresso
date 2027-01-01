import { test } from "node:test";
import assert from "node:assert/strict";
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";

// `npm test` runs only the files that match `**/*.test.ts`. A file with tests
// and a different name does not run, and `tsc` and `oxlint` accept it.
test("each file in assets/test that imports node:test ends in .test.ts", () => {
  const directory = import.meta.dirname;
  const wrong = readdirSync(directory, { recursive: true, encoding: "utf8" })
    .filter((name) => /\.[cm]?[jt]s$/.test(name))
    .filter((name) =>
      /["']node:test["']/.test(readFileSync(join(directory, name), "utf8")),
    )
    .filter((name) => !name.endsWith(".test.ts"));

  assert.deepEqual(wrong, [], `npm test does not run: ${wrong.join(", ")}`);
});
