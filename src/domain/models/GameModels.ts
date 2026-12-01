export type RarityTier = "COMMON" | "UNCOMMON" | "RARE" | "EPIC" | "MYTHIC";

export type MetamorphosisType = "HOLOMETABOLA" | "HEMIMETABOLA";

export type LifecycleStage = "EGG" | "JUVENILE" | "PUPA" | "IMAGO" | "ELDER";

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

export type BiomeId =
  | "SUNLIT_MEADOW"
  | "MOSSY_HOLLOW"
  | "ORCHID_MIST_RIDGE"
  | "LANTERN_MARSH"
  | "AMBER_CANOPY";

export type WeatherType = "CLEAR" | "MISTY" | "RAINY";
export type TimeOfDay = "DAY" | "DUSK" | "NIGHT";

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

export interface JointPivotSpec {
  readonly id: string;
  readonly x: number;
  readonly y: number;
  readonly anim: string;
  readonly note: string;
}

export interface MorphVariantSpec {
  readonly rarity: RarityTier;
  readonly label: string;
  readonly primaryHex: string;
  readonly accentHex: string;
  readonly spotHex: string;
  readonly secondaryPrimaryHex: string | null;
  readonly iridescent: boolean;
}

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

export interface TerrariumEnvironment {
  readonly terrariumId: string;
  readonly tempC: number;
  readonly humidityPct: number;
  readonly capacitySlots: number;
}

export interface PityCounterState {
  readonly rareFailures: number;
  readonly epicFailures: number;
  readonly mythicFailures: number;
}

export interface BiomeVitalityState {
  readonly biomeId: BiomeId;
  readonly vitalityScore: number;
}

export interface CustomerOrder {
  readonly orderId: string;
  readonly customerName: string;
  readonly isNarrativeVip: boolean;
  readonly isDarmawanOffer: boolean;
  readonly requiredTags: readonly EcologyTag[];
  readonly minRarity: RarityTier;
  readonly exactSpeciesId: string | null;
}

export interface StoryProgressSnapshot {
  readonly currentDay: number;
  readonly completedChapterIds: readonly string[];
  readonly npcTrust: Readonly<Record<string, number>>;
  readonly darmawanResolvedChoice: "ACCEPTED" | "REJECTED" | null;
  readonly darmawanUnlocked: boolean;
}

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
