import assert from "node:assert/strict";
import { existsSync } from "node:fs";
import { join } from "node:path";
import { describe, it } from "node:test";

const WORKSPACE_ROOT = process.cwd();

describe("Sprint 5: Genetics Breeding Lab, Diet Morph & NPC Story Shop Godot Artifacts", () => {
  it("should provide BreedingShop scene, controller, and Sprint 5 headless verification suite", () => {
    for (const rel of [
      "godot/scenes/screens/BreedingShop.tscn",
      "godot/scripts/scenes/breeding/BreedingShopController.gd",
      "godot/scripts/tests/integration/test_breeding_shop_scene.gd",
    ]) {
      assert.equal(existsSync(join(WORKSPACE_ROOT, rel)), true, `Missing Sprint 5 artifact ${rel}`);
    }
  });
});
