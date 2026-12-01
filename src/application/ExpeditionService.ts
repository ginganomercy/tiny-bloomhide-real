import {
  BalanceConstants,
  InsectInstance,
  RarityTier,
} from "../domain/models/GameModels";

export type VitalityTierName = "DEPLETED" | "RECOVERING" | "FLOURISHING";

export interface DropTableWeights {
  readonly tier: VitalityTierName;
  readonly weights: Readonly<Record<RarityTier, number>>;
}

const DEPLETED_MAX = 29;
const RECOVERING_MAX = 69;

const VITALITY_GAIN_BY_RARITY: Readonly<Record<RarityTier, number>> = {
  COMMON: 2,
  UNCOMMON: 4,
  RARE: 7,
  EPIC: 12,
  MYTHIC: 20,
};

/**
 * Resolve wild rarity drop distribution for a biome's current vitality score.
 */
export function getVitalityDropTable(vitalityScore: number): DropTableWeights {
  if (vitalityScore <= DEPLETED_MAX) {
    return {
      tier: "DEPLETED",
      weights: { COMMON: 82.0, UNCOMMON: 15.0, RARE: 3.0, EPIC: 0.0, MYTHIC: 0.0 },
    };
  }
  if (vitalityScore <= RECOVERING_MAX) {
    return {
      tier: "RECOVERING",
      weights: { COMMON: 62.0, UNCOMMON: 24.0, RARE: 11.0, EPIC: 2.8, MYTHIC: 0.2 },
    };
  }
  return {
    tier: "FLOURISHING",
    weights: { COMMON: 45.0, UNCOMMON: 28.0, RARE: 18.0, EPIC: 7.5, MYTHIC: 1.5 },
  };
}

/**
 * Apply over-foraging penalty when capturing a wild specimen from a biome.
 */
export function applyWildCaptureVitality(
  currentVitality: number,
  balance: BalanceConstants
): number {
  return Math.max(balance.VITALITY_MIN, currentVitality - balance.VITALITY_CAPTURE_COST);
}

/**
 * Release a captive-bred specimen to restore biome vitality and check Indicator unlock threshold.
 */
export function releaseToWild(
  currentVitality: number,
  insect: InsectInstance,
  balance: BalanceConstants
): { readonly nextVitality: number; readonly isBiomeRestored: boolean } {
  const gain = VITALITY_GAIN_BY_RARITY[insect.rarity];
  const nextVitality = Math.min(balance.VITALITY_MAX, currentVitality + gain);
  return {
    nextVitality,
    isBiomeRestored: nextVitality >= balance.VITALITY_THRESHOLD_RESTORED,
  };
}
