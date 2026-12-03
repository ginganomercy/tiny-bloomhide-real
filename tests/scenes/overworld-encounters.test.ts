import assert from "node:assert/strict";
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { describe, it } from "node:test";

const WORKSPACE_ROOT = process.cwd();

describe("Sprint 9: Tall Grass Encounters, Wild Critters & Overworld Main Scene", () => {
  it("should provide EncounterGrassZone, OverworldWildCritter, PortalDoor2D, OverworldEncounterModal, and Sprint 9 verifier", () => {
    for (const rel of [
      "godot/scripts/overworld/EncounterGrassZone.gd",
      "godot/scripts/overworld/OverworldWildCritter.gd",
      "godot/scripts/overworld/PortalDoor2D.gd",
      "godot/scenes/ui/OverworldEncounterModal.tscn",
      "godot/scripts/overworld/OverworldEncounterModalController.gd",
      "godot/scripts/tests/integration/test_overworld_encounters.gd",
    ]) {
      assert.equal(existsSync(join(WORKSPACE_ROOT, rel)), true, `Missing Sprint 9 artifact ${rel}`);
    }

    const proj = readFileSync(join(WORKSPACE_ROOT, "godot/project.godot"), "utf-8");
    // After Sprint 21 rebrand, main scene is TitleScreen.tscn which then routes to OverworldWorld.tscn.
    // OverworldWorld.tscn still exists and is a valid registered scene.
    assert.ok(
      proj.includes('run/main_scene="res://scenes/screens/OverworldWorld.tscn"') ||
      proj.includes('run/main_scene="res://scenes/screens/TitleScreen.tscn"'),
      "main_scene must be either OverworldWorld or TitleScreen (post-Sprint 21 rebrand)"
    );
  });
});
