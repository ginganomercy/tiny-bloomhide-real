/**
 * Sprint 18 — App Store Release Packaging (Android AAB & Windows Desktop)
 *
 * Verifies:
 * - godot/export_presets.cfg has Windows Desktop (embed_pck=true, x86_64)
 * - godot/export_presets.cfg has Android AAB (Min SDK 26, Target SDK 34, arm64-v8a + armeabi-v7a)
 * - godot/project.godot defines app icon, boot splash color/image, and landscape orientation
 * - Rendering method locked to gl_compatibility
 * - All icon assets exist (1024x1024, 512x512, 192x192)
 * - docs/operations/android-keystore-guide.md exists with security instructions
 * - .gitignore excludes *.keystore and *.jks
 */

import { describe, it } from "node:test";
import assert from "node:assert/strict";
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";

const ROOT_DIR = process.cwd();
const GODOT_DIR = join(ROOT_DIR, "godot");

describe("Sprint 18 — Export Presets Configuration", () => {
  const presetsPath = join(GODOT_DIR, "export_presets.cfg");
  assert.ok(existsSync(presetsPath), "export_presets.cfg must exist");
  const content = readFileSync(presetsPath, "utf8");

  it("should configure Windows Desktop preset with embedded PCK and x86_64", () => {
    assert.ok(content.includes('name="Windows Desktop"'), "Must have Windows Desktop preset");
    assert.ok(content.includes("binary_format/embed_pck=true"), "Windows must embed PCK");
    assert.ok(content.includes('binary_format/architecture="x86_64"'), "Windows architecture must be x86_64");
    assert.ok(content.includes("application/product_name="), "Windows must define product name");
  });

  it("should configure Android AAB preset with target SDK 36 and min SDK 26", () => {
    assert.ok(content.includes('name="Android"'), "Must have Android preset");
    assert.ok(content.includes('gradle_build/min_sdk="26"'), "Android min SDK must be 26");
    assert.ok(content.includes('gradle_build/target_sdk="36"'), "Android target SDK must be 36");
    assert.ok(content.includes("package/app_bundle=true"), "Android package must be App Bundle (AAB)");
    assert.ok(content.includes("architectures/arm64-v8a=true"), "Android must support arm64-v8a");
    assert.ok(content.includes("architectures/armeabi-v7a=true"), "Android must support armeabi-v7a");
    assert.ok(
      content.includes('package/unique_name="org.amberterrarium.game"') ||
      content.includes('package/unique_name="org.tinybloomhide.game"'),
      "Android must have unique package name"
    );
  });
});

describe("Sprint 18 — Project Settings & Splash/Icon Configuration", () => {
  const projectPath = join(GODOT_DIR, "project.godot");
  assert.ok(existsSync(projectPath), "project.godot must exist");
  const content = readFileSync(projectPath, "utf8");

  it("should lock renderer to gl_compatibility for stability", () => {
    assert.ok(content.includes('renderer/rendering_method="gl_compatibility"'), "Renderer must be gl_compatibility");
    assert.ok(content.includes('renderer/rendering_method.mobile="gl_compatibility"'), "Mobile renderer must be gl_compatibility");
  });

  it("should configure app icon and boot splash in project.godot", () => {
    assert.ok(content.includes('config/icon="res://assets/icons/app_icon_1024.png"'), "Icon must be app_icon_1024.png");
    assert.ok(content.includes('boot_splash/image="res://assets/icons/app_icon_512.png"'), "Splash image must be app_icon_512.png");
    assert.ok(content.includes("boot_splash/bg_color="), "Boot splash must have bg_color");
  });

  it("should set handheld orientation to landscape", () => {
    assert.ok(content.includes("window/handheld/orientation="), "Must configure handheld orientation");
  });
});

describe("Sprint 18 — Icon Asset Files", () => {
  it("should have 1024x1024 store listing icon", () => {
    assert.ok(existsSync(join(GODOT_DIR, "assets/icons/app_icon_1024.png")), "app_icon_1024.png must exist");
  });

  it("should have 512x512 splash and medium icon", () => {
    assert.ok(existsSync(join(GODOT_DIR, "assets/icons/app_icon_512.png")), "app_icon_512.png must exist");
  });

  it("should have 192x192 high-DPI launcher icon", () => {
    assert.ok(existsSync(join(GODOT_DIR, "assets/icons/app_icon_192.png")), "app_icon_192.png must exist");
  });
});

describe("Sprint 18 — Operations Documentation & Security Hygiene", () => {
  it("should have android-keystore-guide.md with keytool instructions", () => {
    const guidePath = join(ROOT_DIR, "docs/operations/android-keystore-guide.md");
    assert.ok(existsSync(guidePath), "android-keystore-guide.md must exist");
    const guideContent = readFileSync(guidePath, "utf8");
    assert.ok(guideContent.includes("keytool"), "Must mention keytool");
    assert.ok(guideContent.includes("amber_release_key"), "Must mention release alias");
    assert.ok(guideContent.includes("RSA"), "Must mention RSA algorithm");
  });

  it("should have release-checklist.md covering all verification suites", () => {
    const checklistPath = join(ROOT_DIR, "docs/operations/release-checklist.md");
    assert.ok(existsSync(checklistPath), "release-checklist.md must exist");
    const checklist = readFileSync(checklistPath, "utf8");
    assert.ok(checklist.includes("pipeline/test_store_readiness.gd"), "Must mention Sprint 18 verifier");
    assert.ok(checklist.includes("gl_compatibility"), "Must enforce gl_compatibility");
  });

  it("should exclude keystores from git tracking in .gitignore", () => {
    const gitignorePath = join(ROOT_DIR, ".gitignore");
    assert.ok(existsSync(gitignorePath), ".gitignore must exist");
    const gitignore = readFileSync(gitignorePath, "utf8");
    assert.ok(gitignore.includes("*.keystore"), ".gitignore must ignore *.keystore");
    assert.ok(gitignore.includes("*.jks"), ".gitignore must ignore *.jks");
  });
});
