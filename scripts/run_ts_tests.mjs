import { readdirSync, statSync } from "node:fs";
import { join, resolve } from "node:path";
import { spawnSync } from "node:child_process";

const TESTS_DIR = resolve(process.cwd(), "dist", "tests");

function collectTestFiles(dir) {
  const results = [];
  for (const entry of readdirSync(dir)) {
    const fullPath = join(dir, entry);
    const st = statSync(fullPath);
    if (st.isDirectory()) {
      results.push(...collectTestFiles(fullPath));
    } else if (entry.endsWith(".test.js")) {
      results.push(fullPath);
    }
  }
  return results.sort();
}

const files = collectTestFiles(TESTS_DIR);
if (files.length === 0) {
  console.error(`ERROR: No compiled .test.js files found in ${TESTS_DIR}`);
  process.exit(1);
}

const res = spawnSync(process.execPath, ["--test", ...files], { stdio: "inherit" });
process.exit(res.status ?? 1);
