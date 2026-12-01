import { randomUUID } from "node:crypto";
import {
  BalanceConstants,
  BiomeId,
  CustomerOrder,
  EcologyTag,
  GameSaveState,
  InsectInstance,
  RarityTier,
  SpeciesDefinition,
} from "../domain/models/GameModels";
import { RandomSource, SYSTEM_RANDOM } from "../domain/BreedingResolver";
import {
  applyWildCaptureVitality,
  getVitalityDropTable,
  releaseToWild,
} from "./ExpeditionService";
import { evaluateOrderSale } from "./OrderMatchingService";
import {
  ActStoryScript,
  buildDarmawanOrder,
  getActiveStoryChapter,
} from "./StoryDirectorService";
import { SessionActionResult } from "./TerrariumSessionController";

const EXPEDITION_BAIT_COST = 40;
const WILD_PURITY_BASE = 52;
const WILD_PURITY_SPAN = 28;
const WILD_BREED_COUNT = 2;
const WILD_STAT_INITIAL = 82;
const MAX_REGULAR_ORDERS = 2;

const RARITY_ORDER: readonly RarityTier[] = ["COMMON", "UNCOMMON", "RARE", "EPIC", "MYTHIC"];

const REGULAR_CUSTOMER_NAMES: readonly string[] = [
  "Rani (Warga Lembah)",
  "Pak Adi (Guru SD)",
  "Dina (Kolektor Daun)",
  "Tono (Penjaga Kebun)",
];

const REGULAR_ORDER_TAGS: readonly EcologyTag[] = [
  "POLLINATOR",
  "DECOMPOSER",
  "PREDATOR",
  "CAMOUFLAGE",
  "BIOLUMINESCENT",
  "FOLIAGE",
];

function rarityRank(rarity: RarityTier): number {
  return RARITY_ORDER.indexOf(rarity);
}

function rollWildRarity(vitalityScore: number, rng: RandomSource): RarityTier {
  const table = getVitalityDropTable(vitalityScore).weights;
  const roll = rng.next() * 100;
  let acc = 0;

  for (const tier of RARITY_ORDER) {
    acc += table[tier];
    if (roll <= acc) {
      return tier;
    }
  }
  return "COMMON";
}

function updateAtlasDiscovery(
  prev: Readonly<Record<string, RarityTier>> | undefined,
  speciesId: string,
  rarity: RarityTier
): Readonly<Record<string, RarityTier>> {
  const current = prev ?? {};
  const existing = current[speciesId];
  if (existing === undefined || rarityRank(rarity) > rarityRank(existing)) {
    return { ...current, [speciesId]: rarity };
  }
  return current;
}

/**
 * Coordinates field expeditions, conservation release, tag-based shop sales, and Act I story progression.
 */
export class ShopLoopController {
  private readonly speciesById: ReadonlyMap<string, SpeciesDefinition>;
  private readonly balance: BalanceConstants;
  private readonly storyScript: ActStoryScript;
  private readonly rng: RandomSource;

  /**
   * @param speciesById Loaded species registry.
   * @param balance Named balance constants.
   * @param storyScript Loaded Act I story JSON script.
   * @param rng Optional deterministic RNG for tests.
   */
  public constructor(
    speciesById: ReadonlyMap<string, SpeciesDefinition>,
    balance: BalanceConstants,
    storyScript: ActStoryScript,
    rng: RandomSource = SYSTEM_RANDOM
  ) {
    this.speciesById = speciesById;
    this.balance = balance;
    this.storyScript = storyScript;
    this.rng = rng;
  }

  /**
   * Run a field expedition in a biome using a bait preference and capture a wild juvenile/egg specimen.
   */
  public runExpedition(
    state: GameSaveState,
    biomeId: BiomeId,
    preferredTag: EcologyTag | null
  ): SessionActionResult {
    const capacity = state.terrarium?.capacitySlots ?? 4;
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

    const currentVitality = state.biomeVitality[biomeId] ?? 50;
    const weighted: SpeciesDefinition[] = [];
    for (const sp of candidates) {
      if (sp.isIndicatorSpecies && currentVitality < this.balance.VITALITY_THRESHOLD_RESTORED && candidates.length > 1) {
        // Indicator species appear rarely unless biome vitality is restored; keep accessible in Lantern Marsh if sole entry
        weighted.push(sp);
      } else {
        const matchBonus = preferredTag !== null && sp.ecologyTags.includes(preferredTag) ? 3 : 1;
        for (let k = 0; k < matchBonus; k++) weighted.push(sp);
      }
    }

    const chosen = weighted[Math.floor(this.rng.next() * weighted.length)] ?? candidates[0]!;
    const rolledRarity = rollWildRarity(currentVitality, this.rng);
    const morphSpec = chosen.morphs[rolledRarity];

    const newSpecimen: InsectInstance = {
      instanceId: randomUUID(),
      speciesId: chosen.speciesId,
      rarity: rolledRarity,
      morphId: morphSpec?.label ?? `${rolledRarity}_WILD`,
      sizeFactor: Number((0.9 + this.rng.next() * 0.3).toFixed(2)),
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

    const nextVitality = applyWildCaptureVitality(currentVitality, this.balance);
    const nextBiomeVitality = { ...state.biomeVitality, [biomeId]: nextVitality };

    return {
      nextState: {
        ...state,
        coins: state.coins - EXPEDITION_BAIT_COST,
        biomeVitality: nextBiomeVitality,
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
   * Release an adult specimen back into its native biome to restore BiomeVitality.
   */
  public releaseInsectToWild(state: GameSaveState, instanceId: string): SessionActionResult {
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

    const currVitality = state.biomeVitality[species.biomeId] ?? 50;
    const releaseRes = releaseToWild(currVitality, target, this.balance);
    const nextBiomeVitality = { ...state.biomeVitality, [species.biomeId]: releaseRes.nextVitality };

    return {
      nextState: {
        ...state,
        conservationAlignment: state.conservationAlignment + 3,
        biomeVitality: nextBiomeVitality,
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

  /**
   * Generate fresh regular tag-based customer orders up to MAX_REGULAR_ORDERS.
   */
  public ensureRegularOrders(state: GameSaveState): readonly CustomerOrder[] {
    const existing = state.regularOrders ?? [];
    if (existing.length >= MAX_REGULAR_ORDERS) return existing;

    const generated = [...existing];
    while (generated.length < MAX_REGULAR_ORDERS) {
      const custName =
        REGULAR_CUSTOMER_NAMES[Math.floor(this.rng.next() * REGULAR_CUSTOMER_NAMES.length)] ?? "Warga Lembah";
      const tag =
        REGULAR_ORDER_TAGS[Math.floor(this.rng.next() * REGULAR_ORDER_TAGS.length)] ?? "POLLINATOR";
      const minRarity: RarityTier = this.rng.next() > 0.65 ? "UNCOMMON" : "COMMON";
      generated.push({
        orderId: `reg-${randomUUID().slice(0, 8)}`,
        customerName: custName,
        isNarrativeVip: false,
        isDarmawanOffer: false,
        requiredTags: [tag],
        minRarity,
        exactSpeciesId: null,
      });
    }
    return generated;
  }

  /**
   * Fulfill a regular customer order, an active Act I Story chapter order, or Tuan Darmawan's offer.
   */
  public fulfillOrder(state: GameSaveState, orderId: string, instanceId: string): SessionActionResult {
    const insect = state.insects.find((i) => i.instanceId === instanceId);
    if (insect === undefined) {
      throw new Error(`Spesimen ${instanceId} tidak ditemukan di terarium.`);
    }
    const species = this.speciesById.get(insect.speciesId);
    if (species === undefined) {
      throw new Error(`Species ${insect.speciesId} tidak ditemukan.`);
    }

    const progress = state.storyProgress ?? {
      currentDay: 1,
      completedChapterIds: [],
      npcTrust: {},
      darmawanResolvedChoice: null,
      darmawanUnlocked: false,
    };

    const activeChapter = getActiveStoryChapter(this.storyScript, progress);
    if (activeChapter !== null && activeChapter.order.orderId === orderId) {
      const evalRes = evaluateOrderSale(activeChapter.order, insect, species);
      if (!evalRes.isEligible) {
        throw new Error(evalRes.rejectionReason ?? "Spesimen tidak cocok dengan pesanan cerita.");
      }

      const env = state.terrarium ?? {
        terrariumId: "CONSERVATORY_MAIN",
        tempC: 25,
        humidityPct: 72,
        capacitySlots: 4,
      };
      const nextCapacity = env.capacitySlots + (activeChapter.terrariumSlotUpgrade ?? 0);
      const nextDiets = activeChapter.rewardDietTag
        ? Array.from(new Set([...(state.unlockedDiets ?? []), activeChapter.rewardDietTag]))
        : state.unlockedDiets ?? [];

      const totalCoins = evalRes.coinsEarned + activeChapter.rewardBonusCoins;
      const nextTrust = {
        ...progress.npcTrust,
        [activeChapter.npcId]: (progress.npcTrust[activeChapter.npcId] ?? 0) + 1,
      };

      return {
        nextState: {
          ...state,
          coins: state.coins + totalCoins,
          amberGems: state.amberGems + evalRes.amberGemsEarned,
          conservationAlignment: state.conservationAlignment + evalRes.conservationAlignmentDelta,
          terrarium: { ...env, capacitySlots: nextCapacity },
          unlockedDiets: nextDiets,
          insects: state.insects.filter((i) => i.instanceId !== instanceId),
          discoveredRarityBySpecies: updateAtlasDiscovery(
            state.discoveredRarityBySpecies,
            species.speciesId,
            insect.rarity
          ),
          storyProgress: {
            ...progress,
            currentDay: progress.currentDay + 1,
            completedChapterIds: [...progress.completedChapterIds, activeChapter.chapterId],
            npcTrust: nextTrust,
            darmawanUnlocked: progress.darmawanUnlocked || activeChapter.unlockDarmawanDilemma === true,
          },
        },
        message: `${activeChapter.dialogueComplete} (+${totalCoins} Koin)`,
      };
    }

    if (
      progress.darmawanUnlocked &&
      progress.darmawanResolvedChoice === null &&
      orderId === this.storyScript.darmawanDilemma.eventId
    ) {
      const darmawanOrder = buildDarmawanOrder(this.storyScript.darmawanDilemma);
      const evalRes = evaluateOrderSale(darmawanOrder, insect, species);
      if (!evalRes.isEligible) {
        throw new Error(evalRes.rejectionReason ?? "Tuan Darmawan hanya menerima spesimen Rare ke atas.");
      }

      return {
        nextState: {
          ...state,
          coins: state.coins + evalRes.coinsEarned,
          amberGems: state.amberGems + evalRes.amberGemsEarned,
          conservationAlignment: state.conservationAlignment + evalRes.conservationAlignmentDelta,
          insects: state.insects.filter((i) => i.instanceId !== instanceId),
          storyProgress: {
            ...progress,
            darmawanResolvedChoice: "ACCEPTED",
          },
        },
        message: `Tuan Darmawan membeli spesimenmu (+${evalRes.coinsEarned} Koin, +${evalRes.amberGemsEarned} Amber Gems), namun reputasi konservasi menurun.`,
      };
    }

    const regularOrders = this.ensureRegularOrders(state);
    const regOrder = regularOrders.find((o) => o.orderId === orderId);
    if (regOrder === undefined) {
      throw new Error(`Order ${orderId} tidak ditemukan.`);
    }

    const evalRes = evaluateOrderSale(regOrder, insect, species);
    if (!evalRes.isEligible) {
      throw new Error(evalRes.rejectionReason ?? "Spesimen tidak memenuhi pesanan.");
    }

    const remainingOrders = regularOrders.filter((o) => o.orderId !== orderId);
    const nextOrders = this.ensureRegularOrders({ ...state, regularOrders: remainingOrders });

    return {
      nextState: {
        ...state,
        coins: state.coins + evalRes.coinsEarned,
        insects: state.insects.filter((i) => i.instanceId !== instanceId),
        regularOrders: nextOrders,
        discoveredRarityBySpecies: updateAtlasDiscovery(
          state.discoveredRarityBySpecies,
          species.speciesId,
          insect.rarity
        ),
      },
      message: `Terjual ke ${regOrder.customerName} seharga ${evalRes.coinsEarned} Koin!`,
    };
  }

  /**
   * Reject Tuan Darmawan's pinned collection offer to protect conservation alignment.
   */
  public rejectDarmawanOffer(state: GameSaveState): SessionActionResult {
    const progress = state.storyProgress;
    if (progress === undefined || !progress.darmawanUnlocked || progress.darmawanResolvedChoice !== null) {
      throw new Error("Tawaran Tuan Darmawan belum aktif atau sudah diselesaikan.");
    }

    const bonus = this.storyScript.darmawanDilemma.rejectAlignmentBonus;
    return {
      nextState: {
        ...state,
        conservationAlignment: state.conservationAlignment + bonus,
        storyProgress: {
          ...progress,
          darmawanResolvedChoice: "REJECTED",
        },
      },
      message: `Kamu menolak tawaran Tuan Darmawan! (+${bonus} Konservasi — jalur True Ending terbuka.)`,
    };
  }
}
