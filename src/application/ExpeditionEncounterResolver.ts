import { randomUUID } from "node:crypto";
import {
  BalanceConstants,
  BiomeId,
  EcologyTag,
  GameSaveState,
  InsectInstance,
  RarityTier,
  SpeciesDefinition,
} from "../domain/models/GameModels";
import { RandomSource } from "../domain/BreedingResolver";
import {
  applyWildCaptureVitality,
  getVitalityDropTable,
  releaseToWild,
} from "./ExpeditionService";
import { DEFAULT_TERRARIUM } from "./InitialSaveStateFactory";
import { SessionActionResult } from "./TerrariumSessionController";

const EXPEDITION_BAIT_COST = 40;
const WILD_PURITY_BASE = 52;
const WILD_PURITY_SPAN = 28;
const WILD_SIZE_BASE = 0.9;
const WILD_SIZE_SPAN = 0.3;
const WILD_BREED_COUNT = 2;
const WILD_STAT_INITIAL = 82;
const DEFAULT_BIOME_VITALITY = 50;
const PREFERRED_TAG_WEIGHT = 3;
const BASE_SPECIES_WEIGHT = 1;
const RARITY_ROLL_PERCENT_SCALE = 100;
const WILD_RELEASE_ALIGNMENT_BONUS = 3;

const RARITY_ORDER: readonly RarityTier[] = ["COMMON", "UNCOMMON", "RARE", "EPIC", "MYTHIC"];

/**
 * Promote discovered rarity for a species in the player's encyclopedia atlas if higher.
 *
 * @param prev Existing highest discovered rarities keyed by speciesId.
 * @param speciesId Species identifier that was captured, released, or traded.
 * @param rarity Newly observed rarity tier.
 * @returns Updated immutable atlas rarity map.
 */
export function updateAtlasDiscovery(
  prev: Readonly<Record<string, RarityTier>> | undefined,
  speciesId: string,
  rarity: RarityTier
): Readonly<Record<string, RarityTier>> {
  const current = prev ?? {};
  const existing = current[speciesId];
  if (existing === undefined || RARITY_ORDER.indexOf(rarity) > RARITY_ORDER.indexOf(existing)) {
    return { ...current, [speciesId]: rarity };
  }
  return current;
}

/**
 * Sample a wild rarity tier weighted by current biome ecological vitality.
 *
 * @param vitalityScore Biome vitality percentage in [0, 100].
 * @param rng Deterministic or system random source.
 * @returns Rolled RarityTier.
 */
export function rollWildRarity(vitalityScore: number, rng: RandomSource): RarityTier {
  const table = getVitalityDropTable(vitalityScore).weights;
  const roll = rng.next() * RARITY_ROLL_PERCENT_SCALE;
  let acc = 0;

  for (const tier of RARITY_ORDER) {
    acc += table[tier];
    if (roll <= acc) {
      return tier;
    }
  }
  return "COMMON";
}

/**
 * Resolves field expedition captures and conservation wild releases against biome vitality.
 */
export class ExpeditionEncounterResolver {
  private readonly speciesById: ReadonlyMap<string, SpeciesDefinition>;
  private readonly balance: BalanceConstants;
  private readonly rng: RandomSource;

  /**
   * @param speciesById Loaded species definition catalog.
   * @param balance Named balance constants.
   * @param rng Random source for weighted encounters and specimen stats.
   */
  public constructor(
    speciesById: ReadonlyMap<string, SpeciesDefinition>,
    balance: BalanceConstants,
    rng: RandomSource
  ) {
    this.speciesById = speciesById;
    this.balance = balance;
    this.rng = rng;
  }

  /**
   * Execute a biome field expedition, deduct bait cost, and capture a wild juvenile specimen.
   *
   * @param state Current persisted save state.
   * @param biomeId Target biome identifier.
   * @param preferredTag Optional ecological bait preference weighting spawns.
   * @returns Next save state with new specimen and action summary message.
   * @throws Error When terrarium slots are full, coins are insufficient, or biome has no species.
   */
  public runExpedition(
    state: GameSaveState,
    biomeId: BiomeId,
    preferredTag: EcologyTag | null
  ): SessionActionResult {
    const capacity = state.terrarium?.capacitySlots ?? DEFAULT_TERRARIUM.capacitySlots;
    if (state.insects.length >= capacity) {
      throw new Error(`Terarium penuh (${state.insects.length}/${capacity}). Kosongkan 1 slot sebelum ekspedisi.`);
    }
    if (state.coins < EXPEDITION_BAIT_COST) {
      throw new Error(`Koin tidak cukup untuk umpan ekspedisi (butuh ${EXPEDITION_BAIT_COST} Koin).`);
    }

    const candidates = Array.from(this.speciesById.values()).filter((s) => s.biomeId === biomeId);
    if (candidates.length === 0) {
      throw new Error(`Belum ada spesies terdaftar untuk bioma ${biomeId}.`);
    }

    const currentVitality = state.biomeVitality[biomeId] ?? DEFAULT_BIOME_VITALITY;
    const chosen = this.pickWeightedSpecies(candidates, currentVitality, preferredTag);
    const rolledRarity = rollWildRarity(currentVitality, this.rng);
    const newSpecimen = this.buildWildSpecimen(chosen, biomeId, rolledRarity);

    const nextVitality = applyWildCaptureVitality(currentVitality, this.balance);
    return {
      nextState: {
        ...state,
        coins: state.coins - EXPEDITION_BAIT_COST,
        biomeVitality: { ...state.biomeVitality, [biomeId]: nextVitality },
        insects: [...state.insects, newSpecimen],
        discoveredRarityBySpecies: updateAtlasDiscovery(
          state.discoveredRarityBySpecies,
          chosen.speciesId,
          rolledRarity
        ),
      },
      message: `Menangkap ${chosen.commonName} [${rolledRarity}] di ${biomeId}! (Vitality bioma -> ${nextVitality}%)`,
    };
  }

  /**
   * Release an adult IMAGO specimen back into its native biome to restore ecological vitality.
   *
   * @param state Current persisted save state.
   * @param instanceId Target insect instance identifier.
   * @returns Next save state with updated vitality/alignment and status message.
   * @throws Error When specimen is missing, not yet adult (IMAGO), or species definition is missing.
   */
  public releaseToWild(state: GameSaveState, instanceId: string): SessionActionResult {
    const target = state.insects.find((i) => i.instanceId === instanceId);
    if (target === undefined) {
      throw new Error(`Spesimen ${instanceId} tidak ditemukan.`);
    }
    if (target.lifecycleStage !== "IMAGO") {
      throw new Error("Rawat hingga fase dewasa (Imago) sebelum dilepasliarkan agar mampu bertahan di alam.");
    }

    const species = this.speciesById.get(target.speciesId);
    if (species === undefined) {
      throw new Error(`Species ${target.speciesId} tidak terdaftar.`);
    }

    const currVitality = state.biomeVitality[species.biomeId] ?? DEFAULT_BIOME_VITALITY;
    const releaseRes = releaseToWild(currVitality, target, this.balance);

    return {
      nextState: {
        ...state,
        conservationAlignment: state.conservationAlignment + WILD_RELEASE_ALIGNMENT_BONUS,
        biomeVitality: { ...state.biomeVitality, [species.biomeId]: releaseRes.nextVitality },
        insects: state.insects.filter((i) => i.instanceId !== instanceId),
        discoveredRarityBySpecies: updateAtlasDiscovery(
          state.discoveredRarityBySpecies,
          species.speciesId,
          target.rarity
        ),
      },
      message: releaseRes.isBiomeRestored
        ? `${species.commonName} dilepasliarkan! Bioma ${species.biomeId} kini PULIH (${releaseRes.nextVitality}%)!`
        : `${species.commonName} dilepasliarkan (+Vitality ${species.biomeId} -> ${releaseRes.nextVitality}%).`,
    };
  }

  private pickWeightedSpecies(
    candidates: readonly SpeciesDefinition[],
    currentVitality: number,
    preferredTag: EcologyTag | null
  ): SpeciesDefinition {
    const weighted: SpeciesDefinition[] = [];
    for (const sp of candidates) {
      if (
        sp.isIndicatorSpecies &&
        currentVitality < this.balance.VITALITY_THRESHOLD_RESTORED &&
        candidates.length > 1
      ) {
        weighted.push(sp);
        continue;
      }
      const weight =
        preferredTag !== null && sp.ecologyTags.includes(preferredTag)
          ? PREFERRED_TAG_WEIGHT
          : BASE_SPECIES_WEIGHT;
      for (let k = 0; k < weight; k++) {
        weighted.push(sp);
      }
    }
    return weighted[Math.floor(this.rng.next() * weighted.length)] ?? candidates[0]!;
  }

  private buildWildSpecimen(
    chosen: SpeciesDefinition,
    biomeId: BiomeId,
    rolledRarity: RarityTier
  ): InsectInstance {
    const morphSpec = chosen.morphs[rolledRarity];
    return {
      instanceId: randomUUID(),
      speciesId: chosen.speciesId,
      rarity: rolledRarity,
      morphId: morphSpec?.label ?? `${rolledRarity}_WILD`,
      sizeFactor: Number((WILD_SIZE_BASE + this.rng.next() * WILD_SIZE_SPAN).toFixed(2)),
      purityScore: Math.round(WILD_PURITY_BASE + this.rng.next() * WILD_PURITY_SPAN),
      lifecycleStage: "JUVENILE",
      stageProgressSec: 0,
      hydration: WILD_STAT_INITIAL,
      satiety: WILD_STAT_INITIAL,
      isDormant: false,
      dietMorphAccumulation: {},
      breedCountRemaining: WILD_BREED_COUNT,
      generation: 1,
      lineageLabel: `Liar · ${biomeId}`,
      isWildCaught: true,
    };
  }
}
