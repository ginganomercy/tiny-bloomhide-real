import { describe, it } from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";

const ROOT_DIR = process.cwd();

describe("Sprint 13: Safe-Area Notch, Viewport Aspect-Ratio Scaling & Universal Button Micro-Feedback", () => {
  it("should register MobileSafeAreaService autoload in project.godot and configure display stretch", () => {
    const projectGodot = fs.readFileSync(
      path.join(ROOT_DIR, "godot/project.godot"),
      "utf-8"
    );
    assert.ok(
      projectGodot.includes('MobileSafeAreaService="*res://scripts/services/MobileSafeAreaService.gd"'),
      "project.godot must register MobileSafeAreaService autoload"
    );
    assert.ok(
      projectGodot.includes('window/stretch/mode="canvas_items"'),
      "project.godot must use canvas_items stretch mode"
    );
    assert.ok(
      projectGodot.includes('window/stretch/aspect="expand"'),
      "project.godot must use expand stretch aspect for multi-aspect screens"
    );
  });

  it("should implement MobileSafeAreaService with dynamic insets, simulated notch, and touch micro-animations", () => {
    const safeServiceGd = fs.readFileSync(
      path.join(ROOT_DIR, "godot/scripts/services/MobileSafeAreaService.gd"),
      "utf-8"
    );
    assert.ok(safeServiceGd.includes("DEFAULT_BASE_MARGIN_LEFT"), "Missing DEFAULT_BASE_MARGIN_LEFT constant");
    assert.ok(safeServiceGd.includes("BUTTON_PRESS_SCALE"), "Missing BUTTON_PRESS_SCALE constant");
    assert.ok(safeServiceGd.includes("BUTTON_NORMAL_SCALE"), "Missing BUTTON_NORMAL_SCALE constant");
    assert.ok(safeServiceGd.includes("ANIMATION_DURATION_SEC"), "Missing ANIMATION_DURATION_SEC constant");
    assert.ok(safeServiceGd.includes("apply_safe_area_to_margin"), "Missing apply_safe_area_to_margin method");
    assert.ok(safeServiceGd.includes("set_simulated_notch"), "Missing set_simulated_notch method");
    assert.ok(safeServiceGd.includes("register_touch_feedback"), "Missing register_touch_feedback method");
    assert.ok(safeServiceGd.includes("UI_TAP"), "Touch feedback must play UI_TAP SFX");
  });

  it("should implement pinch-to-zoom, pan clamping, and selection halo in TerrariumSceneController", () => {
    const terrariumGd = fs.readFileSync(
      path.join(ROOT_DIR, "godot/scripts/scenes/terrarium/TerrariumSceneController.gd"),
      "utf-8"
    );
    assert.ok(terrariumGd.includes("MIN_ZOOM_LEVEL"), "Missing MIN_ZOOM_LEVEL constant");
    assert.ok(terrariumGd.includes("MAX_ZOOM_LEVEL"), "Missing MAX_ZOOM_LEVEL constant");
    assert.ok(terrariumGd.includes("ZOOM_SMOOTH_SPEED"), "Missing ZOOM_SMOOTH_SPEED constant");
    assert.ok(terrariumGd.includes("InputEventScreenTouch"), "Missing InputEventScreenTouch handling");
    assert.ok(terrariumGd.includes("InputEventScreenDrag"), "Missing InputEventScreenDrag handling");
    assert.ok(terrariumGd.includes("_clamp_camera_target"), "Missing _clamp_camera_target boundary clamping");
    assert.ok(terrariumGd.includes("apply_safe_area_to_margin"), "Terrarium must apply safe area margins");

    const creatureGd = fs.readFileSync(
      path.join(ROOT_DIR, "godot/scripts/entities/InsectCreature2D.gd"),
      "utf-8"
    );
    assert.ok(creatureGd.includes("selection_ring"), "InsectCreature2D must have selection_ring halo");
    assert.ok(creatureGd.includes("halo_pulse"), "Selection halo must have organic breathing pulse");
  });

  it("should provide headless Godot verification script integration/test_mobile_ux_safe_area.gd", () => {
    const verifierPath = path.join(
      ROOT_DIR,
      "godot/scripts/tests/integration/test_mobile_ux_safe_area.gd"
    );
    assert.ok(fs.existsSync(verifierPath), "integration/test_mobile_ux_safe_area.gd must exist");
    const content = fs.readFileSync(verifierPath, "utf-8");
    assert.ok(content.includes("test_mobile_ux_safe_area"), "Verifier header comment missing");
  });
});
