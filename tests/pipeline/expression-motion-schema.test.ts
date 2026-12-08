/**
 * Sprint 53-58 — Hybrid Character Expressions & Insect Motion Schema Guardrails
 *
 * Ensures all 40 expression busts, 7 Citampi emote badges, stylized fallback busts,
 * dialogue mood/emote metadata, and gl_compatibility shaders stay valid and within budget.
 */

import { describe, it } from "node:test";
import assert from "node:assert/strict";
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";

const ROOT_DIR = process.cwd();
const MAX_EXPRESSION_BUNDLE_BYTES = 3_145_728;
const MAX_OVERWORLD_CONTROLLER_LINES = 520;

const VALID_EMOTIONS = new Set([
  "NEUTRAL",
  "HAPPY",
  "EXCITED",
  "WARM",
  "PROUD",
  "WORRIED",
  "SERIOUS",
  "SURPRISED",
  "SAD",
]);

const VALID_EMOTES = new Set([
  "NONE",
  "HEART",
  "SPARKLE",
  "SWEAT",
  "EXCLAIM",
  "QUESTION",
  "IDEA",
  "MUSIC",
]);

const CAST_IDS = [
  "NPC_sekar",
  "NPC_bram",
  "NPC_mira",
  "NPC_laksmi",
  "NPC_raka",
  "Player_naturalist",
  "NPC_darmawan",
  "NPC_ardi",
];

describe("Sprint 53–58 — Character Expressions & Insect Motion Guardrails", () => {
  it("should provide 5 expression WebPs per cast member + 7 emote icons synced to godot/", () => {
    const manifestPath = join(ROOT_DIR, "assets/sprites/manifest.json");
    const manifest = JSON.parse(readFileSync(manifestPath, "utf8")) as {
      expressionAssetsBytes?: number;
      characterExpressions?: Record<string, Record<string, string>>;
      emoteBadges?: Record<string, string>;
    };

    assert.ok(manifest.characterExpressions, "manifest.json must record characterExpressions");
    assert.ok(manifest.emoteBadges, "manifest.json must record emoteBadges");
    assert.ok(
      typeof manifest.expressionAssetsBytes === "number" &&
        manifest.expressionAssetsBytes > 0 &&
        manifest.expressionAssetsBytes <= MAX_EXPRESSION_BUNDLE_BYTES,
      `Expression assets must stay under ${MAX_EXPRESSION_BUNDLE_BYTES} bytes`
    );

    for (const castId of CAST_IDS) {
      const entry = manifest.characterExpressions?.[castId];
      assert.ok(entry, `Missing characterExpressions entry for ${castId}`);
      for (const mood of ["NEUTRAL", "HAPPY", "WORRIED", "SERIOUS", "SURPRISED", "SAD"]) {
        const rel = entry?.[mood];
        assert.ok(rel, `Missing ${castId} mood path for ${mood}`);
        assert.ok(existsSync(join(ROOT_DIR, rel!)), `Missing expression sprite ${rel}`);
        assert.ok(existsSync(join(ROOT_DIR, "godot", rel!)), `Missing synced godot expression sprite ${rel}`);
      }
    }

    for (const emote of ["HEART", "SPARKLE", "SWEAT", "EXCLAIM", "QUESTION", "IDEA", "MUSIC"]) {
      const rel = manifest.emoteBadges?.[emote];
      assert.ok(rel, `Missing emote badge path for ${emote}`);
      assert.ok(existsSync(join(ROOT_DIR, rel!)), `Missing emote sprite ${rel}`);
      assert.ok(existsSync(join(ROOT_DIR, "godot", rel!)), `Missing synced godot emote sprite ${rel}`);
    }
  });

  it("should declare canonical emotion and emote enums across overworld_dialogues.json and campaign_story.json", () => {
    const dlg = JSON.parse(readFileSync(join(ROOT_DIR, "data/overworld_dialogues.json"), "utf8")) as {
      npcs: Record<
        string,
        {
          greetingsMetaByTime?: Record<string, { emotion: string; emote: string; posture?: string }>;
          darmawanReactionsMeta?: Record<string, { emotion: string; emote: string; posture?: string }>;
        }
      >;
    };

    for (const [npcId, spec] of Object.entries(dlg.npcs)) {
      assert.ok(spec.greetingsMetaByTime, `${npcId} missing greetingsMetaByTime`);
      for (const phase of ["DAY", "DUSK", "NIGHT"]) {
        const meta = spec.greetingsMetaByTime?.[phase];
        assert.ok(meta && VALID_EMOTIONS.has(meta.emotion), `${npcId}.${phase} invalid emotion`);
        assert.ok(meta && VALID_EMOTES.has(meta.emote), `${npcId}.${phase} invalid emote`);
      }
      assert.ok(spec.darmawanReactionsMeta, `${npcId} missing darmawanReactionsMeta`);
      for (const choice of ["REJECTED", "ACCEPTED"]) {
        const meta = spec.darmawanReactionsMeta?.[choice];
        assert.ok(meta && VALID_EMOTIONS.has(meta.emotion), `${npcId}.${choice} invalid emotion`);
        assert.ok(meta && VALID_EMOTES.has(meta.emote), `${npcId}.${choice} invalid emote`);
      }
    }

    const campaign = JSON.parse(readFileSync(join(ROOT_DIR, "data/story/campaign_story.json"), "utf8")) as {
      prologueSlides: Array<{ slideId: string; emotion?: string; emote?: string }>;
      chapters: Array<{ chapterId: string; dialoguePageMoods?: Array<{ emotion: string; emote: string }> }>;
    };

    for (const slide of campaign.prologueSlides) {
      assert.ok(slide.emotion && VALID_EMOTIONS.has(slide.emotion), `${slide.slideId} missing valid emotion`);
      assert.ok(slide.emote && VALID_EMOTES.has(slide.emote), `${slide.slideId} missing valid emote`);
    }
    for (const ch of campaign.chapters) {
      assert.ok(Array.isArray(ch.dialoguePageMoods) && ch.dialoguePageMoods.length > 0, `${ch.chapterId} missing dialoguePageMoods`);
      for (const m of ch.dialoguePageMoods!) {
        assert.ok(VALID_EMOTIONS.has(m.emotion), `${ch.chapterId} invalid emotion ${m.emotion}`);
        assert.ok(VALID_EMOTES.has(m.emote), `${ch.chapterId} invalid emote ${m.emote}`);
      }
    }
  });

  it("should enforce gl_compatibility shader rules and OverworldController <= 520 lines", () => {
    for (const shaderRel of [
      "godot/shaders/character_portrait_live.gdshader",
      "godot/shaders/wingspan_creature_rig.gdshader",
    ]) {
      const src = readFileSync(join(ROOT_DIR, shaderRel), "utf8");
      assert.ok(src.includes("TARGET RENDERER: gl_compatibility"), `${shaderRel} missing TARGET RENDERER header`);
      assert.ok(!src.includes("for ("), `${shaderRel} must remain free of dynamic for() loops`);
    }

    const owLines = readFileSync(join(ROOT_DIR, "godot/scripts/overworld/OverworldController.gd"), "utf8").split(/\r?\n/).length;
    assert.ok(
      owLines <= MAX_OVERWORLD_CONTROLLER_LINES,
      `OverworldController.gd exceeded ${MAX_OVERWORLD_CONTROLLER_LINES} lines (${owLines})`
    );
  });
});
