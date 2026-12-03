import assert from "node:assert/strict";
import { existsSync } from "node:fs";
import { join } from "node:path";
import { describe, it } from "node:test";

const WORKSPACE_ROOT = process.cwd();

describe("Sprint 4: Field Expedition & Release-to-Wild Godot Artifacts", () => {
  it("should provide FieldExpedition scene, controller, and headless verification suite", () => {
    for (const rel of [
      "godot/scenes/screens/FieldExpedition.tscn",
      "godot/scripts/scenes/expedition/FieldExpeditionController.gd",
      "godot/scripts/tests/integration/test_expedition_scene.gd",
    ]) {
      assert.equal(existsSync(join(WORKSPACE_ROOT, rel)), true, `Missing Sprint 4 artifact ${rel}`);
    }
  });
});
