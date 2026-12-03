import {
  CustomerOrder,
  InsectInstance,
  RarityTier,
  SpeciesDefinition,
} from "../domain/models/GameModels";

const RARITY_RANK: Readonly<Record<RarityTier, number>> = {
  COMMON: 0,
  UNCOMMON: 1,
  RARE: 2,
  EPIC: 3,
  MYTHIC: 4,
};

const RARITY_PRICE_MULTIPLIER: Readonly<Record<RarityTier, number>> = {
  COMMON: 1.0,
  UNCOMMON: 1.6,
  RARE: 3.0,
  EPIC: 6.5,
  MYTHIC: 15.0,
};

const BASE_MATCH_MULT = 1.0;
const TAG_MATCH_MULT = 1.25;
const EXACT_MATCH_MULT = 1.6;
const DARMAWAN_COIN_MULT = 4.0;
const DARMAWAN_GEM_REWARD = 5;
const DARMAWAN_ALIGNMENT_PENALTY = 15;
const CONSERVATION_ALIGNMENT_BONUS = 5;
const PURITY_DIVISOR = 200.0;

/** Result of validating and pricing an insect against a customer commission. */
export interface OrderSaleEvaluation {
  readonly isEligible: boolean;
  readonly rejectionReason: string | null;
  readonly coinsEarned: number;
  readonly amberGemsEarned: number;
  readonly conservationAlignmentDelta: number;
}

/**
 * Evaluate whether an adult insect satisfies a customer order and compute final reward.
 *
 * @param order Commission constraints and moral offer metadata.
 * @param insect Candidate specimen owned by the player.
 * @param species Immutable species definition for price and ecological tag lookup.
 * @returns Eligibility flag, rejection explanation if ineligible, and coin/gem/alignment deltas.
 */
export function evaluateOrderSale(
  order: CustomerOrder,
  insect: InsectInstance,
  species: SpeciesDefinition
): OrderSaleEvaluation {
  if (insect.lifecycleStage !== "IMAGO") {
    return {
      isEligible: false,
      rejectionReason: "Hanya serangga fase dewasa (IMAGO) yang dapat dijual.",
      coinsEarned: 0,
      amberGemsEarned: 0,
      conservationAlignmentDelta: 0,
    };
  }

  if (RARITY_RANK[insect.rarity] < RARITY_RANK[order.minRarity]) {
    return {
      isEligible: false,
      rejectionReason: `Minimal Rarity ${order.minRarity} diperlukan untuk pesanan ini.`,
      coinsEarned: 0,
      amberGemsEarned: 0,
      conservationAlignmentDelta: 0,
    };
  }

  if (order.exactSpeciesId !== null && order.exactSpeciesId !== species.speciesId) {
    return {
      isEligible: false,
      rejectionReason: `Pesanan khusus meminta spesies ${order.exactSpeciesId}.`,
      coinsEarned: 0,
      amberGemsEarned: 0,
      conservationAlignmentDelta: 0,
    };
  }

  const hasAllRequiredTags = order.requiredTags.every((t) => species.ecologyTags.includes(t));
  if (!hasAllRequiredTags) {
    return {
      isEligible: false,
      rejectionReason: "Tag ekologi serangga belum memenuhi permintaan pelanggan.",
      coinsEarned: 0,
      amberGemsEarned: 0,
      conservationAlignmentDelta: 0,
    };
  }

  const purityMult = 1.0 + insect.purityScore / PURITY_DIVISOR;
  const rarityMult = RARITY_PRICE_MULTIPLIER[insect.rarity];
  let matchMult = BASE_MATCH_MULT;
  let gems = 0;
  let alignmentDelta = order.isNarrativeVip ? CONSERVATION_ALIGNMENT_BONUS : 0;

  if (order.isDarmawanOffer) {
    matchMult = DARMAWAN_COIN_MULT;
    gems = DARMAWAN_GEM_REWARD;
    alignmentDelta = -DARMAWAN_ALIGNMENT_PENALTY;
  } else if (order.exactSpeciesId !== null) {
    matchMult = EXACT_MATCH_MULT;
  } else if (order.requiredTags.length > 0) {
    matchMult = TAG_MATCH_MULT;
  }

  const coinsEarned = Math.round(
    species.basePriceCoins * rarityMult * insect.sizeFactor * purityMult * matchMult
  );

  return {
    isEligible: true,
    rejectionReason: null,
    coinsEarned,
    amberGemsEarned: gems,
    conservationAlignmentDelta: alignmentDelta,
  };
}
