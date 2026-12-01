import { randomUUID } from "node:crypto";
import {
  BalanceConstants,
  InsectInstance,
  PityCounterState,
  RarityTier,
  SpeciesDefinition,
  TerrariumEnvironment,
} from "./models/GameModels";

export interface RandomSource {
  next(): number;
}

export const SYSTEM_RANDOM: RandomSource = {
  next: (): number => Math.random(),
};

const RARITY_ORDER: readonly RarityTier[] = ["COMMON", "UNCOMMON", "RARE", "EPIC", "MYTHIC"];
const BASE_UPGRADE_CHANCE = 0.14;
const HIGH_PURITY_UPGRADE_BONUS = 0.08;
const IDEAL_ENV_UPGRADE_BONUS = 0.05;
const MIN_PURITY = 10;
const MAX_PURITY = 100;
const PURITY_JITTER_SPAN = 14;
const MIN_SIZE_FACTOR = 0.85;
const SIZE_FACTOR_SPAN = 0.45;
const DEFAULT_BREED_COUNT = 3;
const INITIAL_CARE_STAT = 85;

export interface BreedingOutcome {
  readonly offspring: InsectInstance;
  readonly updatedParentA: InsectInstance;
  readonly updatedParentB: InsectInstance;
  readonly nextPity: PityCounterState;
  readonly isTrophySize: boolean;
}

function clamp(val: number, min: number, max: number): number {
  return Math.max(min, Math.min(max, val));
}

function rarityIndex(rarity: RarityTier): number {
  return RARITY_ORDER.indexOf(rarity);
}

function isIdealEnvironment(species: SpeciesDefinition, env: TerrariumEnvironment): boolean {
  const [tMin, tMax] = species.idealTempRangeC;
  const [hMin, hMax] = species.idealHumidityRangePct;
  return env.tempC >= tMin && env.tempC <= tMax && env.humidityPct >= hMin && env.humidityPct <= hMax;
}

/**
 * Resolve dominant diet-driven morph ID if stacked above configured threshold.
 */
function resolveMorphId(
  rarity: RarityTier,
  parentA: InsectInstance,
  parentB: InsectInstance,
  species: SpeciesDefinition,
  balance: BalanceConstants
): string {
  const morphSpec = species.morphs[rarity];
  if (rarity === "COMMON" || rarity === "UNCOMMON") {
    return morphSpec?.label ?? `${rarity}_DEFAULT`;
  }

  let bestTag: string | null = null;
  let bestCount = 0;
  const combinedCounts = new Map<string, number>();

  for (const source of [parentA.dietMorphAccumulation, parentB.dietMorphAccumulation]) {
    for (const [tag, count] of Object.entries(source)) {
      combinedCounts.set(tag, (combinedCounts.get(tag) ?? 0) + count);
    }
  }

  for (const [tag, count] of combinedCounts.entries()) {
    if (count >= balance.DIET_MORPH_MIN_STACKS && count > bestCount) {
      bestTag = tag;
      bestCount = count;
    }
  }

  if (bestTag !== null) {
    return bestTag;
  }
  return morphSpec?.label ?? `${rarity}_MORPH`;
}

/**
 * Validate whether two insect instances are eligible to breed together.
 */
export function canBreed(parentA: InsectInstance, parentB: InsectInstance): boolean {
  if (parentA.instanceId === parentB.instanceId) return false;
  if (parentA.speciesId !== parentB.speciesId) return false;
  if (parentA.lifecycleStage !== "IMAGO" || parentB.lifecycleStage !== "IMAGO") return false;
  if (parentA.breedCountRemaining <= 0 || parentB.breedCountRemaining <= 0) return false;
  return !parentA.isDormant && !parentB.isDormant;
}

/**
 * Resolve breeding genetics, Rarity inheritance, Diet-Morph lock, and Pity Counter progression.
 *
 * @throws Error When parents fail compatibility checks.
 */
export function resolveBreedingOffspring(
  parentA: InsectInstance,
  parentB: InsectInstance,
  species: SpeciesDefinition,
  env: TerrariumEnvironment,
  pityState: PityCounterState,
  balance: BalanceConstants,
  rng: RandomSource = SYSTEM_RANDOM
): BreedingOutcome {
  if (!canBreed(parentA, parentB)) {
    throw new Error(`Parents ${parentA.instanceId} and ${parentB.instanceId} are ineligible to breed`);
  }

  const avgIndex = (rarityIndex(parentA.rarity) + rarityIndex(parentB.rarity)) / 2;
  const baseTargetIdx = Math.min(RARITY_ORDER.length - 1, Math.round(avgIndex));

  const avgPurity = (parentA.purityScore + parentB.purityScore) / 2;
  let upgradeChance = BASE_UPGRADE_CHANCE;
  if (avgPurity >= balance.PURITY_HIGH_THRESHOLD) {
    upgradeChance += HIGH_PURITY_UPGRADE_BONUS;
  }
  if (isIdealEnvironment(species, env)) {
    upgradeChance += IDEAL_ENV_UPGRADE_BONUS;
  }

  let resolvedIdx = baseTargetIdx;
  const roll = rng.next();

  // Deterministic Pity System checks (hard cap guarantees Mythic on PITY_HARD_CAP_MYTHIC)
  const nextMythicCount = pityState.mythicFailures + 1;
  const mythicRampSpan = Math.max(1, balance.PITY_HARD_CAP_MYTHIC - balance.PITY_THRESHOLD_MYTHIC + 1);
  const mythicPityChance =
    nextMythicCount >= balance.PITY_HARD_CAP_MYTHIC
      ? 1.0
      : nextMythicCount >= balance.PITY_THRESHOLD_MYTHIC
        ? (nextMythicCount - balance.PITY_THRESHOLD_MYTHIC + 1) / mythicRampSpan
        : 0;

  if (mythicPityChance > 0 && rng.next() < mythicPityChance) {
    resolvedIdx = rarityIndex("MYTHIC");
  } else if (pityState.epicFailures + 1 >= balance.PITY_THRESHOLD_EPIC && resolvedIdx < rarityIndex("EPIC")) {
    resolvedIdx = rarityIndex("EPIC");
  } else if (pityState.rareFailures + 1 >= balance.PITY_THRESHOLD_RARE && resolvedIdx < rarityIndex("RARE")) {
    resolvedIdx = rarityIndex("RARE");
  } else if (roll < upgradeChance && resolvedIdx < RARITY_ORDER.length - 1) {
    resolvedIdx += 1;
  }

  const resolvedRarity = RARITY_ORDER[resolvedIdx] ?? "COMMON";
  const nextPurity = Math.round(
    clamp(avgPurity + (rng.next() - 0.5) * PURITY_JITTER_SPAN, MIN_PURITY, MAX_PURITY)
  );
  const sizeFactor = Number((MIN_SIZE_FACTOR + rng.next() * SIZE_FACTOR_SPAN).toFixed(2));
  const generation = Math.max(parentA.generation, parentB.generation) + 1;
  const morphId = resolveMorphId(resolvedRarity, parentA, parentB, species, balance);

  const nextPity: PityCounterState = {
    rareFailures: resolvedIdx >= rarityIndex("RARE") ? 0 : pityState.rareFailures + 1,
    epicFailures: resolvedIdx >= rarityIndex("EPIC") ? 0 : pityState.epicFailures + 1,
    mythicFailures: resolvedIdx >= rarityIndex("MYTHIC") ? 0 : pityState.mythicFailures + 1,
  };

  const offspring: InsectInstance = {
    instanceId: randomUUID(),
    speciesId: species.speciesId,
    rarity: resolvedRarity,
    morphId,
    sizeFactor,
    purityScore: nextPurity,
    lifecycleStage: "EGG",
    stageProgressSec: 0,
    hydration: INITIAL_CARE_STAT,
    satiety: INITIAL_CARE_STAT,
    isDormant: false,
    dietMorphAccumulation: {},
    breedCountRemaining: DEFAULT_BREED_COUNT,
    generation,
    lineageLabel: `Gen-${generation} ${species.commonName}`,
    isWildCaught: false,
  };

  return {
    offspring,
    updatedParentA: { ...parentA, breedCountRemaining: parentA.breedCountRemaining - 1 },
    updatedParentB: { ...parentB, breedCountRemaining: parentB.breedCountRemaining - 1 },
    nextPity,
    isTrophySize: sizeFactor >= balance.TROPHY_SIZE_THRESHOLD,
  };
}
