/**
 * Sprints 71–78 — HD-2D Semi-3D Botanical Diorama & Glass-Box Terrarium Guardrails
 *
 * Ensures OverworldWorld3D, TerrariumMain3D, SceneVisualRouter, and 3D spatial shaders
 * exist, declare TARGET RENDERER: gl_compatibility, and contain zero dynamic for() loops.
 */

import { describe, it } from "node:test";
import assert from "node:assert/strict";
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";

const ROOT_DIR = process.cwd();

describe("Sprints 71–78 — Semi-3D HD-2D Diorama & Glass-Box Terrarium", () => {
  it("should provide OverworldWorld3D, TerrariumMain3D, and modular diorama scripts", () => {
    const required = [
      "godot/scenes/screens/OverworldWorld3D.tscn",
      "godot/scenes/screens/TerrariumMain3D.tscn",
      "godot/scripts/diorama/SceneVisualRouter.gd",
      "godot/scripts/diorama/World3DElevationMap.gd",
      "godot/scripts/diorama/World3DTerrainBuilder.gd",
      "godot/scripts/diorama/World3DArchitectureBuilder.gd",
      "godot/scripts/diorama/World3DTextureFactory.gd",
      "godot/scripts/diorama/World3DAtmosphereFX.gd",
      "godot/scripts/diorama/World3DFloraBuilder.gd",
      "godot/scripts/diorama/CircadianLighting3D.gd",
      "godot/scripts/diorama/PlayerOverworld3D.gd",
      "godot/scripts/diorama/OverworldNpc3D.gd",
      "godot/scripts/diorama/Terrarium3DHabitatBuilder.gd",
      "godot/scripts/diorama/Terrarium3DController.gd",
      "godot/scripts/diorama/InsectCreature3D.gd",
    ];
    for (const rel of required) {
      assert.equal(existsSync(join(ROOT_DIR, rel)), true, `Missing Semi-3D file ${rel}`);
    }
  });

  it("should enforce gl_compatibility compatibility & zero dynamic loops on all 3D spatial shaders", () => {
    for (const shRel of [
      "godot/shaders/water_plane_3d.gdshader",
      "godot/shaders/wingspan_creature_3d.gdshader",
    ]) {
      const src = readFileSync(join(ROOT_DIR, shRel), "utf8");
      assert.equal(src.includes("TARGET RENDERER: gl_compatibility"), true, `${shRel} missing gl_compatibility tag`);
      assert.equal(src.includes("for ("), false, `${shRel} contains forbidden dynamic for() loop`);
    }
  });
});
