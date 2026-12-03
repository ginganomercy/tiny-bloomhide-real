import { describe, it } from "node:test";
import assert from "node:assert/strict";
import { existsSync, mkdtempSync, readFileSync, rmSync, statSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";
import { loadSpeciesRegistryFromFile } from "../../src/domain/RegistryLoader";
import { loadWingspanRigsFromFile } from "../../src/domain/RigLoader";
import { canBreed, RandomSource, resolveBreedingOffspring } from "../../src/domain/BreedingResolver";
import {
  applyDietFeed,
  applyMistSpray,
  simulateInsectGrowth,
} from "../../src/application/TerrariumSimulationService";
import {
  applyWildCaptureVitality,
  getVitalityDropTable,
  releaseToWild,
} from "../../src/application/ExpeditionService";
import { evaluateOrderSale } from "../../src/application/OrderMatchingService";
import { AtomicSaveStore, CURRENT_SAVE_SCHEMA_VERSION } from "../../src/infrastructure/AtomicSaveStore";
import {
  CustomerOrder,
  GameSaveState,
  InsectInstance,
  PityCounterState,
  TerrariumEnvironment,
} from "../../src/domain/models/GameModels";

const WORKSPACE_ROOT = resolve(__dirname, "../../..");
const REGISTRY_PATH = join(WORKSPACE_ROOT, "data", "species_registry.xml");
const WINGSPAN_RIGS_PATH = join(WORKSPACE_ROOT, "data", "wingspan_rigs.xml");

function makeRng(sequence: readonly number[]): RandomSource {
  let idx = 0;
  return {
    next: (): number => {
      const val = sequence[idx % sequence.length] ?? 0.5;
      idx += 1;
      return val;
    },
  };
}

function makeAdult(overrides: Partial<InsectInstance> = {}): InsectInstance {
  return {
    instanceId: "test-parent-1",
    speciesId: "ORC_01",
    rarity: "COMMON",
    morphId: "Cream Blossom",
    sizeFactor: 1.0,
    purityScore: 80,
    lifecycleStage: "IMAGO",
    stageProgressSec: 0,
    hydration: 85,
    satiety: 85,
    isDormant: false,
    dietMorphAccumulation: {},
    breedCountRemaining: 3,
    generation: 1,
    lineageLabel: "Gen-1 Belalang Anggrek",
    isWildCaught: false,
    ...overrides,
  };
}

describe("RegistryLoader & XML Assets", () => {
  it("should load all 12 registered species and named balance constants from XML", () => {
    const registry = loadSpeciesRegistryFromFile(REGISTRY_PATH);
    assert.equal(registry.schemaVersion, 1);
    assert.equal(registry.speciesById.size, 12);
    assert.equal(registry.balance.PITY_HARD_CAP_MYTHIC, 50);
    assert.equal(registry.balance.DIET_MORPH_MIN_STACKS, 3);

    for (const species of registry.speciesById.values()) {
      assert.ok(species.svgAssetPath !== null, `Missing SvgAsset for ${species.speciesId}`);
      const svgFullPath = join(WORKSPACE_ROOT, species.svgAssetPath);
      const svgContent = readFileSync(svgFullPath, "utf-8");
      assert.ok(svgContent.includes(`id="${species.speciesId}`), `SVG root ID mismatch for ${species.speciesId}`);
      for (const pivot of species.jointPivots) {
        assert.ok(
          svgContent.includes(`id="${pivot.id}"`),
          `SVG ${species.svgAssetPath} missing pivot group #${pivot.id}`
        );
      }
    }
  });

  it("should load all 12 Wingspan XML mesh rigs, 3 NPCs, and stay under 3.5 MB WebP budget", () => {
    const rigs = loadWingspanRigsFromFile(WINGSPAN_RIGS_PATH);
    assert.equal(rigs.schemaVersion, 1);
    assert.equal(rigs.specimens.length, 12);
    assert.equal(rigs.characters.length, 3);
    assert.equal(rigs.constants.MESH_GRID_SUBDIVISIONS, 64);

    let totalAssetBytes = 0;
    for (const specimen of rigs.specimens) {
      const imgPath = join(WORKSPACE_ROOT, specimen.imagePath);
      assert.equal(existsSync(imgPath), true, `Missing specimen image: ${specimen.imagePath}`);
      totalAssetBytes += statSync(imgPath).size;
      assert.ok(specimen.backdrop.biomeId.length > 0, `Missing BiomeBackdrop for ${specimen.id}`);
      assert.ok(specimen.bones.length >= 3, `Expected >=3 bones for ${specimen.id}`);
      for (const bone of specimen.bones) {
        assert.ok(bone.mode === "SOFT" || bone.mode === "RIGID", `Invalid bone mode on ${bone.id}`);
      }
    }

    for (const npc of rigs.characters) {
      const npcPath = join(WORKSPACE_ROOT, npc.imagePath);
      assert.equal(existsSync(npcPath), true, `Missing NPC portrait: ${npc.imagePath}`);
      totalAssetBytes += statSync(npcPath).size;
    }

    const SPRINT_1_MAX_ASSET_BYTES = 3.5 * 1024 * 1024;
    assert.ok(
      totalAssetBytes < SPRINT_1_MAX_ASSET_BYTES,
      `Sprint 1 WebP asset budget exceeded: ${totalAssetBytes} bytes`
    );
  });
});

describe("BreedingResolver & Pity Hard Cap", () => {
  const registry = loadSpeciesRegistryFromFile(REGISTRY_PATH);
  const orchid = registry.speciesById.get("ORC_01")!;
  const env: TerrariumEnvironment = { terrariumId: "T1", tempC: 25, humidityPct: 78, capacitySlots: 4 };

  it("should guarantee MYTHIC on PITY_HARD_CAP_MYTHIC across 10000 simulated rolls", () => {
    let pity: PityCounterState = { rareFailures: 0, epicFailures: 0, mythicFailures: 0 };
    const worstCaseRng: RandomSource = { next: () => 0.9999 };
    let mythicCount = 0;

    for (let i = 0; i < 10000; i++) {
      const pA = makeAdult({ instanceId: `a-${i}` });
      const pB = makeAdult({ instanceId: `b-${i}` });
      const outcome = resolveBreedingOffspring(pA, pB, orchid, env, pity, registry.balance, worstCaseRng);
      assert.ok(
        pity.mythicFailures < registry.balance.PITY_HARD_CAP_MYTHIC,
        "Mythic pity exceeded hard cap"
      );
      if (outcome.offspring.rarity === "MYTHIC") {
        mythicCount += 1;
      }
      pity = outcome.nextPity;
    }

    assert.equal(mythicCount, 200);
  });

  it("should lock diet-influenced color morph when stacks meet threshold", () => {
    const pA = makeAdult({
      instanceId: "a-diet",
      rarity: "RARE",
      dietMorphAccumulation: { SAKURA_PINK: 2 },
    });
    const pB = makeAdult({
      instanceId: "b-diet",
      rarity: "RARE",
      dietMorphAccumulation: { SAKURA_PINK: 1 },
    });
    const outcome = resolveBreedingOffspring(
      pA,
      pB,
      orchid,
      env,
      { rareFailures: 0, epicFailures: 0, mythicFailures: 0 },
      registry.balance,
      makeRng([0.5, 0.5, 0.95])
    );

    assert.equal(outcome.offspring.morphId, "SAKURA_PINK");
    assert.equal(outcome.isTrophySize, true);
  });

  it("should reject breeding when juvenile or dormant", () => {
    const pA = makeAdult({ instanceId: "a", lifecycleStage: "JUVENILE" });
    const pB = makeAdult({ instanceId: "b" });
    assert.equal(canBreed(pA, pB), false);
    assert.equal(canBreed(makeAdult({ instanceId: "a", isDormant: true }), pB), false);
  });
});

describe("TerrariumSimulationService (Metamorphosis & No Permadeath)", () => {
  const registry = loadSpeciesRegistryFromFile(REGISTRY_PATH);
  const butterfly = registry.speciesById.get("MDW_01")!;
  const orchid = registry.speciesById.get("ORC_01")!;
  const env: TerrariumEnvironment = { terrariumId: "T1", tempC: 25, humidityPct: 68, capacitySlots: 4 };

  it("should progress Holometabola through PUPA while Hemimetabola skips PUPA", () => {
    const eggBf = makeAdult({ speciesId: "MDW_01", lifecycleStage: "EGG", hydration: 95, satiety: 95 });
    const midBf = simulateInsectGrowth(eggBf, butterfly, env, 300, registry.balance);
    assert.equal(midBf.lifecycleStage, "PUPA");

    const eggOrchid = makeAdult({ speciesId: "ORC_01", lifecycleStage: "EGG", hydration: 95, satiety: 95 });
    const adultOrchid = simulateInsectGrowth(
      eggOrchid,
      orchid,
      { ...env, humidityPct: 78 },
      400,
      registry.balance
    );
    assert.equal(adultOrchid.lifecycleStage, "IMAGO");
  });

  it("should enter DORMANT safely without death and wake on mist + feed", () => {
    const dryEgg = makeAdult({ speciesId: "ORC_01", lifecycleStage: "EGG", hydration: 2, satiety: 90 });
    const afterOffline = simulateInsectGrowth(dryEgg, orchid, env, 3600, registry.balance);
    assert.equal(afterOffline.hydration, 0);
    assert.equal(afterOffline.isDormant, true);

    const misted = applyMistSpray(afterOffline, 40);
    assert.equal(misted.isDormant, false);

    const fedJuv = applyDietFeed(
      makeAdult({ lifecycleStage: "JUVENILE", satiety: 50 }),
      20,
      "SAKURA_PINK"
    );
    assert.equal(fedJuv.dietMorphAccumulation["SAKURA_PINK"], 1);
  });
});

describe("ExpeditionService & OrderMatchingService", () => {
  const registry = loadSpeciesRegistryFromFile(REGISTRY_PATH);
  const orchid = registry.speciesById.get("ORC_01")!;

  it("should adjust BiomeVitality on capture/release and unlock Flourishing drop table", () => {
    const afterCapture = applyWildCaptureVitality(1, registry.balance);
    assert.equal(afterCapture, 0);
    assert.equal(getVitalityDropTable(afterCapture).tier, "DEPLETED");

    const releaseRes = releaseToWild(
      65,
      makeAdult({ rarity: "MYTHIC" }),
      registry.balance
    );
    assert.equal(releaseRes.nextVitality, 85);
    assert.equal(releaseRes.isBiomeRestored, true);
    assert.equal(getVitalityDropTable(releaseRes.nextVitality).tier, "FLOURISHING");
  });

  it("should evaluate tag-based orders and Tuan Darmawan moral trade-off accurately", () => {
    const tagOrder: CustomerOrder = {
      orderId: "ord-1",
      customerName: "Bu Sekar",
      isNarrativeVip: true,
      isDarmawanOffer: false,
      requiredTags: ["PREDATOR"],
      minRarity: "RARE",
      exactSpeciesId: null,
    };
    const rareOrchid = makeAdult({ rarity: "RARE", sizeFactor: 1.0, purityScore: 100 });
    const evalTag = evaluateOrderSale(tagOrder, rareOrchid, orchid);
    assert.equal(evalTag.isEligible, true);
    assert.equal(evalTag.conservationAlignmentDelta, 5);

    const darmawanOrder: CustomerOrder = {
      orderId: "ord-2",
      customerName: "Tuan Darmawan",
      isNarrativeVip: true,
      isDarmawanOffer: true,
      requiredTags: [],
      minRarity: "MYTHIC",
      exactSpeciesId: "ORC_01",
    };
    const mythicOrchid = makeAdult({ rarity: "MYTHIC", sizeFactor: 1.0, purityScore: 0 });
    const evalDarmawan = evaluateOrderSale(darmawanOrder, mythicOrchid, orchid);
    assert.equal(evalDarmawan.isEligible, true);
    assert.equal(evalDarmawan.amberGemsEarned, 5);
    assert.equal(evalDarmawan.conservationAlignmentDelta, -15);
  });
});

describe("AtomicSaveStore", () => {
  it("should write atomically and recover from backup when primary save is corrupted", () => {
    const tempDir = mkdtempSync(join(tmpdir(), "amber-save-"));
    try {
      const savePath = join(tempDir, "save.json");
      const store = new AtomicSaveStore(savePath);
      const initialSave: GameSaveState = {
        schemaVersion: CURRENT_SAVE_SCHEMA_VERSION,
        lastActiveEpochSec: 1700000000,
        coins: 500,
        amberGems: 2,
        conservationAlignment: 10,
        pityCounters: { rareFailures: 1, epicFailures: 2, mythicFailures: 3 },
        biomeVitality: {
          SUNLIT_MEADOW: 75,
          MOSSY_HOLLOW: 60,
          ORCHID_MIST_RIDGE: 50,
          LANTERN_MARSH: 40,
          AMBER_CANOPY: 20,
        },
        insects: [makeAdult()],
      };

      store.writeSave(initialSave);
      store.writeSave({ ...initialSave, coins: 950 });

      // Simulate corrupted primary save file
      writeFileSync(savePath, "{BROKEN_JSON", "utf-8");
      const recovered = store.readSave();
      assert.ok(recovered !== null);
      assert.equal(recovered.coins, 500);
    } finally {
      rmSync(tempDir, { recursive: true, force: true });
    }
  });
});
