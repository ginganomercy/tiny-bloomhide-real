import assert from "node:assert/strict";
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { describe, it } from "node:test";
import { loadSpeciesRegistryFromFile } from "../../src/domain/RegistryLoader";

const WORKSPACE_ROOT = process.cwd();

interface AnatomyHotspot {
  id: string;
  label: string;
  u: number;
  v: number;
  bioFunction: string;
}

interface QuizItem {
  question: string;
  options: string[];
  correctIndex: number;
  explanation: string;
}

interface EducationEntry {
  taxonomy: { className: string; order: string; family: string };
  lifecycleExplanation: string;
  ecologicalRoleSummary: string;
  microclimateReason: string;
  conservationNote: string;
  funFact: string;
  anatomyHotspots: AnatomyHotspot[];
  fieldQuiz: QuizItem[];
}

describe("Sprint 1: Entomology Education Atlas & Godot State Foundation", () => {
  it("should provide scientifically structured entomology facts, valid UV hotspots, and quizzes for every species", () => {
    const registry = loadSpeciesRegistryFromFile(join(WORKSPACE_ROOT, "data", "species_registry.xml"));
    const atlasPath = join(WORKSPACE_ROOT, "data", "entomology_atlas.json");
    assert.equal(existsSync(atlasPath), true, "Missing data/entomology_atlas.json");

    const atlas = JSON.parse(readFileSync(atlasPath, "utf-8")) as {
      speciesEducation: Record<string, EducationEntry>;
    };

    for (const [spId] of registry.speciesById) {
      const edu = atlas.speciesEducation[spId];
      assert.ok(edu, `Missing entomology education entry for ${spId}`);
      assert.ok(edu.taxonomy.order.length > 0 && edu.taxonomy.family.length > 0);
      assert.ok(edu.lifecycleExplanation.length >= 40);
      assert.ok(edu.microclimateReason.length >= 40);
      assert.ok(edu.anatomyHotspots.length >= 3, `Expected >= 3 anatomy hotspots on ${spId}`);

      for (const spot of edu.anatomyHotspots) {
        assert.ok(spot.u >= 0.05 && spot.u <= 0.95, `Hotspot ${spot.id} u out of bounds`);
        assert.ok(spot.v >= 0.05 && spot.v <= 0.95, `Hotspot ${spot.id} v out of bounds`);
        assert.ok(spot.bioFunction.length >= 20);
      }

      assert.ok(edu.fieldQuiz.length >= 2, `Expected >= 2 educational quiz items on ${spId}`);
      for (const q of edu.fieldQuiz) {
        assert.ok(q.options.length >= 3, `Quiz options too few on ${spId}`);
        assert.ok(q.correctIndex >= 0 && q.correctIndex < q.options.length);
        assert.ok(q.explanation.length >= 20);
      }
    }
  });

  it("should compile species_catalog.json with exact XML balanceConstants and sync Godot Sprint 1 service files", () => {
    const registry = loadSpeciesRegistryFromFile(join(WORKSPACE_ROOT, "data", "species_registry.xml"));
    const catalogPath = join(WORKSPACE_ROOT, "godot", "data", "species_catalog.json");
    assert.equal(existsSync(catalogPath), true, "Missing godot/data/species_catalog.json");

    const catalog = JSON.parse(readFileSync(catalogPath, "utf-8")) as {
      balanceConstants: Record<string, number>;
      species: { id: string; education?: EducationEntry }[];
    };

    assert.equal(
      catalog.balanceConstants["MAX_OFFLINE_GROWTH_SEC"],
      registry.balance.MAX_OFFLINE_GROWTH_SEC
    );
    assert.equal(
      catalog.balanceConstants["PITY_HARD_CAP_MYTHIC"],
      registry.balance.PITY_HARD_CAP_MYTHIC
    );
    assert.equal(catalog.species.length, registry.speciesById.size);
    for (const sp of catalog.species) {
      assert.ok(sp.education && sp.education.fieldQuiz.length >= 2, `Catalog species ${sp.id} missing compiled education`);
    }

    for (const reqFile of [
      "godot/data/act1_vertical_slice.json",
      "godot/data/entomology_atlas.json",
      "godot/scripts/services/GameStateService.gd",
      "godot/scripts/tests/unit/test_game_state_service.gd",
    ]) {
      assert.equal(existsSync(join(WORKSPACE_ROOT, reqFile)), true, `Missing Sprint 1 artifact ${reqFile}`);
    }
  });
});
