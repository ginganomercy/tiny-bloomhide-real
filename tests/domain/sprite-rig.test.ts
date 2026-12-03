import { describe, it } from "node:test";
import assert from "node:assert/strict";
import { existsSync, readFileSync, statSync } from "node:fs";
import { join, resolve } from "node:path";
import { loadWingspanRigsFromFile } from "../../src/domain/RigLoader";
import { loadSpeciesRegistryFromFile } from "../../src/domain/RegistryLoader";
import { GameServerFacade } from "../../src/application/GameServerFacade";

const WORKSPACE_ROOT = resolve(__dirname, "../../..");

interface SpriteManifestJson {
  readonly schemaVersion: number;
  readonly maxTerrariumDimensionPx: number;
  readonly totalPoseWebpBytes: number;
  readonly maxBundleBytes: number;
  readonly sharedStages: Record<string, string>;
  readonly speciesSprites: Record<
    string,
    {
      readonly behavior: string;
      readonly hostPlant: string;
      readonly stages: Record<string, string>;
      readonly defaultPose: string;
      readonly imagoPoses: Record<string, string>;
    }
  >;
}

describe("Option C Multi-Pose Sprites & Hierarchical Rig Integrity", () => {
  it("should validate hierarchical bone parentId graph and named constants in wingspan_rigs.xml", () => {
    const rigs = loadWingspanRigsFromFile(join(WORKSPACE_ROOT, "data", "wingspan_rigs.xml"));
    assert.equal(rigs.constants.MAX_RIG_BONES, 6);
    assert.equal(rigs.constants.POSE_BLEND_MS, 220);

    for (const sp of rigs.specimens) {
      assert.ok(sp.bones.length <= rigs.constants.MAX_RIG_BONES, `${sp.id} exceeds MAX_RIG_BONES`);
      const hasLinkedChild = sp.bones.some((b) => b.parentId !== null);
      assert.ok(hasLinkedChild, `Expected hierarchical parentId link on ${sp.id}`);
    }
  });

  it("should provide clean Wingpsan manifest poses, shared eggs, and stay under 3.0 MB WebP budget", () => {
    const manifestPath = join(WORKSPACE_ROOT, "assets", "sprites", "manifest.json");
    assert.equal(existsSync(manifestPath), true, "Missing assets/sprites/manifest.json");

    const manifest = JSON.parse(readFileSync(manifestPath, "utf-8")) as SpriteManifestJson;
    const registry = loadSpeciesRegistryFromFile(join(WORKSPACE_ROOT, "data", "species_registry.xml"));

    assert.equal(manifest.maxTerrariumDimensionPx, 640);
    assert.ok(Object.keys(manifest.sharedStages).length >= 7, "Expected clean egg + juvenile + pupa shared stage sprites");
    assert.ok(manifest.sharedStages["egg_lepidoptera"]);
    assert.ok(manifest.sharedStages["egg_beetle_cluster"]);
    assert.ok(manifest.sharedStages["stage_caterpillar"]);
    assert.ok(manifest.sharedStages["stage_mantis_nymph"]);
    assert.ok(manifest.sharedStages["stage_chrysalis"]);

    // Verify no programmatic rough placeholder blobs remain in shared stages
    assert.equal(existsSync(join(WORKSPACE_ROOT, "assets/sprites/shared/nymph_orchid_mantis.webp")), false);
    assert.equal(existsSync(join(WORKSPACE_ROOT, "assets/sprites/shared/larva_swallowtail.webp")), false);

    const uniqueFiles = new Set<string>();
    let totalAdultPoses = 0;

    for (const species of registry.speciesById.values()) {
      const entry = manifest.speciesSprites[species.speciesId];
      assert.ok(entry !== undefined, `Manifest missing species ${species.speciesId}`);
      if (entry.hostPlant) {
        assert.equal(existsSync(join(WORKSPACE_ROOT, entry.hostPlant)), true, `Missing host file ${entry.hostPlant}`);
        uniqueFiles.add(entry.hostPlant);
      }

      assert.ok(entry.stages["EGG"], `Missing EGG stage sprite for ${species.speciesId}`);
      for (const stPath of Object.values(entry.stages)) {
        assert.equal(existsSync(join(WORKSPACE_ROOT, stPath)), true, `Missing stage file ${stPath}`);
        uniqueFiles.add(stPath);
      }

      const poseKeys = Object.keys(entry.imagoPoses);
      assert.ok(poseKeys.length >= 1, `Expected >= 1 verified adult pose for ${species.speciesId}`);
      assert.ok(entry.imagoPoses[entry.defaultPose], `Invalid defaultPose '${entry.defaultPose}' on ${species.speciesId}`);
      totalAdultPoses += poseKeys.length;

      for (const posePath of Object.values(entry.imagoPoses)) {
        assert.equal(existsSync(join(WORKSPACE_ROOT, posePath)), true, `Missing pose file ${posePath}`);
        uniqueFiles.add(posePath);
      }
    }

    assert.ok(totalAdultPoses >= 10, `Expected >= 10 verified adult sprites across 6 species, got ${totalAdultPoses}`);
    assert.ok(Object.keys(manifest.speciesSprites["MDW_01"]!.imagoPoses).length >= 3);
    assert.ok(Object.keys(manifest.speciesSprites["ORC_01"]!.imagoPoses).length >= 3);

    let actualBytes = 0;
    for (const rel of uniqueFiles) {
      actualBytes += statSync(join(WORKSPACE_ROOT, rel)).size;
    }
    const MAX_OPTION_C_BUNDLE_BYTES = 3.0 * 1024 * 1024;
    assert.ok(
      actualBytes < MAX_OPTION_C_BUNDLE_BYTES,
      `Multi-pose WebP bundle (${actualBytes} bytes) exceeded 3.0 MB budget`
    );
  });

  it("should validate terrarium_habitat.json splines, foot anchors, facade exposure, and Godot 4 scaffold", () => {
    const habitatPath = join(WORKSPACE_ROOT, "data", "terrarium_habitat.json");
    assert.equal(existsSync(habitatPath), true, "Missing data/terrarium_habitat.json");

    const habitat = JSON.parse(readFileSync(habitatPath, "utf-8")) as {
      horizonY: number;
      defaultFootAnchorV: number;
      walkableSplines: Record<string, { species: string[]; points: [number, number][] }>;
      airPerches: { id: string; x: number; y: number }[];
    };

    assert.ok(habitat.horizonY <= 0.60, "Terrarium horizonY must provide broad 2.5D terrain depth");
    assert.ok(habitat.defaultFootAnchorV >= 0.75 && habitat.defaultFootAnchorV <= 0.95);
    assert.ok(habitat.walkableSplines["BRANCH_ORCHID_PERCH"]?.species.includes("ORC_01"));

    for (const [key, spline] of Object.entries(habitat.walkableSplines)) {
      assert.ok(spline.points.length >= 2, `Spline ${key} needs >= 2 control points`);
      for (const [x, y] of spline.points) {
        assert.ok(x >= 0 && x <= 1 && y >= 0 && y <= 1, `Spline point out of bounds on ${key}`);
      }
    }

    assert.ok(habitat.airPerches.length >= 3, "Expected >= 3 airborne flower/branch perches");

    // Verify Godot 4 starter & biomechanical animation rig files exist
    for (const gFile of [
      "godot/project.godot",
      "godot/shaders/wingspan_rarity.gdshader",
      "godot/shaders/wingspan_creature_rig.gdshader",
      "godot/scripts/scenes/terrarium/TerrariumSceneController.gd",
      "godot/scripts/entities/InsectCreature2D.gd",
      "godot/scripts/scenes/catalog/CollectionCatalogController.gd",
      "godot/scenes/screens/TerrariumMain.tscn",
      "godot/scenes/screens/CollectionCatalog.tscn",
      "godot/data/terrarium_habitat.json",
      "godot/data/species_catalog.json",
      "godot/assets/sprites/manifest.json",
    ]) {
      assert.equal(existsSync(join(WORKSPACE_ROOT, gFile)), true, `Missing Godot file ${gFile}`);
    }

    const facade = new GameServerFacade(WORKSPACE_ROOT);
    const visualCatalog = facade.getVisualCatalog();
    assert.ok(visualCatalog.habitatLayout !== null, "GameServerFacade should expose habitatLayout");
  });
});
