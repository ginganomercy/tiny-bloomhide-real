/**
 * CI/CD Pipeline Verification Test
 *
 * Verifies:
 * - .github/workflows/ci.yml exists and uses reusable composite actions
 * - .github/workflows/release.yml splits Android APK and AAB jobs using setup-android@v4
 * - Composite actions & scripts/ci/configure_android_export.py exist
 * - godot/project.godot enables ETC2/ASTC mobile texture compression
 * - godot/export_presets.cfg separates Gradle AAB vs non-Gradle APK presets
 * - package.json defines build:apk and build:all
 * - docs/operations/github-actions-cicd-guide.md provides step-by-step mobile install guide
 */

import { describe, it } from "node:test";
import assert from "node:assert/strict";
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";

const ROOT_DIR = process.cwd();

describe("CI/CD Pipeline — GitHub Actions Workflows & Composite Actions", () => {
  const ciPath = join(ROOT_DIR, ".github/workflows/ci.yml");
  const releasePath = join(ROOT_DIR, ".github/workflows/release.yml");
  const setupGodotAction = join(ROOT_DIR, ".github/actions/setup-godot/action.yml");
  const setupPythonAction = join(ROOT_DIR, ".github/actions/setup-python-assets/action.yml");
  const setupAndroidExportAction = join(
    ROOT_DIR,
    ".github/actions/setup-android-export/action.yml",
  );
  const configureAndroidScript = join(ROOT_DIR, "scripts/ci/configure_android_export.py");

  it("should provide reusable composite actions and typed CI export helper", () => {
    assert.ok(existsSync(setupGodotAction), "setup-godot composite action must exist");
    assert.ok(existsSync(setupPythonAction), "setup-python-assets composite action must exist");
    assert.ok(
      existsSync(setupAndroidExportAction),
      "setup-android-export composite action must exist",
    );
    assert.ok(existsSync(configureAndroidScript), "configure_android_export.py must exist");
  });

  it("should have .github/workflows/ci.yml for pull requests and pushes", () => {
    assert.ok(existsSync(ciPath), "ci.yml must exist");
    const content = readFileSync(ciPath, "utf8");
    assert.ok(content.includes("actions/checkout"), "ci.yml must checkout repo");
    assert.ok(content.includes("./.github/actions/setup-godot"), "ci.yml must use setup-godot action");
    assert.ok(content.includes("bun run sync:assets"), "ci.yml must sync assets");
    assert.ok(content.includes("bun run test"), "ci.yml must run TypeScript tests");
    assert.ok(content.includes("run_godot_tests.py"), "ci.yml must run Godot headless tests");
  });

  it("should split Android APK and AAB builds using setup-android@v4 in release.yml", () => {
    assert.ok(existsSync(releasePath), "release.yml must exist");
    const content = readFileSync(releasePath, "utf8");
    assert.ok(content.includes("build-windows"), "release.yml must have Windows build job");
    assert.ok(content.includes("build-android-apk"), "release.yml must have split APK build job");
    assert.ok(content.includes("build-android-aab"), "release.yml must have split AAB build job");
    assert.ok(content.includes("publish-release"), "release.yml must publish GitHub release");
    assert.ok(
      content.includes("android-actions/setup-android@v4"),
      "release.yml must use setup-android@v4",
    );
    assert.ok(
      !content.includes("setup-android@v3"),
      "release.yml must not reference legacy setup-android@v3",
    );
    assert.ok(content.includes("TheAmberTerrarium.apk"), "release.yml must build direct-install APK");
    assert.ok(content.includes("TheAmberTerrarium.aab"), "release.yml must build Google Play AAB");
    assert.ok(
      content.includes("TheAmberTerrarium-Windows-x86_64.zip"),
      "release.yml must build Windows zip",
    );
    assert.ok(content.includes("checksums.txt"), "release.yml must compute SHA256 checksums");
  });
});

describe("CI/CD Pipeline — Godot Project, Export Presets & Package Scripts", () => {
  const projectPath = join(ROOT_DIR, "godot/project.godot");
  const presetsPath = join(ROOT_DIR, "godot/export_presets.cfg");
  const pkgPath = join(ROOT_DIR, "package.json");

  it("should enable ETC2/ASTC VRAM compression in godot/project.godot", () => {
    assert.ok(existsSync(projectPath), "project.godot must exist");
    const content = readFileSync(projectPath, "utf8");
    assert.ok(
      content.includes("textures/vram_compression/import_etc2_astc=true"),
      "project.godot must enable ETC2/ASTC compression for Android exports",
    );
  });

  it("should configure Gradle for AAB and direct template for Android APK in export_presets.cfg", () => {
    assert.ok(existsSync(presetsPath), "export_presets.cfg must exist");
    const content = readFileSync(presetsPath, "utf8");
    assert.ok(content.includes('name="Android APK"'), "Must have Android APK preset");
    assert.ok(content.includes("TheAmberTerrarium.apk"), "Must specify output as TheAmberTerrarium.apk");
    assert.ok(content.includes("gradle_build/export_format=0"), "APK preset must use format 0 (APK)");
    assert.ok(content.includes("gradle_build/export_format=1"), "AAB preset must use format 1 (AAB)");
    assert.ok(
      content.includes("gradle_build/use_gradle_build=true"),
      "AAB preset must enable Gradle build",
    );
    assert.ok(
      content.includes("gradle_build/use_gradle_build=false"),
      "APK preset must keep non-Gradle prebuilt template export",
    );
  });

  it("should define build:apk and build:all in package.json", () => {
    assert.ok(existsSync(pkgPath), "package.json must exist");
    const pkg = JSON.parse(readFileSync(pkgPath, "utf8")) as { scripts?: Record<string, string> };
    const scripts = pkg.scripts ?? {};
    assert.ok(scripts["build:apk"], "package.json must define build:apk");
    assert.ok(scripts["build:all"], "package.json must define build:all");
  });
});

describe("CI/CD Pipeline — Documentation & Install Guide", () => {
  const guidePath = join(ROOT_DIR, "docs/operations/github-actions-cicd-guide.md");

  it("should provide detailed Android APK sideloading walkthrough", () => {
    assert.ok(existsSync(guidePath), "github-actions-cicd-guide.md must exist");
    const guide = readFileSync(guidePath, "utf8");
    assert.ok(guide.includes("TheAmberTerrarium.apk"), "Must mention APK file");
    assert.ok(guide.includes("Install Unknown Apps"), "Must provide Android security toggle steps");
    assert.ok(guide.includes("TheAmberTerrarium-Windows-x86_64.zip"), "Must provide Windows extraction steps");
  });
});
