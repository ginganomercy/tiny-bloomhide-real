import { describe, it } from "node:test";
import assert from "node:assert/strict";
import { mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";
import { GameServerFacade } from "../../src/application/GameServerFacade";
import { RandomSource } from "../../src/domain/BreedingResolver";

const WORKSPACE_ROOT = resolve(__dirname, "../../..");

function makeFixedRng(val: number): RandomSource {
  return { next: () => val };
}

describe("Sprint 2 & 3 End-to-End Vertical Slice Facade", () => {
  it("should progress Day 1 to Day 3 story, unlock diet & capacity upgrades, and trigger Darmawan dilemma", () => {
    const tempDir = mkdtempSync(join(tmpdir(), "amber-facade-"));
    try {
      const savePath = join(tempDir, "player_save.json");
      const facade = new GameServerFacade(WORKSPACE_ROOT, savePath, makeFixedRng(0.2));

      // Day 1: Starter butterfly fulfills Bu Sekar POLLINATOR chapter
      const day1 = facade.getSnapshot();
      assert.equal(day1.state.storyProgress?.currentDay, 1);
      assert.equal(day1.activeStoryChapter?.chapterId, "DAY_1_SEKAR_POLLINATORS");

      const starterBf = day1.state.insects.find((i) => i.speciesId === "MDW_01")!;
      const afterDay1 = facade.fulfillOrder(day1.activeStoryChapter!.order.orderId, starterBf.instanceId);
      assert.equal(afterDay1.state.storyProgress?.currentDay, 2);
      assert.ok(afterDay1.state.unlockedDiets?.includes("ORCHID_PINK_MORPH"));
      assert.equal(afterDay1.activeStoryChapter?.chapterId, "DAY_2_BRAM_HOLLOW");

      // Day 2: Capture a Mossy Hollow DECOMPOSER with UNCOMMON roll (0.72 -> UNCOMMON in Recovering 48%)
      const uncomFacade = new GameServerFacade(WORKSPACE_ROOT, savePath, makeFixedRng(0.72));
      const afterExp = uncomFacade.runExpedition("MOSSY_HOLLOW", "DECOMPOSER");
      const caught = afterExp.state.insects[afterExp.state.insects.length - 1]!;
      assert.equal(caught.rarity, "UNCOMMON");

      // Grow juvenile -> adult via simulation ticks
      const grown = uncomFacade.advanceTime(1200);
      const grownCaught = grown.state.insects.find((i) => i.instanceId === caught.instanceId)!;
      assert.equal(grownCaught.lifecycleStage, "IMAGO");

      const afterDay2 = uncomFacade.fulfillOrder("story-day2-bram", grownCaught.instanceId);
      assert.equal(afterDay2.state.storyProgress?.currentDay, 3);
      assert.equal(afterDay2.state.terrarium?.capacitySlots, 6);
      assert.equal(afterDay2.activeStoryChapter?.chapterId, "DAY_3_MIRA_EVIDENCE");

      // Day 3: Catch RARE Orchid Mantis (0.91 -> RARE in 45% Recovering) and deliver to Dr. Mira
      const rareFacade = new GameServerFacade(WORKSPACE_ROOT, savePath, makeFixedRng(0.91));
      const afterRareExp = rareFacade.runExpedition("ORCHID_MIST_RIDGE", "PREDATOR");
      const rareOrchid = afterRareExp.state.insects[afterRareExp.state.insects.length - 1]!;
      assert.equal(rareOrchid.rarity, "RARE");

      const afterGrow3 = rareFacade.advanceTime(800);
      const afterDay3 = rareFacade.fulfillOrder("story-day3-mira", rareOrchid.instanceId);
      assert.equal(afterDay3.state.storyProgress?.darmawanUnlocked, true);
      assert.ok(afterDay3.darmawanDilemma !== null);

      // Reject Darmawan for True Ending Conservation alignment
      const afterReject = rareFacade.rejectDarmawan();
      assert.equal(afterReject.state.storyProgress?.darmawanResolvedChoice, "REJECTED");
      assert.equal(afterReject.darmawanDilemma, null);
      assert.ok(afterReject.state.conservationAlignment >= 25);
    } finally {
      rmSync(tempDir, { recursive: true, force: true });
    }
  });

  it("should support terrarium breeding, care mist/feed, release to wild, and enforce ad daily cap", () => {
    const tempDir = mkdtempSync(join(tmpdir(), "amber-care-"));
    try {
      const savePath = join(tempDir, "player_save.json");
      const facade = new GameServerFacade(WORKSPACE_ROOT, savePath, makeFixedRng(0.15));

      // Run expedition to get 2nd adult or breed pair after growing starter ORC_01 + 2nd ORC_01
      const s1 = facade.runExpedition("SUNLIT_MEADOW", "POLLINATOR");
      const s2 = facade.advanceTime(1200);
      const adults = s2.state.insects.filter((i) => i.speciesId === "MDW_01" && i.lifecycleStage === "IMAGO");
      assert.equal(adults.length, 2);

      const bred = facade.breedPair(adults[0]!.instanceId, adults[1]!.instanceId);
      const babyEgg = bred.state.insects.find((i) => i.lifecycleStage === "EGG");
      assert.ok(babyEgg !== undefined);

      // Care mist + feed
      const misted = facade.applyCare(babyEgg.instanceId, "MIST");
      const fed = facade.applyCare(babyEgg.instanceId, "FEED", "ORCHID_PINK_MORPH");
      assert.equal(misted.state.coins, bred.state.coins);
      assert.equal(fed.state.coins, bred.state.coins - 35);

      // Test Warmth Lamp Ad Cap (6/day)
      for (let i = 0; i < 6; i++) {
        facade.boostWithAd(babyEgg.instanceId);
      }
      assert.throws(() => facade.boostWithAd(babyEgg.instanceId), /Batas harian Warmth Lamp/);

      // Release adult to restore BiomeVitality
      const beforeVit = facade.getSnapshot().state.biomeVitality.SUNLIT_MEADOW;
      const released = facade.releaseToWild(adults[0]!.instanceId);
      assert.ok(released.state.biomeVitality.SUNLIT_MEADOW > beforeVit);
    } finally {
      rmSync(tempDir, { recursive: true, force: true });
    }
  });
});
