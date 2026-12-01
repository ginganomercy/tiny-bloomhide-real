import { readFileSync } from "node:fs";
import { CustomerOrder, EcologyTag, RarityTier } from "../domain/models/GameModels";

export interface StoryChapterSpec {
  readonly chapterId: string;
  readonly dayRequired: number;
  readonly npcId: string;
  readonly npcName: string;
  readonly npcRole: string;
  readonly headline: string;
  readonly dialogueIntro: string;
  readonly dialogueComplete: string;
  readonly order: {
    readonly orderId: string;
    readonly customerName: string;
    readonly isNarrativeVip: boolean;
    readonly isDarmawanOffer: boolean;
    readonly requiredTags: readonly EcologyTag[];
    readonly minRarity: RarityTier;
    readonly exactSpeciesId: string | null;
  };
  readonly rewardBonusCoins: number;
  readonly rewardDietTag?: string;
  readonly terrariumSlotUpgrade?: number;
  readonly unlockDarmawanDilemma?: boolean;
}

export interface DarmawanDilemmaSpec {
  readonly eventId: string;
  readonly speakerName: string;
  readonly speakerRole: string;
  readonly prompt: string;
  readonly acceptLabel: string;
  readonly rejectLabel: string;
  readonly rejectAlignmentBonus: number;
}

export interface ActStoryScript {
  readonly schemaVersion: number;
  readonly actId: string;
  readonly title: string;
  readonly chapters: readonly StoryChapterSpec[];
  readonly darmawanDilemma: DarmawanDilemmaSpec;
}

export interface StoryProgressState {
  readonly currentDay: number;
  readonly completedChapterIds: readonly string[];
  readonly npcTrust: Readonly<Record<string, number>>;
  readonly darmawanResolvedChoice: "ACCEPTED" | "REJECTED" | null;
  readonly darmawanUnlocked: boolean;
}

/**
 * Load and validate Act I story script from JSON file.
 *
 * @param jsonPath Absolute or workspace-relative path to act1_vertical_slice.json.
 * @returns Parsed ActStoryScript.
 */
export function loadActStoryScript(jsonPath: string): ActStoryScript {
  const raw = readFileSync(jsonPath, "utf-8");
  const parsed = JSON.parse(raw) as ActStoryScript;
  if (!Array.isArray(parsed.chapters) || parsed.chapters.length === 0) {
    throw new Error("Story script must contain at least one chapter");
  }
  return parsed;
}

/**
 * Determine which story chapter is currently active for the player's day and completion flags.
 */
export function getActiveStoryChapter(
  script: ActStoryScript,
  progress: StoryProgressState
): StoryChapterSpec | null {
  for (const ch of script.chapters) {
    const isDone = progress.completedChapterIds.includes(ch.chapterId);
    if (!isDone && progress.currentDay >= ch.dayRequired) {
      return ch;
    }
  }
  return null;
}

/**
 * Build Tuan Darmawan's moral offer as a CustomerOrder when unlocked.
 */
export function buildDarmawanOrder(dilemma: DarmawanDilemmaSpec): CustomerOrder {
  return {
    orderId: dilemma.eventId,
    customerName: dilemma.speakerName,
    isNarrativeVip: true,
    isDarmawanOffer: true,
    requiredTags: [],
    minRarity: "RARE",
    exactSpeciesId: null,
  };
}
