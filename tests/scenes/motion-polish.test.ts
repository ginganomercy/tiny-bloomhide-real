import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import * as fs from 'node:fs';
import * as path from 'node:path';

describe('Sprint 22: Motion Smoothness, Sub-Pixel UI & Physics Interpolation', () => {
  const rootDir = process.cwd();

  it('should disable global pixel snapping and enable 2D physics interpolation in project.godot', () => {
    const cfg = fs.readFileSync(path.join(rootDir, 'godot', 'project.godot'), 'utf-8');
    assert.ok(cfg.includes('2d/snap/snap_2d_transforms_to_pixel=false'), 'Must disable snap_2d_transforms_to_pixel');
    assert.ok(cfg.includes('2d/snap/snap_2d_vertices_to_pixel=false'), 'Must disable snap_2d_vertices_to_pixel');
    assert.ok(cfg.includes('common/physics_interpolation=true'), 'Must enable 2D physics_interpolation');
  });

  it('should separate animated mascot emblem from crisp static wordmark in TitleScreen', () => {
    const tsScene = fs.readFileSync(path.join(rootDir, 'godot', 'scenes', 'screens', 'TitleScreen.tscn'), 'utf-8');
    const tsCtrl = fs.readFileSync(path.join(rootDir, 'godot', 'scripts', 'scenes', 'title', 'TitleScreenController.gd'), 'utf-8');

    assert.ok(fs.existsSync(path.join(rootDir, 'godot', 'assets', 'branding', 'tiny_bloomhide_emblem_clean.png')), 'Clean emblem PNG must exist');
    assert.ok(fs.existsSync(path.join(rootDir, 'godot', 'assets', 'branding', 'tiny_bloomhide_wordmark.png')), 'Wordmark PNG must exist');
    assert.ok(tsScene.includes('name="WordmarkLogo"'), 'TitleScreen must render separate WordmarkLogo');
    assert.ok(tsCtrl.includes('BREATHING_FLOAT_OFFSET_PX'), 'TitleScreenController must define BREATHING_FLOAT_OFFSET_PX');
    assert.ok(tsCtrl.includes('BREATHING_ROTATION_RAD'), 'TitleScreenController must define BREATHING_ROTATION_RAD');
  });

  it('should calm wingspan_creature_rig.gdshader without unscaled corner-vertex shear spasm', () => {
    const shader = fs.readFileSync(path.join(rootDir, 'godot', 'shaders', 'wingspan_creature_rig.gdshader'), 'utf-8');
    assert.ok(shader.includes('uniform float phase_offset'), 'Shader must support per-instance phase_offset');
    assert.ok(!shader.includes('sin(t * 2.6)'), 'Must remove 4.34Hz corner-vertex spasm');
  });

  it('should configure smooth acceleration and physics-synced Camera2D in PlayerOverworld2D.gd', () => {
    const player = fs.readFileSync(path.join(rootDir, 'godot', 'scripts', 'overworld', 'PlayerOverworld2D.gd'), 'utf-8');
    assert.ok(player.includes('MOVE_ACCEL_PX_PER_SEC2'), 'Must define MOVE_ACCEL_PX_PER_SEC2');
    assert.ok(player.includes('MOVE_DECEL_PX_PER_SEC2'), 'Must define MOVE_DECEL_PX_PER_SEC2');
    assert.ok(player.includes('CAMERA2D_PROCESS_PHYSICS'), 'Camera2D must use physics process callback');
  });

  it('should provide headless verification suite integration/test_motion_polish.gd', () => {
    const verifierPath = path.join(rootDir, 'godot', 'scripts', 'tests', 'integration', 'test_motion_polish.gd');
    assert.ok(fs.existsSync(verifierPath), 'integration/test_motion_polish.gd must exist');
  });
});
