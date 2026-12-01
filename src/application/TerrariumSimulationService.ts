import {
  BalanceConstants,
  InsectInstance,
  LifecycleStage,
  SpeciesDefinition,
  TerrariumEnvironment,
} from "../domain/models/GameModels";

const HYDRATION_DRAIN_PER_HOUR = 6;
const SATIETY_DRAIN_PER_HOUR = 5;
const OPTIMAL_CARE_STAT_MIN = 50;
const MAX_CARE_STAT = 100;
const SECONDS_PER_HOUR = 3600;

function computeCareRateMultiplier(
  insect: InsectInstance,
  species: SpeciesDefinition,
  env: TerrariumEnvironment,
  balance: BalanceConstants
): number {
  const [tMin, tMax] = species.idealTempRangeC;
  const [hMin, hMax] = species.idealHumidityRangePct;
  const isEnvOptimal =
    env.tempC >= tMin && env.tempC <= tMax && env.humidityPct >= hMin && env.humidityPct <= hMax;

  let multiplier = isEnvOptimal ? 1.0 : balance.ENV_PENALTY_FACTOR;
  if (insect.hydration >= OPTIMAL_CARE_STAT_MIN && insect.satiety >= OPTIMAL_CARE_STAT_MIN) {
    multiplier *= balance.CARE_SPEED_MULTIPLIER;
  }
  return multiplier;
}

function getStageDurationSec(stage: LifecycleStage, species: SpeciesDefinition): number {
  switch (stage) {
    case "EGG":
      return species.growthSeconds.egg;
    case "JUVENILE":
      return species.growthSeconds.juvenile;
    case "PUPA":
      return species.growthSeconds.pupa;
    default:
      return 0;
  }
}

function getNextStage(current: LifecycleStage, species: SpeciesDefinition): LifecycleStage {
  if (current === "EGG") return "JUVENILE";
  if (current === "JUVENILE") {
    return species.metamorphosisType === "HOLOMETABOLA" ? "PUPA" : "IMAGO";
  }
  if (current === "PUPA") return "IMAGO";
  return current;
}

/**
 * Simulate offline elapsed time for a single insect safely without permadeath.
 * Growth pauses cleanly into DORMANT state if hydration or satiety reaches zero.
 */
export function simulateInsectGrowth(
  insect: InsectInstance,
  species: SpeciesDefinition,
  env: TerrariumEnvironment,
  rawElapsedSec: number,
  balance: BalanceConstants
): InsectInstance {
  if (rawElapsedSec <= 0 || insect.lifecycleStage === "IMAGO" || insect.lifecycleStage === "ELDER") {
    return insect;
  }

  const clampedElapsedSec = Math.min(rawElapsedSec, balance.MAX_OFFLINE_GROWTH_SEC);
  const hoursElapsed = clampedElapsedSec / SECONDS_PER_HOUR;

  const nextHydration = Math.max(0, Number((insect.hydration - HYDRATION_DRAIN_PER_HOUR * hoursElapsed).toFixed(2)));
  const nextSatiety = Math.max(0, Number((insect.satiety - SATIETY_DRAIN_PER_HOUR * hoursElapsed).toFixed(2)));

  if (nextHydration <= 0 || nextSatiety <= 0) {
    return {
      ...insect,
      hydration: nextHydration,
      satiety: nextSatiety,
      isDormant: true,
    };
  }

  const rateMult = computeCareRateMultiplier(insect, species, env, balance);
  let remainingProgress = insect.stageProgressSec + clampedElapsedSec * rateMult;
  let stage: LifecycleStage = insect.lifecycleStage;

  while (stage === "EGG" || stage === "JUVENILE" || stage === "PUPA") {
    const duration = getStageDurationSec(stage, species);
    if (duration <= 0 || remainingProgress >= duration) {
      remainingProgress -= duration;
      stage = getNextStage(stage, species);
    } else {
      break;
    }
  }

  return {
    ...insect,
    lifecycleStage: stage,
    stageProgressSec: stage === "IMAGO" ? 0 : Math.round(remainingProgress),
    hydration: nextHydration,
    satiety: nextSatiety,
    isDormant: false,
  };
}

/**
 * Apply tactile misting action in terrarium, waking dormant specimens if nourished.
 */
export function applyMistSpray(insect: InsectInstance, hydrationGain: number): InsectInstance {
  const nextHydration = Math.min(MAX_CARE_STAT, insect.hydration + Math.max(0, hydrationGain));
  return {
    ...insect,
    hydration: nextHydration,
    isDormant: nextHydration <= 0 || insect.satiety <= 0,
  };
}

/**
 * Feed a juvenile or adult specimen and track diet-driven color morph stacks.
 */
export function applyDietFeed(
  insect: InsectInstance,
  nutritionGain: number,
  morphTag: string | null
): InsectInstance {
  const nextSatiety = Math.min(MAX_CARE_STAT, insect.satiety + Math.max(0, nutritionGain));
  const nextDietMap: Record<string, number> = { ...insect.dietMorphAccumulation };

  if (morphTag !== null && morphTag.length > 0 && insect.lifecycleStage === "JUVENILE") {
    nextDietMap[morphTag] = (nextDietMap[morphTag] ?? 0) + 1;
  }

  return {
    ...insect,
    satiety: nextSatiety,
    isDormant: insect.hydration <= 0 || nextSatiety <= 0,
    dietMorphAccumulation: nextDietMap,
  };
}
