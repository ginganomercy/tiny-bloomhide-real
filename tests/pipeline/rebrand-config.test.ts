import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import * as fs from 'node:fs';
import * as path from 'node:path';

describe('Sprint 21: End-to-End Rebranding & Final Release Wiring', () => {
  const rootDir = process.cwd();
  const projectGodotPath = path.join(rootDir, 'godot', 'project.godot');
  const exportPresetsPath = path.join(rootDir, 'godot', 'export_presets.cfg');
  const speciesRegistryPath = path.join(rootDir, 'data', 'species_registry.xml');
  const entomologyAtlasPath = path.join(rootDir, 'data', 'entomology_atlas.json');
  const packageJsonPath = path.join(rootDir, 'package.json');
  const titleScreenPath = path.join(rootDir, 'godot', 'scenes', 'screens', 'TitleScreen.tscn');
  const verifyScriptPath = path.join(rootDir, 'godot', 'scripts', 'tests', 'integration', 'test_rebrand_e2e.gd');

  it('should update project.godot to Tiny Bloomhide identity and TitleScreen entry point', () => {
    assert.ok(fs.existsSync(projectGodotPath), 'project.godot must exist');
    const content = fs.readFileSync(projectGodotPath, 'utf-8');
    assert.ok(content.includes('config/name="Tiny Bloomhide"'), 'project.godot app name must be Tiny Bloomhide');
    assert.ok(content.includes('run/main_scene="res://scenes/screens/TitleScreen.tscn"'), 'main scene must be TitleScreen.tscn');
    assert.ok(content.includes('window/handheld/orientation=4'), 'project.godot must lock SENSOR_LANDSCAPE (4)');
    assert.ok(
      content.includes('naturalis') || content.includes('Kecil'),
      'project.godot description must reflect Tiny Bloomhide theme'
    );
  });

  it('should update export_presets.cfg product names and Android package ID', () => {
    assert.ok(fs.existsSync(exportPresetsPath), 'export_presets.cfg must exist');
    const content = fs.readFileSync(exportPresetsPath, 'utf-8');
    assert.ok(content.includes('Tiny Bloomhide'), 'export_presets.cfg must contain Tiny Bloomhide product name');
    assert.ok(content.includes('org.tinybloomhide.game'), 'Android package must be org.tinybloomhide.game');
    assert.ok(content.includes('TinyBloomhide.apk'), 'APK export path must use TinyBloomhide.apk');
    assert.ok(content.includes('TinyBloomhide.aab'), 'AAB export path must use TinyBloomhide.aab');
    assert.ok(content.includes('screen/orientation=4'), 'Android presets must lock SENSOR_LANDSCAPE (4)');
  });

  it('should tag ORC_01 (Orchid Mantis) as game mascot in species_registry.xml', () => {
    assert.ok(fs.existsSync(speciesRegistryPath), 'species_registry.xml must exist');
    const content = fs.readFileSync(speciesRegistryPath, 'utf-8');
    assert.ok(content.includes('gameMascot="true"'), 'ORC_01 must have gameMascot="true" attribute');
    assert.ok(content.includes('<Tag>GAME_MASCOT</Tag>'), 'ORC_01 must have GAME_MASCOT EcologyTag');
  });

  it('should add gameMascotBadge to ORC_01 in entomology_atlas.json', () => {
    assert.ok(fs.existsSync(entomologyAtlasPath), 'entomology_atlas.json must exist');
    const content = fs.readFileSync(entomologyAtlasPath, 'utf-8');
    assert.ok(content.includes('gameMascotBadge'), 'ORC_01 must have gameMascotBadge field in atlas');
    assert.ok(
      content.includes('Ikon Lembah') || content.includes('Mascot'),
      'gameMascotBadge must contain recognizable mascot label'
    );
  });

  it('should update package.json project identity to tiny-bloomhide', () => {
    assert.ok(fs.existsSync(packageJsonPath), 'package.json must exist');
    const pkg = JSON.parse(fs.readFileSync(packageJsonPath, 'utf-8'));
    assert.strictEqual(pkg.name, 'tiny-bloomhide', 'package.json name must be tiny-bloomhide');
    assert.ok(pkg.description.includes('Tiny Bloomhide') || pkg.description.includes('naturalis'), 'package.json description must mention Tiny Bloomhide');
    assert.strictEqual(pkg.version, '1.0.0', 'package.json version must be 1.0.0');
  });

  it('should have TitleScreen.tscn as the confirmed entry scene', () => {
    assert.ok(fs.existsSync(titleScreenPath), 'TitleScreen.tscn must exist in scenes/');
    const content = fs.readFileSync(titleScreenPath, 'utf-8');
    assert.ok(content.includes('TitleScreenController.gd'), 'TitleScreen.tscn must attach TitleScreenController');
  });

  it('should have headless verification suite integration/test_rebrand_e2e.gd', () => {
    assert.ok(fs.existsSync(verifyScriptPath), 'integration/test_rebrand_e2e.gd must exist');
    const content = fs.readFileSync(verifyScriptPath, 'utf-8');
    assert.ok(content.includes('_test_project_godot'), 'Must test project.godot');
    assert.ok(content.includes('_test_export_presets'), 'Must test export_presets');
    assert.ok(content.includes('_test_orc01_mascot'), 'Must test ORC_01 mascot tagging');
    assert.ok(content.includes('_test_title_screen_is_entry'), 'Must test TitleScreen entry');
  });
});
