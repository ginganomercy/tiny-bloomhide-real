/**
 * Sprint 59-64 — NPC Narrative Depth & Pixel Chibi Sheet Guardrails
 *
 * Ensures every villager carries deepProfile backstories, dailyChatter, Heart Events,
 * showSpecimen reactions, and that pixel chibi generators stay wired cleanly.
 */

import { describe, it } from "node:test";
import assert from "node:assert/strict";
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";

const ROOT_DIR = process.cwd();
const REQUIRED_NPCS = [
  "NPC_sekar",
  "NPC_bram",
  "NPC_mira",
  "NPC_darmawan",
  "NPC_laksmi",
  "NPC_raka",
];

describe("Sprint 59–64 — Deep NPC Profiles & Pixel Chibi Pipeline", () => {
  it("should provide complete deepProfile backstories, favorite species, dailyChatter >= 3, and >= 2 heartEvents per NPC", () => {
    const raw = JSON.parse(readFileSync(join(ROOT_DIR, "data/overworld_dialogues.json"), "utf8")) as {
      npcs: Record<
        string,
        {
          deepProfile?: {
            personality?: string;
            backstory?: string;
            memoryWithArdi?: string;
            favoriteSpeciesId?: string;
            favoriteLabel?: string;
            dailyChatter?: Array<{ text: string; emotion: string; emote: string }>;
            showSpecimen?: { favorite?: { text: string }; other?: { text: string } };
            heartEvents?: Array<{ eventId: string; minTrust: number; title: string; pages: Array<{ text: string }> }>;
          };
        }
      >;
    };

    for (const npcId of REQUIRED_NPCS) {
      const deep = raw.npcs[npcId]?.deepProfile;
      assert.ok(deep, `${npcId} missing deepProfile`);
      assert.ok(deep!.personality && deep!.personality.length > 12, `${npcId} missing personality`);
      assert.ok(deep!.backstory && deep!.backstory.length > 20, `${npcId} missing backstory`);
      assert.ok(deep!.memoryWithArdi && deep!.memoryWithArdi.length > 20, `${npcId} missing memoryWithArdi`);
      assert.ok(deep!.favoriteSpeciesId && deep!.favoriteSpeciesId.length > 3, `${npcId} missing favoriteSpeciesId`);
      assert.ok(Array.isArray(deep!.dailyChatter) && deep!.dailyChatter.length >= 3, `${npcId} needs >= 3 dailyChatter`);
      assert.ok(deep!.showSpecimen?.favorite?.text && deep!.showSpecimen?.other?.text, `${npcId} missing showSpecimen reactions`);
      assert.ok(Array.isArray(deep!.heartEvents) && deep!.heartEvents.length >= 2, `${npcId} needs >= 2 heartEvents`);
      for (const ev of deep!.heartEvents!) {
        assert.ok(ev.eventId && ev.title && ev.pages.length >= 2, `${npcId} event ${ev.eventId} incomplete`);
      }
    }
  });

  it("should wire native 32x48 build_pixel_chibi_cast.py into build_pixel_overworld_assets.py", () => {
    const helperPath = join(ROOT_DIR, "scripts/pipeline/build_pixel_chibi_cast.py");
    assert.equal(existsSync(helperPath), true, "build_pixel_chibi_cast.py must exist");
    const builderSrc = readFileSync(join(ROOT_DIR, "scripts/pipeline/build_pixel_overworld_assets.py"), "utf8");
    assert.ok(builderSrc.includes("build_chibi_npc_sheet"), "build_pixel_overworld_assets.py must delegate to build_chibi_npc_sheet");
    assert.ok(builderSrc.includes("build_chibi_player_sheet"), "build_pixel_overworld_assets.py must delegate to build_chibi_player_sheet");
  });
});
