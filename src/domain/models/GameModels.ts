/**
 * Core domain models, value objects, and persisted save contracts for Tiny Bloomhide.
 */

/** Rarity classification governing drop weight, pricing multiplier, and morph styling. */
export type RarityTier = "COMMON" | "UNCOMMON" | "RARE" | "EPIC" | "MYTHIC";

/** Developmental pathway determining whether an insect transitions through a PUPA stage. */
export type MetamorphosisType = "HOLOMETABOLA" | "HEMIMETABOLA";

/** Discrete biological maturity stage within an insect instance's life cycle. */
export type LifecycleStage = "EGG" | "JUVENILE" | "PUPA" | "IMAGO" | "ELDER";

/** Ecological trait tags used for order matching, habitat synergy, and encyclopedia filtering. */
export type EcologyTag =
  | "POLLINATOR"
  | "DECOMPOSER"
  | "PREDATOR"
  | "CAMOUFLAGE"
  | "BIOLUMINESCENT"
  | "ACOUSTIC"
  | "AQUATIC_EDGE"
  | "FOLIAGE"
  | "DIURNAL"
  | "NOCTURNAL"
  | "SHADE"
  | "INDICATOR";

/** Explorable ecosystem identifiers across Lembah Kabut and nearby habitats. */
export type BiomeId =
  | "SUNLIT_MEADOW"
  | "MOSSY_HOLLOW"
  | "ORCHID_MIST_RIDGE"
  | "LANTERN_MARSH"
  | "AMBER_CANOPY";

/** Atmospheric weather state affecting encounter ambiance and hydration decay. */
export type WeatherType = "CLEAR" | "MISTY" | "RAINY";

/** Circadian phase governing lighting tints and nocturnal species spawns. */
export type TimeOfDay = "DAY" | "DUSK" | "NIGHT";

/** Global tuning thresholds loaded from data/species_registry.xml. */
export interface BalanceConstants {
  readonly MAX_OFFLINE_GROWTH_SEC: number;
  readonly CARE_SPEED_MULTIPLIER: number;
  readonly ENV_PENALTY_FACTOR: number;
  readonly VITALITY_MIN: number;
  readonly VITALITY_MAX: number;
  readonly VITALITY_CAPTURE_COST: number;
  readonly VITALITY_THRESHOLD_RESTORED: number;
  readonly PURITY_HIGH_THRESHOLD: number;
  readonly TROPHY_SIZE_THRESHOLD: number;
  readonly DIET_MORPH_MIN_STACKS: number;
  readonly PITY_THRESHOLD_RARE: number;
  readonly PITY_THRESHOLD_EPIC: number;
  readonly PITY_THRESHOLD_MYTHIC: number;
  readonly PITY_HARD_CAP_MYTHIC: number;
  readonly AD_SKIP_DAILY_CAP: number;
  readonly REGULER_CUSTOMER_INTERVAL_SEC: number;
}

/** Normalized anatomical anchor point for procedural wing/limb rigging. */
export interface JointPivotSpec {
  readonly id: string;
  readonly x: number;
  readonly y: number;
  readonly anim: string;
  readonly note: string;
}

/** Palette and iridescence configuration for a rarity color morph of a species. */
export interface MorphVariantSpec {
  readonly rarity: RarityTier;
  readonly label: string;
  readonly primaryHex: string;
  readonly accentHex: string;
  readonly spotHex: string;
  readonly secondaryPrimaryHex: string | null;
  readonly iridescent: boolean;
}

/** Immutable biological, economic, and rigging blueprint for a registered insect species. */
export interface SpeciesDefinition {
  readonly speciesId: string;
  readonly biomeId: BiomeId;
  readonly commonName: string;
  readonly scientificName: string;
  readonly metamorphosisType: MetamorphosisType;
  readonly basePriceCoins: number;
  readonly isIndicatorSpecies: boolean;
  readonly svgAssetPath: string | null;
  readonly idealTempRangeC: readonly [number, number];
  readonly idealHumidityRangePct: readonly [number, number];
  readonly growthSeconds: {
    readonly egg: number;
    readonly juvenile: number;
    readonly pupa: number;
  };
  readonly preferredDiets: readonly string[];
  readonly ecologyTags: readonly EcologyTag[];
  readonly jointPivots: readonly JointPivotSpec[];
  readonly morphs: Readonly<Partial<Record<RarityTier, MorphVariantSpec>>>;
}

/** Mutable runtime specimen owned by the player inside the conservatory or breeding lab. */
export interface InsectInstance {
  readonly instanceId: string;
  readonly speciesId: string;
  readonly rarity: RarityTier;
  readonly morphId: string;
  readonly sizeFactor: number;
  readonly purityScore: number;
  readonly lifecycleStage: LifecycleStage;
  readonly stageProgressSec: number;
  readonly hydration: number;
  readonly satiety: number;
  readonly isDormant: boolean;
  readonly dietMorphAccumulation: Readonly<Record<string, number>>;
  readonly breedCountRemaining: number;
  readonly generation: number;
  readonly lineageLabel: string;
  readonly isWildCaught: boolean;
}

/** Micro-climate conditions and specimen slot cap for the player's active terrarium. */
export interface TerrariumEnvironment {
  readonly terrariumId: string;
  readonly tempC: number;
  readonly humidityPct: number;
  readonly capacitySlots: number;
}

/** Sequential failed-breed counters driving deterministic rarity pity guarantees. */
export interface PityCounterState {
  readonly rareFailures: number;
  readonly epicFailures: number;
  readonly mythicFailures: number;
}

/** Snapshot of ecological health score for a single biome. */
export interface BiomeVitalityState {
  readonly biomeId: BiomeId;
  readonly vitalityScore: number;
}

/** Commissioned buyer request specifying tag, rarity, or species criteria and moral flags. */
export interface CustomerOrder {
  readonly orderId: string;
  readonly customerName: string;
  readonly isNarrativeVip: boolean;
  readonly isDarmawanOffer: boolean;
  readonly requiredTags: readonly EcologyTag[];
  readonly minRarity: RarityTier;
  readonly exactSpeciesId: string | null;
}

/** Persisted narrative progression, NPC trust scores, diary unlocks, and moral choice resolution. */
export interface StoryProgressSnapshot {
  readonly currentDay: number;
  readonly completedChapterIds: readonly string[];
  readonly npcTrust: Readonly<Record<string, number>>;
  readonly darmawanResolvedChoice: "ACCEPTED" | "REJECTED" | null;
  readonly darmawanUnlocked: boolean;
  readonly prologueCompleted?: boolean;
  readonly prologueFocusChoice?: string;
  readonly unlockedDiaryIds?: readonly string[];
  readonly dialogueChoices?: Readonly<Record<string, string>>;
  readonly epilogueUnlocked?: boolean;
  readonly epilogueCompleted?: boolean;
  readonly viewedHeartEvents?: readonly string[];
  readonly dailyShownNpcs?: readonly string[];
  readonly dailyChatterIdx?: Readonly<Record<string, number>>;
}

/** Root JSON-serializable save payload persisted atomically between sessions. */
export interface GameSaveState {
  readonly schemaVersion: number;
  readonly lastActiveEpochSec: number;
  readonly coins: number;
  readonly amberGems: number;
  readonly conservationAlignment: number;
  readonly pityCounters: PityCounterState;
  readonly biomeVitality: Readonly<Record<BiomeId, number>>;
  readonly insects: readonly InsectInstance[];
  readonly terrarium?: TerrariumEnvironment;
  readonly adsWatchedToday?: number;
  readonly unlockedDiets?: readonly string[];
  readonly regularOrders?: readonly CustomerOrder[];
  readonly discoveredRarityBySpecies?: Readonly<Record<string, RarityTier>>;
  readonly storyProgress?: StoryProgressSnapshot;
}
