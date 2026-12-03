import assert from "node:assert/strict";
import { existsSync } from "node:fs";
import { join } from "node:path";
import { describe, it } from "node:test";

const WORKSPACE_ROOT = process.cwd();

describe("Sprint 8: 4-Directional Overworld Movement, Camera & Mobile D-Pad", () => {
  it("should provide OverworldWorld scene, PlayerOverworld2D, MobileDPadOverlay, and Sprint 8 verifier", () => {
    for (const rel of [
      "godot/scenes/screens/OverworldWorld.tscn",
      "godot/scenes/ui/MobileDPadOverlay.tscn",
      "godot/scripts/overworld/PlayerOverworld2D.gd",
      "godot/scripts/overworld/OverworldController.gd",
      "godot/scripts/tests/integration/test_overworld_movement.gd",
    ]) {
      assert.equal(existsSync(join(WORKSPACE_ROOT, rel)), true, `Missing Sprint 8 artifact ${rel}`);
    }
  });
});
