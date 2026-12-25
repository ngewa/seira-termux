import assert from "node:assert/strict";
import fs, { linkSync } from "node:fs";
import { link as linkPromise } from "node:fs/promises";
import os from "node:os";
import path from "node:path";

const dir = fs.mkdtempSync(path.join(os.tmpdir(), "seira-termux-test-"));
const src = path.join(dir, "src.json");
const dst1 = path.join(dir, "dst1.json");
const dst2 = path.join(dir, "dst2.json");
const dst3 = path.join(dir, "dst3.json");

try {
  fs.writeFileSync(src, '{"ok":true}\n', { mode: 0o600 });

  linkSync(src, dst1);
  assert.equal(fs.readFileSync(dst1, "utf8"), '{"ok":true}\n');
  assert.throws(() => linkSync(src, dst1), { code: "EEXIST" });
  assert.throws(() => linkSync(`${src}.missing`, dst2), { code: "ENOENT" });

  await linkPromise(src, dst2);
  assert.equal(fs.readFileSync(dst2, "utf8"), '{"ok":true}\n');
  await assert.rejects(() => linkPromise(src, dst2), { code: "EEXIST" });

  await new Promise((resolve, reject) => {
    fs.link(src, dst3, (err) => (err ? reject(err) : resolve()));
  });
  assert.equal(fs.readFileSync(dst3, "utf8"), '{"ok":true}\n');

  const opts = process.env.NODE_OPTIONS ?? "";
  assert.ok(opts.includes("link-shim.mjs"), "NODE_OPTIONS should include link-shim.mjs");
  const occurrences = opts.match(/link-shim\.mjs/g)?.length ?? 0;
  assert.equal(occurrences, 1, "NODE_OPTIONS should not duplicate link-shim.mjs");

  console.log("PASS: link-shim tests passed");
} finally {
  fs.rmSync(dir, { recursive: true, force: true });
}
