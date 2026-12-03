import { existsSync, readdirSync, statSync } from "node:fs";
import { join, relative, resolve } from "node:path";
import { spawnSync } from "node:child_process";

/**
 * Recursively collects compiled `.test.js` files under `dist/tests/`
 * that map to an active `.ts` test file under `tests/`, then executes
 * them with Node's native test runner.
 */
const ROOT_DIR = process.cwd();
const TESTS_SRC_DIR = resolve(ROOT_DIR, "tests");
const TESTS_DIST_DIR = resolve(ROOT_DIR, "dist", "tests");

function collectTestFiles(dir) {
  const results = [];
  for (const entry of readdirSync(dir)) {
    const fullPath = join(dir, entry);
    const st = statSync(fullPath);
    if (st.isDirectory()) {
      results.push(...collectTestFiles(fullPath));
    } else if (entry.endsWith(".test.js")) {
      const relSource = relative(TESTS_DIST_DIR, fullPath).replace(/\.js$/, ".ts");
      if (existsSync(join(TESTS_SRC_DIR, relSource))) {
        results.push(fullPath);
      }
    }
  }
  return results.sort();
}

const files = collectTestFiles(TESTS_DIST_DIR);
if (files.length === 0) {
  console.error(`ERROR: No compiled .test.js files found in ${TESTS_DIST_DIR}`);
  process.exit(1);
}

const res = spawnSync(process.execPath, ["--test", ...files], { stdio: "inherit" });
process.exit(res.status ?? 1);
