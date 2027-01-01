import { test } from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";

// The bundle runs in the browser, which has no `process` and no `Buffer`. The
// options of `assets/tsconfig.json` must refuse them, although the tests run
// in Node.
test("the options of the bundle refuse a global of Node", () => {
  const root = fileURLToPath(new URL("../../", import.meta.url));
  const dir = mkdtempSync(join(tmpdir(), "expresso-types-"));
  try {
    writeFileSync(
      join(dir, "probe.ts"),
      'export const mode = process.env["MODE"] ?? Buffer.from("a").length;\n',
    );
    writeFileSync(
      join(dir, "tsconfig.json"),
      JSON.stringify({
        extends: join(root, "assets/tsconfig.json"),
        compilerOptions: { typeRoots: [join(root, "node_modules/@types")] },
        include: ["probe.ts"],
      }),
    );
    const tsc = join(root, "node_modules/typescript/bin/tsc");
    const result = spawnSync(
      process.execPath,
      [tsc, "-p", dir, "--pretty", "false"],
      {
        encoding: "utf8",
      },
    );
    assert.notEqual(result.status, 0, result.stdout);
    assert.match(result.stdout, /Cannot find name 'process'/);
    assert.match(result.stdout, /Cannot find name 'Buffer'/);
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
});
