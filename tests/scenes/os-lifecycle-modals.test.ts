import { describe, it } from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";

const ROOT_DIR = process.cwd();

describe("Sprint 15: Mobile Lifecycle Resilience, Hardware Back Button & Settings Drawer", () => {
  it("should implement OS lifecycle notifications and atomic save in GameStateService", () => {
    const gsPath = path.join(
      ROOT_DIR,
      "godot/scripts/services/GameStateService.gd"
    );
    assert.ok(fs.existsSync(gsPath), "GameStateService.gd must exist");
    const content = fs.readFileSync(gsPath, "utf-8");

    assert.ok(content.includes("NOTIFICATION_APPLICATION_PAUSED"), "Must handle NOTIFICATION_APPLICATION_PAUSED");
    assert.ok(content.includes("NOTIFICATION_APPLICATION_FOCUS_OUT"), "Must handle NOTIFICATION_APPLICATION_FOCUS_OUT");
    assert.ok(content.includes("NOTIFICATION_APPLICATION_FOCUS_IN"), "Must handle NOTIFICATION_APPLICATION_FOCUS_IN");
    assert.ok(content.includes("NOTIFICATION_WM_GO_BACK_REQUEST"), "Must handle NOTIFICATION_WM_GO_BACK_REQUEST");
    assert.ok(content.includes("save_current_state"), "Must provide save_current_state method");
    assert.ok(content.includes("_recalculate_offline_progress"), "Must implement _recalculate_offline_progress");
  });

  it("should support audio ducking on focus loss in AudioFeedbackService", () => {
    const audioPath = path.join(
      ROOT_DIR,
      "godot/scripts/services/AudioFeedbackService.gd"
    );
    assert.ok(fs.existsSync(audioPath), "AudioFeedbackService.gd must exist");
    const content = fs.readFileSync(audioPath, "utf-8");

    assert.ok(content.includes("focus_lost_muted"), "Must declare focus_lost_muted variable");
    assert.ok(content.includes("mute_on_focus_loss"), "Must provide mute_on_focus_loss method");
  });

  it("should provide MobileSettingsModal with audio sliders, control switcher, and FPS toggle", () => {
    const scenePath = path.join(
      ROOT_DIR,
      "godot/scenes/ui/MobileSettingsModal.tscn"
    );
    assert.ok(fs.existsSync(scenePath), "MobileSettingsModal.tscn must exist");
    const sceneContent = fs.readFileSync(scenePath, "utf-8");

    assert.ok(sceneContent.includes("MobileSettingsModalController.gd"), "Must bind MobileSettingsModalController");
    assert.ok(sceneContent.includes("SfxSlider"), "Must contain SfxSlider");
    assert.ok(sceneContent.includes("BgmSlider"), "Must contain BgmSlider");
    assert.ok(sceneContent.includes("ControlModeBtn"), "Must contain ControlModeBtn");
    assert.ok(sceneContent.includes("FpsModeBtn"), "Must contain FpsModeBtn");
    assert.ok(sceneContent.includes("CreditsBtn"), "Must contain CreditsBtn");

    const ctrlPath = path.join(
      ROOT_DIR,
      "godot/scripts/ui/MobileSettingsModalController.gd"
    );
    assert.ok(fs.existsSync(ctrlPath), "MobileSettingsModalController.gd must exist");
    const ctrlContent = fs.readFileSync(ctrlPath, "utf-8");

    assert.ok(ctrlContent.includes("open_modal"), "Must implement open_modal");
    assert.ok(ctrlContent.includes("close_modal"), "Must implement close_modal");
    assert.ok(ctrlContent.includes("_on_fps_mode_pressed"), "Must implement _on_fps_mode_pressed");
  });

  it("should provide QuitConfirmModal before exiting Overworld", () => {
    const scenePath = path.join(
      ROOT_DIR,
      "godot/scenes/ui/QuitConfirmModal.tscn"
    );
    assert.ok(fs.existsSync(scenePath), "QuitConfirmModal.tscn must exist");
    const sceneContent = fs.readFileSync(scenePath, "utf-8");

    assert.ok(sceneContent.includes("QuitConfirmModalController.gd"), "Must bind QuitConfirmModalController");
    assert.ok(sceneContent.includes("ResumeBtn"), "Must contain ResumeBtn");
    assert.ok(sceneContent.includes("QuitBtn"), "Must contain QuitBtn");
  });

  it("should implement hierarchical back handling across all major scenes", () => {
    const owCtrl = fs.readFileSync(
      path.join(ROOT_DIR, "godot/scripts/overworld/OverworldController.gd"),
      "utf-8"
    );
    assert.ok(owCtrl.includes("handle_back_request"), "OverworldController must implement handle_back_request");
    assert.ok(owCtrl.includes("_unhandled_input"), "OverworldController must implement _unhandled_input");

    const terrariumCtrl = fs.readFileSync(
      path.join(ROOT_DIR, "godot/scripts/scenes/terrarium/TerrariumSceneController.gd"),
      "utf-8"
    );
    assert.ok(terrariumCtrl.includes("handle_back_request"), "TerrariumSceneController must implement handle_back_request");

    const catalogCtrl = fs.readFileSync(
      path.join(ROOT_DIR, "godot/scripts/scenes/catalog/CollectionCatalogController.gd"),
      "utf-8"
    );
    assert.ok(catalogCtrl.includes("handle_back_request"), "CollectionCatalogController must implement handle_back_request");

    const shopCtrl = fs.readFileSync(
      path.join(ROOT_DIR, "godot/scripts/scenes/breeding/BreedingShopController.gd"),
      "utf-8"
    );
    assert.ok(shopCtrl.includes("handle_back_request"), "BreedingShopController must implement handle_back_request");
  });

  it("should provide headless Godot test script integration/test_os_lifecycle_modals.gd", () => {
    const verifierPath = path.join(
      ROOT_DIR,
      "godot/scripts/tests/integration/test_os_lifecycle_modals.gd"
    );
    assert.ok(fs.existsSync(verifierPath), "integration/test_os_lifecycle_modals.gd must exist");
  });
});
