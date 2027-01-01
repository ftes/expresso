import { test } from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";

// Without `"type": "module"` in `package.json`, Node parses each `.ts` file
// again as an ES module and writes a warning for it.
test("node reads a .ts file as an ES module with no warning", () => {
  const file = fileURLToPath(new URL("../src/decode.ts", import.meta.url));
  const result = spawnSync(process.execPath, [file], { encoding: "utf8" });

  assert.equal(result.status, 0, result.stderr);
  assert.doesNotMatch(result.stderr, /MODULE_TYPELESS_PACKAGE_JSON/);
});
