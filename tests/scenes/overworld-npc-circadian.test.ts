import assert from "node:assert/strict";
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { describe, it } from "node:test";

const WORKSPACE_ROOT = process.cwd();

describe("Sprint 10: Interactive Overworld NPCs, InkDialogueBox & Circadian Lighting", () => {
  it("should provide OverworldNpc2D, InkDialogueBox, CircadianLighting2D, dialogues JSON, and Sprint 10 verifier", () => {
    for (const rel of [
      "data/overworld_dialogues.json",
      "godot/data/overworld_dialogues.json",
      "godot/scripts/overworld/OverworldNpc2D.gd",
      "godot/scripts/overworld/CircadianLighting2D.gd",
      "godot/scenes/ui/InkDialogueBox.tscn",
      "godot/scripts/overworld/InkDialogueBoxController.gd",
      "godot/scripts/tests/integration/test_overworld_npc_circadian.gd",
    ]) {
      assert.equal(existsSync(join(WORKSPACE_ROOT, rel)), true, `Missing Sprint 10 artifact ${rel}`);
    }

    const dlgData = JSON.parse(readFileSync(join(WORKSPACE_ROOT, "godot/data/overworld_dialogues.json"), "utf-8")) as {
      npcs: Record<string, { displayName: string }>;
    };
    assert.ok(dlgData.npcs["NPC_sekar"]);
    assert.ok(dlgData.npcs["NPC_bram"]);
    assert.ok(dlgData.npcs["NPC_mira"]);
    assert.ok(dlgData.npcs["NPC_darmawan"]);
    assert.ok(dlgData.npcs["NPC_laksmi"]);
    assert.ok(dlgData.npcs["NPC_raka"]);
  });
});
