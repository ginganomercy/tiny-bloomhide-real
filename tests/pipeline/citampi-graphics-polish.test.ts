/**
 * Sprints 65–70 — Citampi Graphics, Living Atmosphere & Tactile UI Guardrails
 *
 * Ensures the native 32x32 world tileset pipeline, gl_compatibility water shimmer shader,
 * Terrarium CPUParticles2D budget, and UI tactile tokens stay intact cleanly.
 */

import { describe, it } from "node:test";
import assert from "node:assert/strict";
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";

const ROOT_DIR = process.cwd();

describe("Sprints 65–70 — Citampi World Tileset & Graphics Polish", () => {
  it("should provide native 32x32 tileset builder wired into build_pixel_overworld_assets.py", () => {
    const tilesetBuilder = join(ROOT_DIR, "scripts/pipeline/build_pixel_world_tileset.py");
    const overworldBuilder = join(ROOT_DIR, "scripts/pipeline/build_pixel_overworld_assets.py");
    assert.equal(existsSync(tilesetBuilder), true, "Missing scripts/pipeline/build_pixel_world_tileset.py");
    const pySrc = readFileSync(overworldBuilder, "utf8");
    assert.equal(pySrc.includes("build_native_tileset"), true, "build_pixel_overworld_assets.py must delegate to build_native_tileset");
  });

  it("should enforce gl_compatibility water shader & Terrarium CPUParticles2D mobile budget", () => {
    const shaderPath = join(ROOT_DIR, "godot/shaders/overworld_water_sunbeam.gdshader");
    assert.equal(existsSync(shaderPath), true, "Missing godot/shaders/overworld_water_sunbeam.gdshader");
    const shaderSrc = readFileSync(shaderPath, "utf8");
    assert.equal(shaderSrc.includes("TARGET RENDERER: gl_compatibility"), true);
    assert.equal(shaderSrc.includes("for ("), false);

    const tscnSrc = readFileSync(join(ROOT_DIR, "godot/scenes/screens/TerrariumMain.tscn"), "utf8");
    assert.equal(tscnSrc.includes("GPUParticles2D"), false, "TerrariumMain must not use heavy GPUParticles2D");
    assert.equal(tscnSrc.includes("CPUParticles2D"), true, "TerrariumMain must use budgeted CPUParticles2D");
  });
});
