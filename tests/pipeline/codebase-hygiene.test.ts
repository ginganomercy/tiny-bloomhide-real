/**
 * Automated codebase hygiene & architectural guardrail suite (Sprint 32).
 * Fails CI immediately if folder boundaries, line-count budgets, docstrings,
 * or script deduplication guarantees are violated.
 */

import { describe, it } from "node:test";
import assert from "node:assert/strict";
import { existsSync, readdirSync, readFileSync, statSync } from "node:fs";
import { join, relative } from "node:path";

const ROOT_DIR = process.cwd();
const MAX_TS_PRODUCTION_LINES = 320;
const MAX_GD_SERVICE_LINES = 420;
const MAX_GD_CONTROLLER_LINES = 520;
const MAX_THIN_WRAPPER_LINES = 45;

const FORBIDDEN_ROOT_FILES = new Set(["test_out.png", "package-lock.json"]);
const FORBIDDEN_SCRIPT_DUPLICATES = [
  "scripts/build_sprint11_species_cutouts.py",
  "scripts/cutout_clean_species.py",
  "scripts/extract_cutouts.py",
  "scripts/synthesize_stage_and_pose_assets.py",
];
const THIN_WRAPPER_SCRIPTS = [
  "scripts/sync_godot_assets.py",
  "scripts/build_pixel_overworld_assets.py",
  "scripts/dev-server.mjs",
];

function walkFiles(dir: string, extFilter?: string): string[] {
  if (!existsSync(dir)) return [];
  const results: string[] = [];
  for (const entry of readdirSync(dir)) {
    const full = join(dir, entry);
    const st = statSync(full);
    if (st.isDirectory()) {
      results.push(...walkFiles(full, extFilter));
    } else if (!extFilter || entry.endsWith(extFilter)) {
      results.push(full);
    }
  }
  return results.sort();
}

describe("Codebase Hygiene & Architecture Guardrails", () => {
  it("should keep repo root, docs/ root, scenes/, scripts/, and tests/ roots properly folderized", () => {
    for (const entry of readdirSync(ROOT_DIR)) {
      assert.ok(!FORBIDDEN_ROOT_FILES.has(entry), `Forbidden root scratch/lockfile present: ${entry}`);
      assert.ok(!entry.endsWith(".tmp") && !entry.endsWith(".bak"), `Forbidden temporary file at root: ${entry}`);
    }

    const docsRootFiles = readdirSync(join(ROOT_DIR, "docs")).filter((entry) =>
      statSync(join(ROOT_DIR, "docs", entry)).isFile()
    );
    assert.deepStrictEqual(docsRootFiles, ["README.md"], "docs/ root may contain only README.md");

    const flatSceneFiles = readdirSync(join(ROOT_DIR, "godot", "scenes")).filter((entry) =>
      statSync(join(ROOT_DIR, "godot", "scenes", entry)).isFile()
    );
    assert.deepStrictEqual(flatSceneFiles, [], "godot/scenes/ root must have zero flat files");

    const flatScriptFiles = readdirSync(join(ROOT_DIR, "godot", "scripts")).filter((entry) =>
      statSync(join(ROOT_DIR, "godot", "scripts", entry)).isFile()
    );
    assert.deepStrictEqual(flatScriptFiles, [], "godot/scripts/ root must have zero flat scripts");

    const flatTsTests = readdirSync(join(ROOT_DIR, "tests")).filter((entry) =>
      statSync(join(ROOT_DIR, "tests", entry)).isFile()
    );
    assert.deepStrictEqual(flatTsTests, [], "tests/ root must group all tests inside domain/scenes/pipeline");

    const flatGdTests = readdirSync(join(ROOT_DIR, "godot", "scripts", "tests")).filter((entry) =>
      statSync(join(ROOT_DIR, "godot", "scripts", "tests", entry)).isFile()
    );
    assert.deepStrictEqual(flatGdTests, [], "godot/scripts/tests/ root must group all suites into unit/integration/pipeline");
  });

  it("should enforce line-count budgets on all production TypeScript and GDScript files", () => {
    for (const file of walkFiles(join(ROOT_DIR, "src"), ".ts")) {
      const lines = readFileSync(file, "utf8").split(/\r?\n/).length;
      const rel = relative(ROOT_DIR, file).replace(/\\/g, "/");
      assert.ok(
        lines <= MAX_TS_PRODUCTION_LINES,
        `${rel} exceeds MAX_TS_PRODUCTION_LINES (${lines} > ${MAX_TS_PRODUCTION_LINES})`
      );
    }

    for (const file of walkFiles(join(ROOT_DIR, "godot", "scripts"), ".gd")) {
      const rel = relative(ROOT_DIR, file).replace(/\\/g, "/");
      if (rel.startsWith("godot/scripts/tests/")) continue;
      const lines = readFileSync(file, "utf8").split(/\r?\n/).length;
      const limit = rel.startsWith("godot/scripts/services/")
        ? MAX_GD_SERVICE_LINES
        : MAX_GD_CONTROLLER_LINES;
      assert.ok(lines <= limit, `${rel} exceeds GDScript line limit (${lines} > ${limit})`);
    }
  });

  it("should enforce ## header docstrings on production GDScript files and JSDoc on core src modules", () => {
    for (const file of walkFiles(join(ROOT_DIR, "godot", "scripts"), ".gd")) {
      const rel = relative(ROOT_DIR, file).replace(/\\/g, "/");
      if (rel.startsWith("godot/scripts/tests/")) continue;
      const topLines = readFileSync(file, "utf8").split(/\r?\n/).slice(0, 15).join("\n");
      assert.ok(topLines.includes("##"), `${rel} must include a '##' module docstring near top of file`);
    }

    const documentedTsModules = [
      "src/domain/models/GameModels.ts",
      "src/domain/RegistryLoader.ts",
      "src/domain/RigLoader.ts",
      "src/infrastructure/XmlParser.ts",
      "src/application/OrderMatchingService.ts",
      "src/application/InitialSaveStateFactory.ts",
      "src/application/ExpeditionEncounterResolver.ts",
      "src/application/OrderSettlementService.ts",
      "src/application/ShopLoopController.ts",
      "src/application/GameServerFacade.ts",
    ];
    for (const rel of documentedTsModules) {
      const src = readFileSync(join(ROOT_DIR, rel), "utf8");
      assert.ok(src.includes("/**"), `${rel} must contain JSDoc docblocks`);
    }
  });

  it("should keep deleted script duplicates absent and forwarders minimal", () => {
    for (const rel of FORBIDDEN_SCRIPT_DUPLICATES) {
      assert.ok(!existsSync(join(ROOT_DIR, rel)), `Deleted duplicate script must not return: ${rel}`);
    }
    for (const rel of THIN_WRAPPER_SCRIPTS) {
      assert.ok(existsSync(join(ROOT_DIR, rel)), `Thin forwarder must exist: ${rel}`);
      const lines = readFileSync(join(ROOT_DIR, rel), "utf8").split(/\r?\n/).length;
      assert.ok(lines <= MAX_THIN_WRAPPER_LINES, `${rel} exceeded thin-wrapper limit (${lines} lines)`);
    }
  });
});
