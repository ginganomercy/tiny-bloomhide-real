/**
 * Focused unit tests for Sprint 28 application helper decomposition:
 * - InitialSaveStateFactory
 * - ExpeditionEncounterResolver
 * - OrderSettlementService
 */

import { describe, it } from "node:test";
import assert from "node:assert/strict";
import { join } from "node:path";
import { loadSpeciesRegistryFromFile } from "../../src/domain/RegistryLoader";
import { loadActStoryScript } from "../../src/application/StoryDirectorService";
import { createInitialSaveState, INITIAL_COINS } from "../../src/application/InitialSaveStateFactory";
import { ExpeditionEncounterResolver } from "../../src/application/ExpeditionEncounterResolver";
import { OrderSettlementService } from "../../src/application/OrderSettlementService";
import { RandomSource } from "../../src/domain/BreedingResolver";

const WORKSPACE_ROOT = process.cwd();

function makeDeterministicRng(value: number): RandomSource {
  return { next: () => value };
}

describe("Sprint 28 — Application Decomposition Helpers", () => {
  const registry = loadSpeciesRegistryFromFile(join(WORKSPACE_ROOT, "data/species_registry.xml"));
  const storyScript = loadActStoryScript(join(WORKSPACE_ROOT, "data/story/act1_vertical_slice.json"));

  it("should bootstrap Day 1 save state cleanly via InitialSaveStateFactory", () => {
    const orderSvc = new OrderSettlementService(
      registry.speciesById,
      storyScript,
      makeDeterministicRng(0.25)
    );
    const save = createInitialSaveState((s) => orderSvc.ensureRegularOrders(s));

    assert.equal(save.coins, INITIAL_COINS);
    assert.equal(save.insects.length, 2);
    assert.equal(save.regularOrders?.length, 2);
    assert.equal(save.storyProgress?.currentDay, 1);
  });

  it("should resolve weighted expeditions and wild releases via ExpeditionEncounterResolver", () => {
    const resolver = new ExpeditionEncounterResolver(
      registry.speciesById,
      registry.balance,
      makeDeterministicRng(0.2)
    );
    const orderSvc = new OrderSettlementService(
      registry.speciesById,
      storyScript,
      makeDeterministicRng(0.2)
    );
    const state = createInitialSaveState((s) => orderSvc.ensureRegularOrders(s));

    const caught = resolver.runExpedition(state, "SUNLIT_MEADOW", "POLLINATOR");
    assert.equal(caught.nextState.insects.length, 3);
    assert.ok(caught.nextState.coins < state.coins);

    const adultStarter = state.insects.find((i) => i.lifecycleStage === "IMAGO");
    assert.ok(adultStarter !== undefined, "Starter save must include an adult butterfly");
    const released = resolver.releaseToWild(caught.nextState, adultStarter.instanceId);
    assert.equal(released.nextState.insects.length, 2);
    assert.ok(released.nextState.conservationAlignment > caught.nextState.conservationAlignment);
  });

  it("should reject Tuan Darmawan dilemma cleanly when unlocked via OrderSettlementService", () => {
    const orderSvc = new OrderSettlementService(
      registry.speciesById,
      storyScript,
      makeDeterministicRng(0.1)
    );
    const base = createInitialSaveState((s) => orderSvc.ensureRegularOrders(s));
    const unlocked = {
      ...base,
      storyProgress: {
        ...base.storyProgress!,
        darmawanUnlocked: true,
        darmawanResolvedChoice: null,
      },
    };

    const rejected = orderSvc.rejectDarmawanOffer(unlocked);
    assert.equal(rejected.nextState.storyProgress?.darmawanResolvedChoice, "REJECTED");
    assert.ok(rejected.nextState.conservationAlignment > unlocked.conservationAlignment);
  });
});
