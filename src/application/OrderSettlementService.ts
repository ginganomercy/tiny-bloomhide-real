import { randomUUID } from "node:crypto";
import {
  CustomerOrder,
  EcologyTag,
  GameSaveState,
  InsectInstance,
  RarityTier,
  SpeciesDefinition,
  StoryProgressSnapshot,
} from "../domain/models/GameModels";
import { RandomSource } from "../domain/BreedingResolver";
import { updateAtlasDiscovery } from "./ExpeditionEncounterResolver";
import { DEFAULT_STORY_PROGRESS, DEFAULT_TERRARIUM } from "./InitialSaveStateFactory";
import { evaluateOrderSale } from "./OrderMatchingService";
import {
  ActStoryScript,
  buildDarmawanOrder,
  getActiveStoryChapter,
  StoryChapterSpec,
} from "./StoryDirectorService";
import { SessionActionResult } from "./TerrariumSessionController";

const MAX_REGULAR_ORDERS = 2;
const UNCOMMON_ORDER_CHANCE_CUTOFF = 0.65;
const ORDER_ID_PREFIX_LEN = 8;
const DARMAWAN_REJECT_BIOME_DELTA = 10;
const DARMAWAN_REJECT_MIRA_TRUST = 2;
const DARMAWAN_ACCEPT_BIOME_DELTA = -5;
const MIN_BIOME_VITALITY = 0;
const MAX_BIOME_VITALITY = 100;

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

/**
 * Generates regular tag orders and settles regular, Act I story, and Tuan Darmawan transactions.
 */
export class OrderSettlementService {
  private readonly speciesById: ReadonlyMap<string, SpeciesDefinition>;
  private readonly storyScript: ActStoryScript;
  private readonly rng: RandomSource;

  /**
   * @param speciesById Loaded species definition catalog.
   * @param storyScript Loaded Act I story JSON script.
   * @param rng Random source for generating customer order criteria.
   */
  public constructor(
    speciesById: ReadonlyMap<string, SpeciesDefinition>,
    storyScript: ActStoryScript,
    rng: RandomSource
  ) {
    this.speciesById = speciesById;
    this.storyScript = storyScript;
    this.rng = rng;
  }

  /**
   * Refill regular tag-based customer commissions up to MAX_REGULAR_ORDERS.
   *
   * @param state Current persisted save state.
   * @returns Immutable list of active regular orders.
   */
  public ensureRegularOrders(state: GameSaveState): readonly CustomerOrder[] {
    const existing = state.regularOrders ?? [];
    if (existing.length >= MAX_REGULAR_ORDERS) return existing;

    const generated = [...existing];
    while (generated.length < MAX_REGULAR_ORDERS) {
      const custName =
        REGULAR_CUSTOMER_NAMES[Math.floor(this.rng.next() * REGULAR_CUSTOMER_NAMES.length)] ??
        "Warga Lembah";
      const tag =
        REGULAR_ORDER_TAGS[Math.floor(this.rng.next() * REGULAR_ORDER_TAGS.length)] ??
        "POLLINATOR";
      const minRarity: RarityTier =
        this.rng.next() > UNCOMMON_ORDER_CHANCE_CUTOFF ? "UNCOMMON" : "COMMON";
      generated.push({
        orderId: `reg-${randomUUID().slice(0, ORDER_ID_PREFIX_LEN)}`,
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
   * Fulfill an active story chapter order, Tuan Darmawan's dilemma offer, or a regular customer order.
   *
   * @param state Current persisted save state.
   * @param orderId Target order identifier.
   * @param instanceId Specimen instance identifier to sell.
   * @returns Updated save state and completion message.
   * @throws Error When specimen/order is missing or fails eligibility checks.
   */
  public fulfillOrder(
    state: GameSaveState,
    orderId: string,
    instanceId: string
  ): SessionActionResult {
    const insect = state.insects.find((i) => i.instanceId === instanceId);
    if (insect === undefined) {
      throw new Error(`Spesimen ${instanceId} tidak ditemukan di terarium.`);
    }
    const species = this.speciesById.get(insect.speciesId);
    if (species === undefined) {
      throw new Error(`Species ${insect.speciesId} tidak ditemukan.`);
    }

    const progress = state.storyProgress ?? DEFAULT_STORY_PROGRESS;
    const activeChapter = getActiveStoryChapter(this.storyScript, progress);
    if (activeChapter !== null && activeChapter.order.orderId === orderId) {
      return this.settleChapterOrder(state, progress, activeChapter, insect, species);
    }

    if (
      progress.darmawanUnlocked &&
      progress.darmawanResolvedChoice === null &&
      orderId === this.storyScript.darmawanDilemma.eventId
    ) {
      return this.settleDarmawanSale(state, progress, insect, species);
    }

    return this.settleRegularOrder(state, orderId, insect, species);
  }

  /**
   * Reject Tuan Darmawan's collection buyout to protect conservation alignment and unlock the True Ending path.
   *
   * @param state Current persisted save state.
   * @returns Updated save state with alignment bonus and resolution status.
   * @throws Error When Tuan Darmawan's dilemma is inactive or already resolved.
   */
  public rejectDarmawanOffer(state: GameSaveState): SessionActionResult {
    const progress = state.storyProgress;
    if (
      progress === undefined ||
      !progress.darmawanUnlocked ||
      progress.darmawanResolvedChoice !== null
    ) {
      throw new Error("Tawaran Tuan Darmawan belum aktif atau sudah diselesaikan.");
    }

    const bonus = this.storyScript.darmawanDilemma.rejectAlignmentBonus;
    return {
      nextState: {
        ...state,
        conservationAlignment: state.conservationAlignment + bonus,
        biomeVitality: this.shiftAllBiomes(state.biomeVitality, DARMAWAN_REJECT_BIOME_DELTA),
        storyProgress: {
          ...progress,
          darmawanResolvedChoice: "REJECTED",
          npcTrust: {
            ...progress.npcTrust,
            NPC_mira: (progress.npcTrust["NPC_mira"] ?? 0) + DARMAWAN_REJECT_MIRA_TRUST,
          },
        },
      },
      message: `Kamu menolak Tuan Darmawan! (+${bonus} Konservasi, bioma +10%, Trust Mira +2 — jalur True Ending terbuka.)`,
    };
  }

  private settleChapterOrder(
    state: GameSaveState,
    progress: StoryProgressSnapshot,
    chapter: StoryChapterSpec,
    insect: InsectInstance,
    species: SpeciesDefinition
  ): SessionActionResult {
    const evalRes = evaluateOrderSale(chapter.order, insect, species);
    if (!evalRes.isEligible) {
      throw new Error(evalRes.rejectionReason ?? "Spesimen tidak cocok dengan pesanan cerita.");
    }

    const env = state.terrarium ?? DEFAULT_TERRARIUM;
    const nextCapacity = env.capacitySlots + (chapter.terrariumSlotUpgrade ?? 0);
    const nextDiets = chapter.rewardDietTag
      ? Array.from(new Set([...(state.unlockedDiets ?? []), chapter.rewardDietTag]))
      : state.unlockedDiets ?? [];
    const totalCoins = evalRes.coinsEarned + chapter.rewardBonusCoins;

    const nextDiaries = chapter.rewardDiaryId
      ? Array.from(new Set([...(progress.unlockedDiaryIds ?? ["DIARY_PAGE_1"]), chapter.rewardDiaryId]))
      : progress.unlockedDiaryIds;

    return {
      nextState: {
        ...state,
        coins: state.coins + totalCoins,
        amberGems: state.amberGems + evalRes.amberGemsEarned,
        conservationAlignment: state.conservationAlignment + evalRes.conservationAlignmentDelta,
        terrarium: { ...env, capacitySlots: nextCapacity },
        unlockedDiets: nextDiets,
        insects: state.insects.filter((i) => i.instanceId !== insect.instanceId),
        discoveredRarityBySpecies: updateAtlasDiscovery(
          state.discoveredRarityBySpecies,
          species.speciesId,
          insect.rarity
        ),
        storyProgress: {
          ...progress,
          currentDay: progress.currentDay + 1,
          completedChapterIds: [...progress.completedChapterIds, chapter.chapterId],
          npcTrust: {
            ...progress.npcTrust,
            [chapter.npcId]: (progress.npcTrust[chapter.npcId] ?? 0) + 1,
          },
          darmawanUnlocked:
            progress.darmawanUnlocked || chapter.unlockDarmawanDilemma === true,
          darmawanResolvedChoice:
            progress.darmawanResolvedChoice ?? (chapter.triggersEpilogue ? "REJECTED" : null),
          unlockedDiaryIds: nextDiaries,
          epilogueUnlocked:
            progress.epilogueUnlocked === true || chapter.triggersEpilogue === true,
        },
      },
      message: `${chapter.dialogueComplete} (+${totalCoins} Koin)`,
    };
  }

  private settleDarmawanSale(
    state: GameSaveState,
    progress: StoryProgressSnapshot,
    insect: InsectInstance,
    species: SpeciesDefinition
  ): SessionActionResult {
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
        biomeVitality: this.shiftAllBiomes(state.biomeVitality, DARMAWAN_ACCEPT_BIOME_DELTA),
        insects: state.insects.filter((i) => i.instanceId !== insect.instanceId),
        storyProgress: {
          ...progress,
          darmawanResolvedChoice: "ACCEPTED",
          npcTrust: {
            ...progress.npcTrust,
            NPC_mira: Math.max(0, (progress.npcTrust["NPC_mira"] ?? 0) - 1),
          },
        },
      },
      message: `Tuan Darmawan membeli spesimenmu (+${evalRes.coinsEarned} Koin, +${evalRes.amberGemsEarned} Amber Gems), namun reputasi konservasi menurun.`,
    };
  }

  private shiftAllBiomes(
    vitality: GameSaveState["biomeVitality"],
    delta: number
  ): GameSaveState["biomeVitality"] {
    const out: Record<string, number> = {};
    for (const [k, v] of Object.entries(vitality)) {
      out[k] = Math.min(MAX_BIOME_VITALITY, Math.max(MIN_BIOME_VITALITY, v + delta));
    }
    return out as unknown as GameSaveState["biomeVitality"];
  }

  private settleRegularOrder(
    state: GameSaveState,
    orderId: string,
    insect: InsectInstance,
    species: SpeciesDefinition
  ): SessionActionResult {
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
        insects: state.insects.filter((i) => i.instanceId !== insect.instanceId),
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
}
