import { describe, it } from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";

const ROOT_DIR = process.cwd();

describe("Sprint 12: Acoustic Audio, Mobile UX Polish, Export Presets & E2E", () => {
  it("should register AudioFeedbackService autoload, export_presets.cfg, release checklist, and Sprint 12 E2E script", () => {
    const projectGodot = fs.readFileSync(
      path.join(ROOT_DIR, "godot/project.godot"),
      "utf-8"
    );
    assert.ok(
      projectGodot.includes('AudioFeedbackService="*res://scripts/services/AudioFeedbackService.gd"'),
      "project.godot must register AudioFeedbackService autoload"
    );

    const audioGd = fs.readFileSync(
      path.join(ROOT_DIR, "godot/scripts/services/AudioFeedbackService.gd"),
      "utf-8"
    );
    assert.ok(audioGd.includes("MIN_STEP_SFX_INTERVAL_SEC"), "Missing named step SFX cooldown constant");
    assert.ok(audioGd.includes("SFX_POOL_SIZE"), "Missing named SFX pool constant");
    assert.ok(audioGd.includes("toggle_mute"), "AudioFeedbackService missing toggle_mute()");

    const gsGd = fs.readFileSync(
      path.join(ROOT_DIR, "godot/scripts/services/GameStateService.gd"),
      "utf-8"
    );
    assert.ok(gsGd.includes('"audioSettings"'), "GameStateService must persist audioSettings");

    const exportPresets = fs.readFileSync(
      path.join(ROOT_DIR, "godot/export_presets.cfg"),
      "utf-8"
    );
    assert.ok(exportPresets.includes('platform="Windows Desktop"'), "Missing Windows Desktop preset");
    assert.ok(exportPresets.includes('platform="Android"'), "Missing Android preset");
    assert.ok(exportPresets.includes("architectures/arm64-v8a=true"), "Android preset must target arm64-v8a");

    const checklist = fs.readFileSync(
      path.join(ROOT_DIR, "docs/operations/release-checklist.md"),
      "utf-8"
    );
    assert.ok(checklist.includes("TOUCH_TARGET_MIN_PX = 44"), "Release checklist missing 44px touch guideline");
    assert.ok(checklist.includes("integration/test_e2e_journey.gd"), "Release checklist missing E2E verifier");

    const verifier = fs.readFileSync(
      path.join(ROOT_DIR, "godot/scripts/tests/integration/test_e2e_journey.gd"),
      "utf-8"
    );
    assert.ok(verifier.includes("TOUCH_TARGET_MIN_PX"), "Sprint 12 verifier must validate 44px touch targets");
    assert.ok(verifier.includes("SAFE_AREA_EDGE_MARGIN_PX"), "Sprint 12 verifier must validate 12px safe-area");
  });
});
