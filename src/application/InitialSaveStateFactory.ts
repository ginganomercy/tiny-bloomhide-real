import { randomUUID } from "node:crypto";
import {
  BiomeId,
  CustomerOrder,
  GameSaveState,
  InsectInstance,
  RarityTier,
  StoryProgressSnapshot,
  TerrariumEnvironment,
} from "../domain/models/GameModels";
import { CURRENT_SAVE_SCHEMA_VERSION } from "../infrastructure/AtomicSaveStore";

export const INITIAL_COINS = 350;
export const STARTER_HYDRATION = 88;
export const STARTER_SATIETY = 86;
export const STARTER_PURITY = 72;
export const STARTER_BREED_COUNT = 3;
export const STARTER_LINEAGE_LABEL = "Warisan Kakek Arlo";

export const DEFAULT_TERRARIUM: TerrariumEnvironment = {
  terrariumId: "CONSERVATORY_MAIN",
  tempC: 25,
  humidityPct: 72,
  capacitySlots: 4,
};

export const DEFAULT_STORY_PROGRESS: StoryProgressSnapshot = {
  currentDay: 1,
  completedChapterIds: [],
  npcTrust: {},
  darmawanResolvedChoice: null,
  darmawanUnlocked: false,
  prologueCompleted: false,
  prologueFocusChoice: "",
  unlockedDiaryIds: ["DIARY_PAGE_1"],
  dialogueChoices: {},
  epilogueUnlocked: false,
  epilogueCompleted: false,
  viewedHeartEvents: [],
  dailyShownNpcs: [],
  dailyChatterIdx: {},
};

export const INITIAL_CONSERVATION_ALIGNMENT = 10;
export const INITIAL_BIOME_VITALITY: Readonly<Record<BiomeId, number>> = {
  SUNLIT_MEADOW: 52,
  MOSSY_HOLLOW: 48,
  ORCHID_MIST_RIDGE: 45,
  LANTERN_MARSH: 35,
  AMBER_CANOPY: 15,
};

const STARTER_BUTTERFLY_SIZE = 1.04;
const STARTER_ORCHID_SIZE = 1.08;
const STARTER_ORCHID_PROGRESS_SEC = 120;

/**
 * Create the Day 1 starter conservatory save state and seed initial regular customer orders.
 *
 * @param ensureOrders Callback generating default customer orders for the fresh state.
 * @returns Fully initialized Day 1 GameSaveState ready for atomic persistence.
 */
export function createInitialSaveState(
  ensureOrders: (state: GameSaveState) => readonly CustomerOrder[]
): GameSaveState {
  const starterButterfly: InsectInstance = {
    instanceId: randomUUID(),
    speciesId: "MDW_01",
    rarity: "COMMON" as RarityTier,
    morphId: "Charcoal Velvet",
    sizeFactor: STARTER_BUTTERFLY_SIZE,
    purityScore: STARTER_PURITY,
    lifecycleStage: "IMAGO",
    stageProgressSec: 0,
    hydration: STARTER_HYDRATION,
    satiety: STARTER_SATIETY,
    isDormant: false,
    dietMorphAccumulation: {},
    breedCountRemaining: STARTER_BREED_COUNT,
    generation: 1,
    lineageLabel: STARTER_LINEAGE_LABEL,
    isWildCaught: false,
  };

  const starterOrchidNymph: InsectInstance = {
    instanceId: randomUUID(),
    speciesId: "ORC_01",
    rarity: "UNCOMMON" as RarityTier,
    morphId: "Sculpted Petal",
    sizeFactor: STARTER_ORCHID_SIZE,
    purityScore: STARTER_PURITY,
    lifecycleStage: "JUVENILE",
    stageProgressSec: STARTER_ORCHID_PROGRESS_SEC,
    hydration: STARTER_HYDRATION,
    satiety: STARTER_SATIETY,
    isDormant: false,
    dietMorphAccumulation: {},
    breedCountRemaining: STARTER_BREED_COUNT,
    generation: 1,
    lineageLabel: STARTER_LINEAGE_LABEL,
    isWildCaught: false,
  };

  const baseState: GameSaveState = {
    schemaVersion: CURRENT_SAVE_SCHEMA_VERSION,
    lastActiveEpochSec: Math.floor(Date.now() / 1000),
    coins: INITIAL_COINS,
    amberGems: 0,
    conservationAlignment: INITIAL_CONSERVATION_ALIGNMENT,
    pityCounters: { rareFailures: 0, epicFailures: 0, mythicFailures: 0 },
    biomeVitality: { ...INITIAL_BIOME_VITALITY },
    insects: [starterButterfly, starterOrchidNymph],
    terrarium: { ...DEFAULT_TERRARIUM },
    adsWatchedToday: 0,
    unlockedDiets: ["STANDARD_NECTAR"],
    discoveredRarityBySpecies: { MDW_01: "COMMON", ORC_01: "UNCOMMON" },
    storyProgress: { ...DEFAULT_STORY_PROGRESS },
  };

  return {
    ...baseState,
    regularOrders: ensureOrders(baseState),
  };
}
