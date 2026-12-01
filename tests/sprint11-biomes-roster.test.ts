import assert from "node:assert/strict";
import { existsSync } from "node:fs";
import { join } from "node:path";
import { describe, it } from "node:test";
import { loadSpeciesRegistryFromFile } from "../src/domain/RegistryLoader";

const WORKSPACE_ROOT = process.cwd();

describe("Sprint 11: AMBER_CANOPY Biome & 12-Species Expansion", () => {
  it("should register all 12 species across 5 biomes including AMBER_CANOPY and Sprint 11 verifier", () => {
    const registry = loadSpeciesRegistryFromFile(join(WORKSPACE_ROOT, "data", "species_registry.xml"));
    assert.equal(registry.speciesById.size, 12);

    const biomes = new Set(Array.from(registry.speciesById.values()).map((s) => s.biomeId));
    for (const reqBiome of ["SUNLIT_MEADOW", "MOSSY_HOLLOW", "ORCHID_MIST_RIDGE", "LANTERN_MARSH", "AMBER_CANOPY"]) {
      assert.equal(biomes.has(reqBiome as never), true, `Missing species in biome ${reqBiome}`);
    }

    assert.equal(
      existsSync(join(WORKSPACE_ROOT, "godot/scripts/tests/verify_sprint11_biomes_roster.gd")),
      true
    );
  });
});
