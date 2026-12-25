import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import * as fs from 'node:fs';
import * as path from 'node:path';

describe('Sprints 85-89: Living 3D Cinematic Title Screen Contracts', () => {
  const rootDir = process.cwd();
  const dioramaScenePath = path.join(rootDir, 'godot', 'scenes', 'diorama', 'TitleDiorama3D.tscn');
  const dioramaCtrlPath = path.join(rootDir, 'godot', 'scripts', 'diorama', 'TitleBackdrop3DController.gd');
  const atmoShaderPath = path.join(rootDir, 'godot', 'shaders', 'title_cinematic_atmosphere.gdshader');
  const stageHelperPath = path.join(rootDir, 'godot', 'scripts', 'scenes', 'title', 'TitleCinematicStage.gd');
  const titleScenePath = path.join(rootDir, 'godot', 'scenes', 'screens', 'TitleScreen.tscn');
  const titleCtrlPath = path.join(rootDir, 'godot', 'scripts', 'scenes', 'title', 'TitleScreenController.gd');

  it('should define TitleDiorama3D scene and modular 3D backdrop controller within line budget', () => {
    assert.ok(fs.existsSync(dioramaScenePath), 'TitleDiorama3D.tscn must exist');
    assert.ok(fs.existsSync(dioramaCtrlPath), 'TitleBackdrop3DController.gd must exist');
    const src = fs.readFileSync(dioramaCtrlPath, 'utf-8');
    const lines = src.split(/\r?\n/).length;
    assert.ok(lines <= 520, `TitleBackdrop3DController.gd must be <= 520 lines (got ${lines})`);
    for (const symbol of ['cycle_ambiance', 'set_ambiance', 'set_parallax_cursor', 'play_start_push_in']) {
      assert.ok(src.includes(symbol), `TitleBackdrop3DController must expose ${symbol}`);
    }
  });

  it('should keep title_cinematic_atmosphere shader gl_compatibility safe with zero dynamic loops', () => {
    assert.ok(fs.existsSync(atmoShaderPath), 'title_cinematic_atmosphere.gdshader must exist');
    const shader = fs.readFileSync(atmoShaderPath, 'utf-8');
    assert.ok(shader.includes('shader_type canvas_item'), 'Atmosphere shader must be canvas_item');
    assert.ok(shader.includes('TARGET RENDERER: gl_compatibility'), 'Must declare gl_compatibility target');
    assert.ok(!shader.includes('for ('), 'Must not contain dynamic for-loops for mobile GLES3 safety');
  });

  it('should wire SubViewport stage mount, FrostedMenuCard, and AmbiancePillBtn in TitleScreen', () => {
    assert.ok(fs.existsSync(stageHelperPath), 'TitleCinematicStage.gd must exist');
    const stageSrc = fs.readFileSync(stageHelperPath, 'utf-8');
    for (const fnName of [
      'mount_stage',
      'cycle_ambiance',
      'apply_parallax_input',
      'play_intro_choreography',
      'play_exit_push_in',
    ]) {
      assert.ok(stageSrc.includes(fnName), `TitleCinematicStage must define ${fnName}`);
    }

    const tscn = fs.readFileSync(titleScenePath, 'utf-8');
    for (const nodeName of ['CinematicBackdropHost', 'FrostedMenuCard', 'AmbiancePillBtn', 'StyleBoxFlat_frosted_menu']) {
      assert.ok(tscn.includes(nodeName), `TitleScreen.tscn must include ${nodeName}`);
    }

    const ctrlSrc = fs.readFileSync(titleCtrlPath, 'utf-8');
    const ctrlLines = ctrlSrc.split(/\r?\n/).length;
    assert.ok(ctrlLines <= 520, `TitleScreenController.gd must be <= 520 lines (got ${ctrlLines})`);
    assert.ok(ctrlSrc.includes('TitleCinematicStage'), 'TitleScreenController must preload TitleCinematicStage');
  });
});
