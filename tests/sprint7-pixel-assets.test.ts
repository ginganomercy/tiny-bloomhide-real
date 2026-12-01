import assert from "node:assert/strict";
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { describe, it } from "node:test";

const WORKSPACE_ROOT = process.cwd();

describe("Sprint 7: Pixel Overworld 32x32 Assets & VALLEY_HUB Map Schema", () => {
  it("should provide generated 32x32 pixel sheets, VALLEY_HUB JSON map, and Sprint 7 verifier", () => {
    for (const rel of [
      "scripts/build_pixel_overworld_assets.py",
      "godot/assets/pixel/overworld_tileset.png",
      "godot/assets/pixel/player_naturalist_sheet.png",
      "godot/assets/pixel/npc_overworld_sheet.png",
      "godot/assets/pixel/wild_critter_bubbles.png",
      "data/overworld_maps.json",
      "godot/data/overworld_maps.json",
      "godot/scripts/tests/verify_sprint7_pixel_assets.gd",
    ]) {
      assert.equal(existsSync(join(WORKSPACE_ROOT, rel)), true, `Missing Sprint 7 artifact ${rel}`);
    }

    const mapData = JSON.parse(readFileSync(join(WORKSPACE_ROOT, "godot/data/overworld_maps.json"), "utf-8")) as {
      tileSizePx: number;
      maps: { VALLEY_HUB?: { widthTiles: number; heightTiles: number; encounterZones: unknown[]; portals: unknown[] } };
    };
    assert.equal(mapData.tileSizePx, 32);
    assert.equal(mapData.maps.VALLEY_HUB?.widthTiles, 40);
    assert.equal(mapData.maps.VALLEY_HUB?.heightTiles, 26);
    assert.equal(mapData.maps.VALLEY_HUB?.encounterZones.length, 5);
    assert.equal(mapData.maps.VALLEY_HUB?.portals.length, 2);
  });
});
