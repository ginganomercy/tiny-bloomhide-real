import { describe, it } from "node:test";
import assert from "node:assert/strict";
import { join } from "node:path";
import { existsSync, readFileSync, mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { loadActStoryScript, getActiveStoryChapter } from "../../src/application/StoryDirectorService";
import { DEFAULT_STORY_PROGRESS } from "../../src/application/InitialSaveStateFactory";
import { GameServerFacade } from "../../src/application/GameServerFacade";
import { OrderSettlementService } from "../../src/application/OrderSettlementService";
import { InsectInstance } from "../../src/domain/models/GameModels";

const ROOT_DIR = process.cwd();
const CAMPAIGN_PATH = join(ROOT_DIR, "data/story/campaign_story.json");

describe("Sprint 40 — Multi-Act Campaign Story Script & Progression", () => {
  it("should load campaign_story.json with Prologue, 4 Acts (10 chapters), 7 Diary entries, and Epilogue", () => {
    assert.ok(existsSync(CAMPAIGN_PATH), "data/story/campaign_story.json must exist");
    const raw = JSON.parse(readFileSync(CAMPAIGN_PATH, "utf-8")) as {
      schemaVersion: number;
      prologueSlides: unknown[];
      prologueChoices: unknown[];
      acts: Array<{ actId: string }>;
      chapters: Array<{ chapterId: string; actId: string }>;
      diaryEntries: Array<{ diaryId: string }>;
      epilogue: { title: string; bodyConserver: string; bodyRedeemed: string };
    };

    assert.strictEqual(raw.schemaVersion, 2, "Campaign schemaVersion must be 2");
    assert.strictEqual(raw.prologueSlides.length, 4, "Campaign must include 4 Prologue opening slides");
    assert.ok(raw.prologueChoices.length >= 2, "Prologue must include player focus choices");
    assert.strictEqual(raw.acts.length, 4, "Campaign must define Acts I through IV");
    assert.ok(raw.chapters.length >= 10, "Campaign must span at least 10 story chapters");
    assert.strictEqual(raw.diaryEntries.length, 7, "Campaign must define 7 Grandfather Ardi diary pages");
    assert.ok(raw.epilogue.title.length > 0 && raw.epilogue.bodyConserver.length > 0, "Epilogue branches required");
  });

  it("should maintain Day 1 starting compatibility and progress sequentially across Acts I-IV", () => {
    const script = loadActStoryScript(CAMPAIGN_PATH);
    const ch1 = getActiveStoryChapter(script, DEFAULT_STORY_PROGRESS);
    assert.ok(ch1, "Day 1 must resolve active chapter");
    assert.strictEqual(ch1.chapterId, "DAY_1_SEKAR_POLLINATORS", "Day 1 must begin with Bu Sekar");

    const ch8 = getActiveStoryChapter(script, {
      ...DEFAULT_STORY_PROGRESS,
      currentDay: 8,
      completedChapterIds: script.chapters.slice(0, 7).map((c) => c.chapterId),
    });
    assert.ok(ch8, "Day 8 must unlock Act III Raka expedition chapter");
    assert.strictEqual(ch8.npcId, "NPC_raka", "Chapter 8 must feature NPC_raka");
  });

  it("should settle Act II-III chapters (diets, diaries) and apply Darmawan biome/trust world consequences", () => {
    const script = loadActStoryScript(CAMPAIGN_PATH);
    const tempDir = mkdtempSync(join(tmpdir(), "bloomhide-s45-"));
    try {
      const facade = new GameServerFacade(ROOT_DIR, join(tempDir, "save.json"), { next: () => 0.4 });
      const snap = facade.getSnapshot();
      const speciesMap = new Map(snap.species.map((s) => [s.speciesId, s]));
      const settlement = new OrderSettlementService(speciesMap, script, { next: () => 0.4 });
      const baseState = snap.state;

      const makeAdult = (id: string, speciesId: string, rarity: InsectInstance["rarity"]): InsectInstance => ({
        instanceId: id,
        speciesId,
        rarity,
        morphId: `${speciesId}_DEFAULT`,
        lifecycleStage: "IMAGO",
        stageProgressSec: 0,
        generation: 1,
        purityScore: 80,
        sizeFactor: 1.0,
        lineageLabel: "Test Lineage",
        isWildCaught: false,
        hydration: 90,
        satiety: 90,
        isDormant: false,
        dietMorphAccumulation: {},
        breedCountRemaining: 2,
      });

      const seeded = {
        ...baseState,
        insects: [
          makeAdult("ch5-mrs", "MRS_01", "COMMON"),
          makeAdult("ch7-orc2", "ORC_02", "UNCOMMON"),
          makeAdult("darm-rare", "ORC_01", "RARE"),
        ],
        storyProgress: {
          ...baseState.storyProgress!,
          currentDay: 5,
          completedChapterIds: script.chapters.slice(0, 4).map((c) => c.chapterId),
          darmawanUnlocked: true,
        },
      };

      const afterCh5 = settlement.fulfillOrder(seeded, "story-act2-laksmi", "ch5-mrs");
      assert.ok(afterCh5.nextState.storyProgress?.unlockedDiaryIds?.includes("DIARY_PAGE_4"));
      assert.strictEqual(afterCh5.nextState.storyProgress?.currentDay, 6);

      const ch7Seeded = {
        ...afterCh5.nextState,
        storyProgress: {
          ...afterCh5.nextState.storyProgress!,
          currentDay: 7,
          completedChapterIds: script.chapters.slice(0, 6).map((c) => c.chapterId),
        },
      };
      const afterCh7 = settlement.fulfillOrder(ch7Seeded, "story-act3-mira", "ch7-orc2");
      assert.ok(afterCh7.nextState.unlockedDiets?.includes("AZURE_MIST_MORPH"));
      assert.ok(afterCh7.nextState.storyProgress?.unlockedDiaryIds?.includes("DIARY_PAGE_6"));

      // Reject branch boosts all 5 biomes (+10%) and Mira trust (+2)
      const rejected = settlement.rejectDarmawanOffer(ch7Seeded);
      assert.strictEqual(
        rejected.nextState.biomeVitality.LANTERN_MARSH,
        Math.min(100, ch7Seeded.biomeVitality.LANTERN_MARSH + 10)
      );
      assert.strictEqual(
        rejected.nextState.storyProgress?.npcTrust["NPC_mira"],
        (ch7Seeded.storyProgress?.npcTrust["NPC_mira"] ?? 0) + 2
      );

      // Accept branch reduces all 5 biomes (-5%)
      const accepted = settlement.fulfillOrder(ch7Seeded, "DARMAWAN_PINNED_OFFER", "darm-rare");
      assert.strictEqual(
        accepted.nextState.biomeVitality.LANTERN_MARSH,
        Math.max(0, ch7Seeded.biomeVitality.LANTERN_MARSH - 5)
      );
      assert.strictEqual(accepted.nextState.storyProgress?.darmawanResolvedChoice, "ACCEPTED");

      // Sprint 46: Act IV climax (ORC_01 RARE+) unlocks DIARY_PAGE_7 & epilogueUnlocked
      const act4Seeded = {
        ...rejected.nextState,
        insects: [makeAdult("ch10-orc1", "ORC_01", "RARE")],
        storyProgress: {
          ...rejected.nextState.storyProgress!,
          currentDay: 10,
          completedChapterIds: script.chapters.slice(0, 9).map((c) => c.chapterId),
        },
      };
      const climax = settlement.fulfillOrder(act4Seeded, "story-act4-climax-orc01", "ch10-orc1");
      assert.strictEqual(climax.nextState.storyProgress?.epilogueUnlocked, true);
      assert.ok(climax.nextState.storyProgress?.unlockedDiaryIds?.includes("DIARY_PAGE_7"));
      assert.strictEqual(getActiveStoryChapter(script, climax.nextState.storyProgress!), null);
    } finally {
      rmSync(tempDir, { recursive: true, force: true });
    }
  });
});
