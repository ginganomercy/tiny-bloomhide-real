/**
 * Sprint 17 — Repository Hygiene, Folder Organization & Developer CLI
 *
 * Verifies:
 * - scripts/pipeline/ directory exists with canonical sync and pixel scripts
 * - scripts/tools/ directory exists with offline cutouts and dev-server scripts
 * - Backward compatibility stubs remain in scripts/ root
 * - package.json defines all required developer CLI commands
 * - docs/README.md contains the complete Sprint 1 to 17 history matrix
 * - scripts/README.md documents the reorganized directory structure
 */

import { describe, it } from "node:test";
import assert from "node:assert/strict";
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";

const ROOT_DIR = process.cwd();

describe("Sprint 17 — Folder Organization", () => {
  it("should have scripts/pipeline directory", () => {
    assert.ok(
      existsSync(join(ROOT_DIR, "scripts/pipeline")),
      "scripts/pipeline/ must exist"
    );
  });

  it("should have scripts/tools directory", () => {
    assert.ok(
      existsSync(join(ROOT_DIR, "scripts/tools")),
      "scripts/tools/ must exist"
    );
  });

  it("should have canonical pipeline scripts in scripts/pipeline/", () => {
    assert.ok(
      existsSync(join(ROOT_DIR, "scripts/pipeline/sync_godot_assets.py")),
      "scripts/pipeline/sync_godot_assets.py must exist"
    );
    assert.ok(
      existsSync(
        join(ROOT_DIR, "scripts/pipeline/build_pixel_overworld_assets.py")
      ),
      "scripts/pipeline/build_pixel_overworld_assets.py must exist"
    );
  });

  it("should have offline generator utilities in scripts/tools/", () => {
    assert.ok(
      existsSync(
        join(ROOT_DIR, "scripts/tools/build_sprint11_species_cutouts.py")
      ),
      "scripts/tools/build_sprint11_species_cutouts.py must exist"
    );
    assert.ok(
      existsSync(join(ROOT_DIR, "scripts/tools/cutout_clean_species.py")),
      "scripts/tools/cutout_clean_species.py must exist"
    );
    assert.ok(
      existsSync(join(ROOT_DIR, "scripts/tools/extract_cutouts.py")),
      "scripts/tools/extract_cutouts.py must exist"
    );
    assert.ok(
      existsSync(
        join(ROOT_DIR, "scripts/tools/synthesize_stage_and_pose_assets.py")
      ),
      "scripts/tools/synthesize_stage_and_pose_assets.py must exist"
    );
    assert.ok(
      existsSync(join(ROOT_DIR, "scripts/tools/dev-server.mjs")),
      "scripts/tools/dev-server.mjs must exist"
    );
  });

  it("should retain backward-compatible runners in scripts/ root", () => {
    assert.ok(
      existsSync(join(ROOT_DIR, "scripts/sync_godot_assets.py")),
      "scripts/sync_godot_assets.py root stub must exist"
    );
    assert.ok(
      existsSync(join(ROOT_DIR, "scripts/build_pixel_overworld_assets.py")),
      "scripts/build_pixel_overworld_assets.py root stub must exist"
    );
    assert.ok(
      existsSync(join(ROOT_DIR, "scripts/dev-server.mjs")),
      "scripts/dev-server.mjs root stub must exist"
    );
    assert.ok(
      existsSync(join(ROOT_DIR, "scripts/run_godot_tests.py")),
      "scripts/run_godot_tests.py must exist"
    );
  });
});

describe("Sprint 17 — package.json CLI Automation", () => {
  const pkgRaw = readFileSync(join(ROOT_DIR, "package.json"), "utf8");
  const pkg = JSON.parse(pkgRaw) as { scripts?: Record<string, string> };
  const scripts = pkg.scripts ?? {};

  it("should define sync:assets pointing to pipeline", () => {
    assert.ok(scripts["sync:assets"], "sync:assets must be defined");
    assert.ok(
      scripts["sync:assets"].includes("pipeline/sync_godot_assets.py"),
      "sync:assets must target pipeline/sync_godot_assets.py"
    );
  });

  it("should define build:pixel pointing to pipeline", () => {
    assert.ok(scripts["build:pixel"], "build:pixel must be defined");
    assert.ok(
      scripts["build:pixel"].includes("pipeline/build_pixel_overworld_assets.py"),
      "build:pixel must target pipeline/build_pixel_overworld_assets.py"
    );
  });

  it("should define test:godot runner", () => {
    assert.ok(scripts["test:godot"], "test:godot must be defined");
    assert.ok(
      scripts["test:godot"].includes("run_godot_tests.py"),
      "test:godot must run run_godot_tests.py"
    );
  });

  it("should define verify:all comprehensive validation", () => {
    assert.ok(scripts["verify:all"], "verify:all must be defined");
  });

  it("should define export presets build:windows and build:android", () => {
    assert.ok(scripts["build:windows"], "build:windows must be defined");
    assert.ok(scripts["build:android"], "build:android must be defined");
  });
});

describe("Sprint 17 — Documentation Hygiene", () => {
  it("should document directory structure in scripts/README.md", () => {
    const readme = readFileSync(join(ROOT_DIR, "scripts/README.md"), "utf8");
    assert.ok(readme.includes("pipeline/"), "scripts/README.md must describe pipeline/");
    assert.ok(readme.includes("tools/"), "scripts/README.md must describe tools/");
    assert.ok(
      readme.includes("sync:assets"),
      "scripts/README.md must list CLI commands"
    );
  });

  it("should contain Sprint 1 to 17 history matrix in docs/README.md", () => {
    const docsReadme = readFileSync(join(ROOT_DIR, "docs/README.md"), "utf8");
    for (let s = 1; s <= 17; s++) {
      assert.ok(
        docsReadme.includes(`Sprint ${s}`),
        `docs/README.md must include Sprint ${s}`
      );
    }
    assert.ok(
      docsReadme.includes("verify:all"),
      "docs/README.md must reference verification commands"
    );
  });
});
