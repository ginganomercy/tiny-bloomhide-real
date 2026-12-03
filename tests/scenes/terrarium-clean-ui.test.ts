import assert from "node:assert/strict";
import { existsSync } from "node:fs";
import { join } from "node:path";
import { describe, it } from "node:test";

const WORKSPACE_ROOT = process.cwd();

describe("Sprint 6: Clean Terrarium UI, Encyclopedia Deep-Link & v2 Roadmap", () => {
  it("should provide Sprint 6 Godot verification suite and Overworld v2 roadmap doc", () => {
    for (const rel of [
      "godot/scripts/tests/integration/test_terrarium_clean_ui.gd",
      "docs/planning/sprint-plan-overworld-v2.md",
    ]) {
      assert.equal(existsSync(join(WORKSPACE_ROOT, rel)), true, `Missing Sprint 6 artifact ${rel}`);
    }
  });
});
