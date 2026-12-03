import {
  BalanceConstants,
  GameSaveState,
  InsectInstance,
  SpeciesDefinition,
  TerrariumEnvironment,
} from "../domain/models/GameModels";
import { canBreed, RandomSource, resolveBreedingOffspring, SYSTEM_RANDOM } from "../domain/BreedingResolver";
import { IAdRewardPort } from "../infrastructure/AdRewardPort";
import { DEFAULT_TERRARIUM } from "./InitialSaveStateFactory";
import {
  applyDietFeed,
  applyMistSpray,
  simulateInsectGrowth,
} from "./TerrariumSimulationService";

const MIST_HYDRATION_GAIN = 35;
const FEED_NUTRITION_GAIN = 40;
const SPECIAL_DIET_COIN_COST = 35;
const WARMTH_LAMP_REDUCTION_RATIO = 0.5;
const MIN_WARMTH_BOOST_SEC = 30;

/** Outcome returned by application session controllers after mutating save state immutably. */
export interface SessionActionResult {
  readonly nextState: GameSaveState;
  readonly message: string;
}

function getTerrarium(state: GameSaveState): TerrariumEnvironment {
  return state.terrarium ?? DEFAULT_TERRARIUM;
}

/**
 * Coordinates terrarium care, metamorphosis simulation, selective breeding, and ad boosts.
 */
export class TerrariumSessionController {
  private readonly speciesById: ReadonlyMap<string, SpeciesDefinition>;
  private readonly balance: BalanceConstants;
  private readonly adPort: IAdRewardPort;
  private readonly rng: RandomSource;

  /**
   * @param speciesById Loaded species registry map.
   * @param balance Named game balance constants.
   * @param adPort Opt-in rewarded ad adapter.
   * @param rng Optional deterministic RNG for testing.
   */
  public constructor(
    speciesById: ReadonlyMap<string, SpeciesDefinition>,
    balance: BalanceConstants,
    adPort: IAdRewardPort,
    rng: RandomSource = SYSTEM_RANDOM
  ) {
    this.speciesById = speciesById;
    this.balance = balance;
    this.adPort = adPort;
    this.rng = rng;
  }

  /**
   * Advance growth for all insects inside the terrarium by elapsed seconds.
   */
  public tickSimulation(state: GameSaveState, elapsedSec: number): SessionActionResult {
    const env = getTerrarium(state);
    let adultReached = 0;

    const updatedInsects = state.insects.map((inst) => {
      const def = this.speciesById.get(inst.speciesId);
      if (def === undefined) return inst;
      const next = simulateInsectGrowth(inst, def, env, elapsedSec, this.balance);
      if (inst.lifecycleStage !== "IMAGO" && next.lifecycleStage === "IMAGO") {
        adultReached += 1;
      }
      return next;
    });

    const msg =
      adultReached > 0
        ? `${adultReached} serangga baru saja mencapai fase dewasa (Imago)!`
        : `Simulasi waktu +${Math.round(elapsedSec)} detik selesai.`;

    return {
      nextState: {
        ...state,
        insects: updatedInsects,
        lastActiveEpochSec: state.lastActiveEpochSec + Math.max(0, Math.round(elapsedSec)),
      },
      message: msg,
    };
  }

  /**
   * Mist a specific terrarium specimen to restore hydration.
   */
  public careMist(state: GameSaveState, instanceId: string): SessionActionResult {
    const target = state.insects.find((i) => i.instanceId === instanceId);
    if (target === undefined) {
      throw new Error(`Specimen ${instanceId} not found in terrarium`);
    }

    const updated = applyMistSpray(target, MIST_HYDRATION_GAIN);
    return {
      nextState: {
        ...state,
        insects: state.insects.map((i) => (i.instanceId === instanceId ? updated : i)),
      },
      message: `Embun disemprotkan: hidrasi kini ${Math.round(updated.hydration)}%.`,
    };
  }

  /**
   * Feed a specimen standard food (free) or special diet morph food (costs coins).
   */
  public careFeed(state: GameSaveState, instanceId: string, dietMorphTag: string | null): SessionActionResult {
    const target = state.insects.find((i) => i.instanceId === instanceId);
    if (target === undefined) {
      throw new Error(`Specimen ${instanceId} not found in terrarium`);
    }

    const isSpecialDiet = dietMorphTag !== null && dietMorphTag.length > 0;
    const cost = isSpecialDiet ? SPECIAL_DIET_COIN_COST : 0;
    if (state.coins < cost) {
      throw new Error(`Koin tidak cukup untuk pakan khusus (butuh ${cost} Koin).`);
    }

    const updated = applyDietFeed(target, FEED_NUTRITION_GAIN, dietMorphTag);
    return {
      nextState: {
        ...state,
        coins: state.coins - cost,
        insects: state.insects.map((i) => (i.instanceId === instanceId ? updated : i)),
      },
      message: isSpecialDiet
        ? `Pakan ${dietMorphTag} diberikan (-${cost} Koin).`
        : `Pakan standar diberikan: kenyang ${Math.round(updated.satiety)}%.`,
    };
  }

  /**
   * Breed two compatible adult specimens if terrarium slot capacity allows.
   */
  public breedPair(state: GameSaveState, parentAId: string, parentBId: string): SessionActionResult {
    const env = getTerrarium(state);
    if (state.insects.length >= env.capacitySlots) {
      throw new Error(`Terarium penuh (${state.insects.length}/${env.capacitySlots} slot). Jual atau lepas liar dulu.`);
    }

    const parentA = state.insects.find((i) => i.instanceId === parentAId);
    const parentB = state.insects.find((i) => i.instanceId === parentBId);
    if (parentA === undefined || parentB === undefined) {
      throw new Error("Induk kawin tidak ditemukan di terarium.");
    }
    if (!canBreed(parentA, parentB)) {
      throw new Error("Kedua induk harus spesies sama, fase dewasa (Imago), aktif, dan sisa breed > 0.");
    }

    const species = this.speciesById.get(parentA.speciesId);
    if (species === undefined) {
      throw new Error(`Species definition missing for ${parentA.speciesId}`);
    }

    const outcome = resolveBreedingOffspring(
      parentA,
      parentB,
      species,
      env,
      state.pityCounters,
      this.balance,
      this.rng
    );

    const nextInsects: InsectInstance[] = state.insects.map((i) => {
      if (i.instanceId === parentA.instanceId) return outcome.updatedParentA;
      if (i.instanceId === parentB.instanceId) return outcome.updatedParentB;
      return i;
    });
    nextInsects.push(outcome.offspring);

    return {
      nextState: {
        ...state,
        pityCounters: outcome.nextPity,
        insects: nextInsects,
      },
      message: `Telur baru menetas potensi ${outcome.offspring.rarity} (${outcome.offspring.morphId})!`,
    };
  }

  /**
   * Apply opt-in Warmth Lamp rewarded ad boost to cut remaining stage growth time by 50%.
   */
  public boostMetamorphosisWithAd(state: GameSaveState, instanceId: string): SessionActionResult {
    const target = state.insects.find((i) => i.instanceId === instanceId);
    if (target === undefined) {
      throw new Error(`Specimen ${instanceId} not found`);
    }
    if (target.lifecycleStage === "IMAGO" || target.lifecycleStage === "ELDER") {
      throw new Error("Spesimen sudah dewasa; tidak perlu Warmth Lamp.");
    }

    const species = this.speciesById.get(target.speciesId);
    if (species === undefined) {
      throw new Error(`Species ${target.speciesId} not found`);
    }

    const adsToday = state.adsWatchedToday ?? 0;
    const adRes = this.adPort.requestWarmthLampBoost(adsToday, this.balance.AD_SKIP_DAILY_CAP);
    if (!adRes.granted) {
      throw new Error(adRes.reason ?? "Warmth Lamp tidak tersedia.");
    }

    const stageDur =
      target.lifecycleStage === "EGG"
        ? species.growthSeconds.egg
        : target.lifecycleStage === "JUVENILE"
          ? species.growthSeconds.juvenile
          : species.growthSeconds.pupa;

    const remaining = Math.max(0, stageDur - target.stageProgressSec);
    const boostSec = Math.max(
      MIN_WARMTH_BOOST_SEC,
      Math.round(remaining * WARMTH_LAMP_REDUCTION_RATIO)
    );
    const grown = simulateInsectGrowth(target, species, getTerrarium(state), boostSec, this.balance);

    return {
      nextState: {
        ...state,
        adsWatchedToday: adsToday + 1,
        insects: state.insects.map((i) => (i.instanceId === instanceId ? grown : i)),
      },
      message: `Warmth Lamp aktif (-50% waktu fase, sisa kuota hari ini: ${adRes.remainingToday}x).`,
    };
  }

  /**
   * Adjust terrarium temperature and humidity controls.
   */
  public updateEnvironment(state: GameSaveState, tempC: number, humidityPct: number): SessionActionResult {
    const env = getTerrarium(state);
    return {
      nextState: {
        ...state,
        terrarium: {
          ...env,
          tempC,
          humidityPct,
        },
      },
      message: `Iklim terarium diatur ke ${tempC}°C / ${humidityPct}%.`,
    };
  }
}
