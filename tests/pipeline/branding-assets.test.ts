/**
 * Sprint 19 — Logo Vector Decomposition, Multi-Resolution Rasterizer & App Icon Pipeline
 *
 * Verifies:
 * - 3 SVG modular logo variants exist in godot/assets/branding/ and assets/branding/
 * - Raster PNG icons generated at 1024x1024, 512x512, 192x192, and 64x64
 * - scripts/pipeline/build_logo_assets.py exists and is linked in package.json
 * - godot/project.godot configures icon and boot splash matching Tiny Bloomhide branding
 */

import { describe, it } from "node:test";
import assert from "node:assert/strict";
import { existsSync, readFileSync, statSync } from "node:fs";
import { join } from "node:path";

const ROOT_DIR = process.cwd();
const GODOT_DIR = join(ROOT_DIR, "godot");

describe("Sprint 19 — Modular SVG Branding Variants", () => {
  const markPath = join(GODOT_DIR, "assets/branding/tiny_bloomhide_mark.svg");
  const verticalPath = join(GODOT_DIR, "assets/branding/tiny_bloomhide_full_vertical.svg");
  const bannerPath = join(GODOT_DIR, "assets/branding/tiny_bloomhide_banner_horizontal.svg");

  it("should have tiny_bloomhide_mark.svg for app icon mark", () => {
    assert.ok(existsSync(markPath), "tiny_bloomhide_mark.svg must exist");
    const content = readFileSync(markPath, "utf8");
    assert.ok(content.includes('viewBox="0 0 512 512"'), "Mark should use 512x512 viewBox");
    assert.ok(content.includes("#E9689F"), "Mark must contain orchid petal gradient stop");
    assert.ok(content.includes("#4A2A40"), "Mark must contain deep plum outline");
    assert.ok(!content.includes("KECIL · MEKAR"), "Mark must NOT contain small tagline text");
  });

  it("should have tiny_bloomhide_full_vertical.svg for title screen poster", () => {
    assert.ok(existsSync(verticalPath), "tiny_bloomhide_full_vertical.svg must exist");
    const content = readFileSync(verticalPath, "utf8");
    assert.ok(content.includes("TINY"), "Vertical logo must contain TINY overline");
    assert.ok(content.includes("Bloom"), "Vertical logo must contain Bloom wordmark");
    assert.ok(content.includes("hide"), "Vertical logo must contain hide wordmark");
    assert.ok(content.includes("KECIL · MEKAR · TAK TERLIHAT"), "Vertical logo must contain tagline");
  });

  it("should have tiny_bloomhide_banner_horizontal.svg for header banners", () => {
    assert.ok(existsSync(bannerPath), "tiny_bloomhide_banner_horizontal.svg must exist");
    const content = readFileSync(bannerPath, "utf8");
    assert.ok(content.includes('viewBox="0 0 960 320"'), "Banner should use 960x320 viewBox");
    assert.ok(content.includes("Bloom"), "Banner must contain Bloom wordmark");
  });

  it("should sync master SVG variants in assets/branding/", () => {
    assert.ok(existsSync(join(ROOT_DIR, "assets/branding/tiny_bloomhide_mark.svg")), "Master mark SVG must exist");
    assert.ok(existsSync(join(ROOT_DIR, "assets/branding/tiny_bloomhide_full_vertical.svg")), "Master vertical SVG must exist");
    assert.ok(existsSync(join(ROOT_DIR, "assets/branding/tiny_bloomhide_banner_horizontal.svg")), "Master horizontal banner SVG must exist");
  });
});

describe("Sprint 19 — Multi-Resolution Raster Icons & Assets", () => {
  const icon1024 = join(GODOT_DIR, "assets/icons/app_icon_1024.png");
  const icon512 = join(GODOT_DIR, "assets/icons/app_icon_512.png");
  const icon192 = join(GODOT_DIR, "assets/icons/app_icon_192.png");
  const icon64 = join(GODOT_DIR, "assets/icons/app_icon_64.png");
  const bannerPng = join(GODOT_DIR, "assets/branding/tiny_bloomhide_banner.png");

  it("should produce non-empty raster icon files", () => {
    assert.ok(existsSync(icon1024), "app_icon_1024.png must exist");
    assert.ok(statSync(icon1024).size > 10000, "app_icon_1024.png must be non-trivial size");

    assert.ok(existsSync(icon512), "app_icon_512.png must exist");
    assert.ok(statSync(icon512).size > 5000, "app_icon_512.png must be non-trivial size");

    assert.ok(existsSync(icon192), "app_icon_192.png must exist");
    assert.ok(statSync(icon192).size > 1000, "app_icon_192.png must be non-trivial size");

    assert.ok(existsSync(icon64), "app_icon_64.png must exist");
    assert.ok(statSync(icon64).size > 500, "app_icon_64.png must be non-trivial size");

    assert.ok(existsSync(bannerPng), "tiny_bloomhide_banner.png must exist");
    assert.ok(statSync(bannerPng).size > 5000, "tiny_bloomhide_banner.png must be non-trivial size");
  });
});

describe("Sprint 19 — Pipeline & Engine Configuration", () => {
  it("should have scripts/pipeline/build_logo_assets.py", () => {
    assert.ok(existsSync(join(ROOT_DIR, "scripts/pipeline/build_logo_assets.py")), "build_logo_assets.py must exist");
  });

  it("should define build:icons in package.json", () => {
    const pkg = JSON.parse(readFileSync(join(ROOT_DIR, "package.json"), "utf8")) as { scripts?: Record<string, string> };
    const scripts = pkg.scripts ?? {};
    assert.ok(scripts["build:icons"], "package.json must define build:icons");
    assert.ok(scripts["build:icons"].includes("build_logo_assets.py"), "build:icons must call build_logo_assets.py");
  });

  it("should configure boot splash and icon in project.godot", () => {
    const projectContent = readFileSync(join(GODOT_DIR, "project.godot"), "utf8");
    assert.ok(projectContent.includes('config/icon="res://assets/icons/app_icon_1024.png"'), "Icon must be 1024px PNG");
    assert.ok(projectContent.includes('boot_splash/image="res://assets/icons/app_icon_512.png"'), "Splash must be 512px PNG");
    assert.ok(projectContent.includes("boot_splash/bg_color=Color(1, 0.992, 0.984, 1)"), "Splash bg must match logo cream");
  });
});
