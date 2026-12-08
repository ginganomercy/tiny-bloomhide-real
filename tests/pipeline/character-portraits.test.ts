/**
 * Sprint 52 — Character Portraits & Bust-Up Pipeline Guardrails
 *
 * Ensures illustrated characters stay high-resolution with generated *_bust.webp variants
 * synchronized to godot/, and prevents build_pixel_overworld_assets.py from overwriting art.
 */

import { describe, it } from "node:test";
import assert from "node:assert/strict";
import { existsSync, readFileSync, statSync } from "node:fs";
import { join } from "node:path";

const ROOT_DIR = process.cwd();
const CHAR_DIR = join(ROOT_DIR, "assets/sprites/characters");
const GODOT_CHAR_DIR = join(ROOT_DIR, "godot/assets/sprites/characters");
const MIN_ILLUSTRATED_CUTOUT_BYTES = 20_000;
const MIN_BUST_BYTES = 15_000;

// All 8 Bold-Ink Chibi characters now carry verified high-resolution AI illustrations & bust-ups.
const ILLUSTRATED_CAST: readonly string[] = [
  "NPC_sekar",
  "NPC_bram",
  "NPC_mira",
  "NPC_laksmi",
  "NPC_raka",
  "NPC_darmawan",
  "NPC_ardi",
  "Player_naturalist",
];

describe("Sprint 48–52 — Character Cutout & Bust Portrait Guardrails", () => {
  it("should preserve high-res *_cutout.webp and *_bust.webp for all illustrated characters", () => {
    for (const id of ILLUSTRATED_CAST) {
      const cutout = join(CHAR_DIR, `${id}_cutout.webp`);
      const bust = join(CHAR_DIR, `${id}_bust.webp`);
      const godotCutout = join(GODOT_CHAR_DIR, `${id}_cutout.webp`);
      const godotBust = join(GODOT_CHAR_DIR, `${id}_bust.webp`);

      assert.ok(existsSync(cutout), `Missing full cutout: ${id}_cutout.webp`);
      assert.ok(existsSync(bust), `Missing bust portrait: ${id}_bust.webp`);
      assert.ok(existsSync(godotCutout), `Missing synced cutout in godot/: ${id}_cutout.webp`);
      assert.ok(existsSync(godotBust), `Missing synced bust in godot/: ${id}_bust.webp`);

      assert.ok(
        statSync(cutout).size > MIN_ILLUSTRATED_CUTOUT_BYTES,
        `${id}_cutout.webp too small (${statSync(cutout).size} bytes) — placeholder regression risk`
      );
      assert.ok(
        statSync(bust).size > MIN_BUST_BYTES,
        `${id}_bust.webp too small (${statSync(bust).size} bytes)`
      );
    }
  });

  it("should protect illustrated portraits from placeholder overwrites in build_pixel_overworld_assets.py", () => {
    const pixelBuilderPath = join(ROOT_DIR, "scripts/pipeline/build_pixel_overworld_assets.py");
    const portraitBuilderPath = join(ROOT_DIR, "scripts/pipeline/build_character_portraits.py");
    assert.ok(existsSync(portraitBuilderPath), "build_character_portraits.py must exist");

    const pixelSrc = readFileSync(pixelBuilderPath, "utf8");
    assert.ok(
      !pixelSrc.includes("def _build_npc_portraits"),
      "build_pixel_overworld_assets.py must not retain placeholder portrait generator"
    );

    const pkg = JSON.parse(readFileSync(join(ROOT_DIR, "package.json"), "utf8")) as {
      scripts: Record<string, string>;
    };
    assert.ok(
      typeof pkg.scripts["build:portraits"] === "string",
      "package.json must expose build:portraits CLI script"
    );
  });

  it("should map valid portrait paths and accent colors in data/overworld_dialogues.json", () => {
    const dlgPath = join(ROOT_DIR, "data/overworld_dialogues.json");
    const parsed = JSON.parse(readFileSync(dlgPath, "utf8")) as {
      npcs: Record<string, { portraitPath: string; bustPortraitPath?: string; accentHex?: string }>;
      castProfiles?: Record<string, { portraitPath: string; bustPortraitPath?: string; accentHex?: string }>;
    };

    for (const [npcId, spec] of Object.entries(parsed.npcs)) {
      assert.ok(
        spec.portraitPath.startsWith("res://assets/sprites/characters/"),
        `${npcId} must use character portraitPath`
      );
      assert.ok(
        typeof spec.bustPortraitPath === "string" && spec.bustPortraitPath.endsWith("_bust.webp"),
        `${npcId} must declare bustPortraitPath`
      );
      assert.ok(
        typeof spec.accentHex === "string" && /^#[0-9A-Fa-f]{6}$/.test(spec.accentHex),
        `${npcId} must declare valid hex accentHex`
      );
      const localCutout = join(ROOT_DIR, spec.portraitPath.replace("res://", ""));
      assert.ok(existsSync(localCutout), `Referenced portrait missing on disk: ${localCutout}`);
    }

    assert.ok(parsed.castProfiles?.["Player_naturalist"], "castProfiles must define Player_naturalist");
    assert.ok(parsed.castProfiles?.["NPC_ardi"], "castProfiles must define NPC_ardi");
  });
});
