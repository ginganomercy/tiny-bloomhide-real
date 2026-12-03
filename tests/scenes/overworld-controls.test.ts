import { describe, it } from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";

const ROOT_DIR = process.cwd();

describe("Sprint 14: Mobile Overworld Navigation (Floating Joystick & Ecological Compass)", () => {
  it("should implement MobileDPadOverlayController with DPAD_FIXED and JOYSTICK_FLOATING modes", () => {
    const ctrlPath = path.join(
      ROOT_DIR,
      "godot/scripts/ui/MobileDPadOverlayController.gd"
    );
    assert.ok(fs.existsSync(ctrlPath), "MobileDPadOverlayController.gd must exist");
    const content = fs.readFileSync(ctrlPath, "utf-8");

    assert.ok(content.includes("ControlMode"), "Must declare ControlMode enum");
    assert.ok(content.includes("DPAD_FIXED"), "Must support DPAD_FIXED mode");
    assert.ok(content.includes("JOYSTICK_FLOATING"), "Must support JOYSTICK_FLOATING mode");
    assert.ok(content.includes("JOYSTICK_MAX_RADIUS"), "Must define JOYSTICK_MAX_RADIUS constant");
    assert.ok(content.includes("direction_changed"), "Must emit direction_changed signal");
    assert.ok(content.includes("mode_changed"), "Must emit mode_changed signal");
    assert.ok(content.includes("toggle_control_mode"), "Must have toggle_control_mode method");
  });

  it("should configure MobileDPadOverlay.tscn with FloatingJoystickRoot and ModeToggleBtn", () => {
    const scenePath = path.join(
      ROOT_DIR,
      "godot/scenes/ui/MobileDPadOverlay.tscn"
    );
    assert.ok(fs.existsSync(scenePath), "MobileDPadOverlay.tscn must exist");
    const content = fs.readFileSync(scenePath, "utf-8");

    assert.ok(content.includes("MobileDPadOverlayController.gd"), "Scene must bind MobileDPadOverlayController");
    assert.ok(content.includes("ModeToggleBtn"), "Scene must have ModeToggleBtn");
    assert.ok(content.includes("FloatingJoystickRoot"), "Scene must have FloatingJoystickRoot");
    assert.ok(content.includes("JoystickBase"), "Scene must have JoystickBase");
    assert.ok(content.includes("JoystickKnob"), "Scene must have JoystickKnob");
  });

  it("should persist joystickMode in GameStateService controlSettings", () => {
    const gsPath = path.join(
      ROOT_DIR,
      "godot/scripts/services/GameStateService.gd"
    );
    const content = fs.readFileSync(gsPath, "utf-8");

    assert.ok(content.includes('"controlSettings"'), "GameStateService must initialize controlSettings");
    assert.ok(content.includes("get_control_settings"), "Must provide get_control_settings method");
    assert.ok(content.includes("set_joystick_mode"), "Must provide set_joystick_mode method");
  });

  it("should display Ecological Compass with octant direction in OverworldWorld HUD", () => {
    const owScene = fs.readFileSync(
      path.join(ROOT_DIR, "godot/scenes/screens/OverworldWorld.tscn"),
      "utf-8"
    );
    assert.ok(owScene.includes("CompassBadge"), "OverworldWorld must have CompassBadge");
    assert.ok(owScene.includes("CompassLabel"), "OverworldWorld must have CompassLabel");

    const owCtrl = fs.readFileSync(
      path.join(ROOT_DIR, "godot/scripts/overworld/OverworldController.gd"),
      "utf-8"
    );
    assert.ok(owCtrl.includes("_update_ecological_compass"), "Must implement _update_ecological_compass");
    assert.ok(owCtrl.includes("DOOR_TERRARIUM"), "Compass must target DOOR_TERRARIUM entrance");
    assert.ok(owCtrl.includes("▲"), "Compass must compute cardinal arrows");
  });

  it("should provide encounter capture screen shake and rare gold sparkles", () => {
    const modalScene = fs.readFileSync(
      path.join(ROOT_DIR, "godot/scenes/ui/OverworldEncounterModal.tscn"),
      "utf-8"
    );
    assert.ok(modalScene.includes("GoldSparkles"), "OverworldEncounterModal must have GoldSparkles");

    const modalCtrl = fs.readFileSync(
      path.join(ROOT_DIR, "godot/scripts/overworld/OverworldEncounterModalController.gd"),
      "utf-8"
    );
    assert.ok(modalCtrl.includes("_trigger_micro_shake"), "Controller must implement _trigger_micro_shake");
    assert.ok(modalCtrl.includes("gold_sparkles"), "Controller must trigger gold_sparkles on rare captures");
  });

  it("should provide headless Godot test script integration/test_overworld_controls.gd", () => {
    const verifierPath = path.join(
      ROOT_DIR,
      "godot/scripts/tests/integration/test_overworld_controls.gd"
    );
    assert.ok(fs.existsSync(verifierPath), "integration/test_overworld_controls.gd must exist");
  });
});
