import {
  BalanceConstants,
  BiomeId,
  CustomerOrder,
  EcologyTag,
  GameSaveState,
  SpeciesDefinition,
} from "../domain/models/GameModels";
import { RandomSource, SYSTEM_RANDOM } from "../domain/BreedingResolver";
import { ExpeditionEncounterResolver } from "./ExpeditionEncounterResolver";
import { OrderSettlementService } from "./OrderSettlementService";
import { ActStoryScript } from "./StoryDirectorService";
import { SessionActionResult } from "./TerrariumSessionController";

/**
 * Coordinates field expeditions, conservation release, tag-based shop sales, and Act I story progression.
 */
export class ShopLoopController {
  private readonly expeditionResolver: ExpeditionEncounterResolver;
  private readonly orderSettlement: OrderSettlementService;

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
    this.expeditionResolver = new ExpeditionEncounterResolver(speciesById, balance, rng);
    this.orderSettlement = new OrderSettlementService(speciesById, storyScript, rng);
  }

  /**
   * Run a field expedition in a biome using a bait preference and capture a wild juvenile specimen.
   *
   * @param state Current persisted save state.
   * @param biomeId Target ecosystem identifier.
   * @param preferredTag Optional ecological bait preference weighting species odds.
   * @returns Updated save state and capture outcome summary.
   */
  public runExpedition(
    state: GameSaveState,
    biomeId: BiomeId,
    preferredTag: EcologyTag | null
  ): SessionActionResult {
    return this.expeditionResolver.runExpedition(state, biomeId, preferredTag);
  }

  /**
   * Release an adult specimen back into its native biome to restore BiomeVitality.
   *
   * @param state Current persisted save state.
   * @param instanceId Target adult insect instance ID.
   * @returns Updated save state and restoration message.
   */
  public releaseInsectToWild(state: GameSaveState, instanceId: string): SessionActionResult {
    return this.expeditionResolver.releaseToWild(state, instanceId);
  }

  /**
   * Generate fresh regular tag-based customer orders up to MAX_REGULAR_ORDERS.
   *
   * @param state Current persisted save state.
   * @returns Active list of regular customer orders.
   */
  public ensureRegularOrders(state: GameSaveState): readonly CustomerOrder[] {
    return this.orderSettlement.ensureRegularOrders(state);
  }

  /**
   * Fulfill a regular customer order, an active Act I Story chapter order, or Tuan Darmawan's offer.
   *
   * @param state Current persisted save state.
   * @param orderId Target order identifier.
   * @param instanceId Candidate specimen instance ID.
   * @returns Updated save state and settlement summary.
   */
  public fulfillOrder(
    state: GameSaveState,
    orderId: string,
    instanceId: string
  ): SessionActionResult {
    return this.orderSettlement.fulfillOrder(state, orderId, instanceId);
  }

  /**
   * Reject Tuan Darmawan's pinned collection offer to protect conservation alignment.
   *
   * @param state Current persisted save state.
   * @returns Updated save state and alignment reward message.
   */
  public rejectDarmawanOffer(state: GameSaveState): SessionActionResult {
    return this.orderSettlement.rejectDarmawanOffer(state);
  }
}
