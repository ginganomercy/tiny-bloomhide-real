import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import * as fs from 'node:fs';
import * as path from 'node:path';

describe('Sprint 20: Title Screen & Mobile Navigation System', () => {
  const rootDir = process.cwd();
  const titleScenePath = path.join(rootDir, 'godot', 'scenes', 'screens', 'TitleScreen.tscn');
  const titleControllerPath = path.join(rootDir, 'godot', 'scripts', 'scenes', 'title', 'TitleScreenController.gd');
  const gameStateServicePath = path.join(rootDir, 'godot', 'scripts', 'services', 'GameStateService.gd');
  const verifyScriptPath = path.join(rootDir, 'godot', 'scripts', 'tests', 'integration', 'test_title_screen.gd');

  it('should have TitleScreen.tscn defined with required nodes and mobile layout', () => {
    assert.ok(fs.existsSync(titleScenePath), 'TitleScreen.tscn must exist');
    const content = fs.readFileSync(titleScenePath, 'utf-8');

    assert.ok(content.includes('res://scripts/scenes/title/TitleScreenController.gd'), 'Must attach TitleScreenController.gd');
    assert.ok(
      content.includes('res://assets/branding/tiny_bloomhide_emblem_clean.png') ||
      content.includes('res://assets/branding/tiny_bloomhide_full_vertical.png') ||
      content.includes('res://assets/branding/tiny_bloomhide_full_vertical.svg'),
      'Must reference branding logo asset'
    );
    assert.ok(content.includes('res://scenes/ui/MobileSettingsModal.tscn'), 'Must embed MobileSettingsModal');
    assert.ok(content.includes('res://scenes/ui/QuitConfirmModal.tscn'), 'Must embed QuitConfirmModal');

    // Button checks
    const expectedButtons = ['ContinueBtn', 'NewGameBtn', 'CatalogBtn', 'SettingsBtn', 'QuitBtn'];
    for (const btn of expectedButtons) {
      assert.ok(content.includes(`name="${btn}"`), `Must contain button node ${btn}`);
    }

    // Touch height checks (mobile standard >= 44px)
    const minSizeMatches = content.match(/custom_minimum_size = Vector2\(\s*\d+,\s*(\d+)\s*\)/g) || [];
    assert.ok(minSizeMatches.length >= 5, 'Should define custom minimum sizes for menu buttons');
    for (const match of minSizeMatches) {
      const height = parseInt(match.replace(/.*Vector2\(\s*\d+,\s*(\d+)\s*\).*/, '$1'), 10);
      assert.ok(height >= 44, `Button touch target height (${height}px) must be >= 44px`);
    }

    // Modal and overlay checks
    assert.ok(content.includes('name="NewGameConfirmModal"'), 'Must contain NewGameConfirmModal');
    assert.ok(content.includes('name="FadeOverlay"'), 'Must contain FadeOverlay');
    assert.ok(content.includes('name="VersionLabel"'), 'Must contain VersionLabel');
  });

  it('should have TitleScreenController.gd with mascot breathing and mobile navigation logic', () => {
    assert.ok(fs.existsSync(titleControllerPath), 'TitleScreenController.gd must exist');
    const content = fs.readFileSync(titleControllerPath, 'utf-8');

    // Signal definitions
    assert.ok(content.includes('signal scene_transition_started'), 'Must emit scene_transition_started');
    assert.ok(content.includes('signal modal_opened'), 'Must emit modal_opened');
    assert.ok(content.includes('signal modal_closed'), 'Must emit modal_closed');

    // Route target constants
    assert.ok(content.includes('OVERWORLD_SCENE_PATH := "res://scenes/screens/OverworldWorld.tscn"'), 'Must define Overworld route');
    assert.ok(content.includes('CATALOG_SCENE_PATH := "res://scenes/screens/CollectionCatalog.tscn"'), 'Must define Catalog route');

    // Mascot breathing tween
    assert.ok(content.includes('_start_mascot_breathing'), 'Must implement _start_mascot_breathing');
    assert.ok(content.includes('BREATHING_SCALE_TARGET'), 'Must define breathing target scale');
    assert.ok(content.includes('set_loops()'), 'Breathing tween must loop infinitely');

    // Save-state gating
    assert.ok(content.includes('_update_save_availability'), 'Must implement save availability check');
    assert.ok(content.includes('has_saved_game'), 'Must query has_saved_game from GameStateService');

    // Android hardware back (ui_cancel)
    assert.ok(content.includes('ui_cancel'), 'Must handle hardware back / ui_cancel action');
    assert.ok(content.includes('_unhandled_input'), 'Must implement _unhandled_input');

    // Modal handlers
    assert.ok(content.includes('_on_settings_pressed'), 'Must implement _on_settings_pressed');
    assert.ok(content.includes('_on_quit_pressed'), 'Must implement _on_quit_pressed');
    assert.ok(content.includes('_on_new_game_pressed'), 'Must implement _on_new_game_pressed');
  });

  it('should have GameStateService updated with has_saved_game query method', () => {
    assert.ok(fs.existsSync(gameStateServicePath), 'GameStateService.gd must exist');
    const content = fs.readFileSync(gameStateServicePath, 'utf-8');

    assert.ok(content.includes('func has_saved_game() -> bool:'), 'Must provide has_saved_game() method');
    assert.ok(content.includes('_save_file_existed'), 'Must track _save_file_existed state');
  });

  it('should have Godot headless verification suite integration/test_title_screen.gd', () => {
    assert.ok(fs.existsSync(verifyScriptPath), 'integration/test_title_screen.gd must exist');
    const content = fs.readFileSync(verifyScriptPath, 'utf-8');

    assert.ok(content.includes('_test_scene_instantiation'), 'Must test scene instantiation');
    assert.ok(content.includes('_test_node_structure_and_touch_sizes'), 'Must test touch sizes');
    assert.ok(content.includes('_test_save_detection_flow'), 'Must test save detection flow');
    assert.ok(content.includes('_test_modal_flows_and_back_handling'), 'Must test modals and back action');
  });
});
