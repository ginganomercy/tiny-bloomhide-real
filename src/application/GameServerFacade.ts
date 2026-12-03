import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";
import {
  BiomeId,
  CustomerOrder,
  EcologyTag,
  GameSaveState,
  SpeciesDefinition,
} from "../domain/models/GameModels";
import { GameRegistry, loadSpeciesRegistryFromFile } from "../domain/RegistryLoader";
import { loadWingspanRigsFromFile, WingspanRigRegistry } from "../domain/RigLoader";
import { RandomSource, SYSTEM_RANDOM } from "../domain/BreedingResolver";
import { SandboxAdRewardAdapter } from "../infrastructure/AdRewardPort";
import { AtomicSaveStore } from "../infrastructure/AtomicSaveStore";
import { StructuredLogger } from "../infrastructure/Logger";
import { createInitialSaveState, DEFAULT_STORY_PROGRESS } from "./InitialSaveStateFactory";
import {
  ActStoryScript,
  getActiveStoryChapter,
  loadActStoryScript,
  StoryChapterSpec,
} from "./StoryDirectorService";
import { TerrariumSessionController } from "./TerrariumSessionController";
import { ShopLoopController } from "./ShopLoopController";

/** Complete response payload returned to UI/HTTP clients after every facade action. */
export interface GameSnapshotPayload {
  readonly state: GameSaveState;
  readonly species: readonly SpeciesDefinition[];
  readonly activeStoryChapter: StoryChapterSpec | null;
  readonly darmawanDilemma: ActStoryScript["darmawanDilemma"] | null;
  readonly regularOrders: readonly CustomerOrder[];
  readonly message: string;
}

/**
 * Facade binding XML/JSON config, AtomicSaveStore, and game controllers behind clean API actions.
 */
export class GameServerFacade {
  private readonly workspaceRoot: string;
  private readonly registry: GameRegistry;
  private readonly rigs: WingspanRigRegistry;
  private readonly storyScript: ActStoryScript;
  private readonly saveStore: AtomicSaveStore;
  private readonly terrariumCtrl: TerrariumSessionController;
  private readonly shopCtrl: ShopLoopController;
  private readonly logger: StructuredLogger;

  /**
   * @param workspaceRoot Root directory of game-dev.
   * @param savePath Target JSON path for AtomicSaveStore.
   * @param rng Optional deterministic RNG for unit/integration testing.
   */
  public constructor(
    workspaceRoot: string,
    savePath: string = join(workspaceRoot, "data", "save", "player_save.json"),
    rng: RandomSource = SYSTEM_RANDOM
  ) {
    this.workspaceRoot = workspaceRoot;
    this.logger = new StructuredLogger("GameServerFacade");
    this.registry = loadSpeciesRegistryFromFile(join(workspaceRoot, "data", "species_registry.xml"));
    this.rigs = loadWingspanRigsFromFile(join(workspaceRoot, "data", "wingspan_rigs.xml"));
    this.storyScript = loadActStoryScript(join(workspaceRoot, "data", "story", "act1_vertical_slice.json"));
    this.saveStore = new AtomicSaveStore(savePath, this.logger);

    const adPort = new SandboxAdRewardAdapter(this.logger);
    this.terrariumCtrl = new TerrariumSessionController(this.registry.speciesById, this.registry.balance, adPort, rng);
    this.shopCtrl = new ShopLoopController(this.registry.speciesById, this.registry.balance, this.storyScript, rng);
  }

  /**
   * Return current saved state or bootstrap a fresh Day 1 starter conservatory save.
   *
   * @param message Optional status message attached to the payload.
   * @returns Synchronized GameSnapshotPayload.
   */
  public getSnapshot(message: string = "Konservatori siap."): GameSnapshotPayload {
    let state = this.saveStore.readSave();
    if (state === null) {
      state = createInitialSaveState((s) => this.shopCtrl.ensureRegularOrders(s));
      this.saveStore.writeSave(state);
    }

    const ensuredOrders = this.shopCtrl.ensureRegularOrders(state);
    if ((state.regularOrders?.length ?? 0) !== ensuredOrders.length) {
      state = { ...state, regularOrders: ensuredOrders };
      this.saveStore.writeSave(state);
    }

    return this.buildPayload(state, message);
  }

  /**
   * Reset player save to a fresh Day 1 starter state.
   *
   * @returns Fresh Day 1 GameSnapshotPayload.
   */
  public resetSave(): GameSnapshotPayload {
    const fresh = createInitialSaveState((s) => this.shopCtrl.ensureRegularOrders(s));
    this.saveStore.writeSave(fresh);
    return this.buildPayload(fresh, "Permainan direset ke Hari 1.");
  }

  /**
   * Run a field expedition in a biome.
   */
  public runExpedition(biomeId: BiomeId, preferredTag: EcologyTag | null): GameSnapshotPayload {
    const current = this.getSnapshot().state;
    const res = this.shopCtrl.runExpedition(current, biomeId, preferredTag);
    this.saveStore.writeSave(res.nextState);
    return this.buildPayload(res.nextState, res.message);
  }

  /**
   * Apply mist or feeding care to a specimen in the terrarium.
   */
  public applyCare(
    instanceId: string,
    action: "MIST" | "FEED",
    dietMorphTag: string | null = null
  ): GameSnapshotPayload {
    const current = this.getSnapshot().state;
    const res =
      action === "MIST"
        ? this.terrariumCtrl.careMist(current, instanceId)
        : this.terrariumCtrl.careFeed(current, instanceId, dietMorphTag);
    this.saveStore.writeSave(res.nextState);
    return this.buildPayload(res.nextState, res.message);
  }

  /**
   * Breed two adult specimens inside the terrarium.
   */
  public breedPair(parentAId: string, parentBId: string): GameSnapshotPayload {
    const current = this.getSnapshot().state;
    const res = this.terrariumCtrl.breedPair(current, parentAId, parentBId);
    this.saveStore.writeSave(res.nextState);
    return this.buildPayload(res.nextState, res.message);
  }

  /**
   * Advance simulation time (for active play ticks or fast-forward playtesting).
   */
  public advanceTime(elapsedSec: number): GameSnapshotPayload {
    const current = this.getSnapshot().state;
    const res = this.terrariumCtrl.tickSimulation(current, elapsedSec);
    this.saveStore.writeSave(res.nextState);
    return this.buildPayload(res.nextState, res.message);
  }

  /**
   * Trigger opt-in Warmth Lamp rewarded ad boost.
   */
  public boostWithAd(instanceId: string): GameSnapshotPayload {
    const current = this.getSnapshot().state;
    const res = this.terrariumCtrl.boostMetamorphosisWithAd(current, instanceId);
    this.saveStore.writeSave(res.nextState);
    return this.buildPayload(res.nextState, res.message);
  }

  /**
   * Release an adult specimen back to its biome to restore BiomeVitality.
   */
  public releaseToWild(instanceId: string): GameSnapshotPayload {
    const current = this.getSnapshot().state;
    const res = this.shopCtrl.releaseInsectToWild(current, instanceId);
    this.saveStore.writeSave(res.nextState);
    return this.buildPayload(res.nextState, res.message);
  }

  /**
   * Fulfill a regular, story chapter, or Tuan Darmawan order.
   */
  public fulfillOrder(orderId: string, instanceId: string): GameSnapshotPayload {
    const current = this.getSnapshot().state;
    const res = this.shopCtrl.fulfillOrder(current, orderId, instanceId);
    this.saveStore.writeSave(res.nextState);
    return this.buildPayload(res.nextState, res.message);
  }

  /**
   * Reject Tuan Darmawan's moral offer to preserve conservation alignment.
   */
  public rejectDarmawan(): GameSnapshotPayload {
    const current = this.getSnapshot().state;
    const res = this.shopCtrl.rejectDarmawanOffer(current);
    this.saveStore.writeSave(res.nextState);
    return this.buildPayload(res.nextState, res.message);
  }

  private readOptionalJson(relPath: string, label: string): unknown | null {
    const fullPath = join(this.workspaceRoot, relPath);
    if (!existsSync(fullPath)) return null;
    try {
      return JSON.parse(readFileSync(fullPath, "utf-8"));
    } catch (err) {
      this.logger.log("warn", `Failed to parse ${label}; using client defaults`, {
        reason: err instanceof Error ? err.message : String(err),
      });
      return null;
    }
  }

  /**
   * Return loaded Wingspan, multi-pose manifest, habitat layout, and NPC visual metadata for client rendering.
   */
  public getVisualCatalog(): WingspanRigRegistry & {
    readonly spriteManifest: unknown | null;
    readonly habitatLayout: unknown | null;
  } {
    const spriteManifest = this.readOptionalJson(join("assets", "sprites", "manifest.json"), "sprite manifest");
    const habitatLayout = this.readOptionalJson(join("data", "terrarium_habitat.json"), "habitat layout");
    return { ...this.rigs, spriteManifest, habitatLayout };
  }

  private buildPayload(state: GameSaveState, message: string): GameSnapshotPayload {
    const progress = state.storyProgress ?? DEFAULT_STORY_PROGRESS;
    const activeStoryChapter = getActiveStoryChapter(this.storyScript, progress);
    const showDarmawan =
      progress.darmawanUnlocked && progress.darmawanResolvedChoice === null;

    return {
      state,
      species: Array.from(this.registry.speciesById.values()),
      activeStoryChapter,
      darmawanDilemma: showDarmawan ? this.storyScript.darmawanDilemma : null,
      regularOrders: state.regularOrders ?? [],
      message,
    };
  }
}
