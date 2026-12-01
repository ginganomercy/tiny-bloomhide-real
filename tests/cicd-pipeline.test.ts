/**
 * CI/CD Pipeline Verification Test
 *
 * Verifies:
 * - .github/workflows/ci.yml exists and configures automated test verification
 * - .github/workflows/release.yml exists and configures Windows Zip + Android APK/AAB builds
 * - godot/export_presets.cfg configures Android APK for direct mobile installation
 * - package.json defines build:apk and build:all
 * - docs/operations/github-actions-cicd-guide.md provides step-by-step mobile install guide
 */

import { describe, it } from "node:test";
import assert from "node:assert/strict";
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";

const ROOT_DIR = process.cwd();

describe("CI/CD Pipeline — GitHub Actions Workflows", () => {
  const ciPath = join(ROOT_DIR, ".github/workflows/ci.yml");
  const releasePath = join(ROOT_DIR, ".github/workflows/release.yml");

  it("should have .github/workflows/ci.yml for pull requests and pushes", () => {
    assert.ok(existsSync(ciPath), "ci.yml must exist");
    const content = readFileSync(ciPath, "utf8");
    assert.ok(content.includes("actions/checkout"), "ci.yml must checkout repo");
    assert.ok(content.includes("bun run sync:assets"), "ci.yml must sync assets");
    assert.ok(content.includes("bun run test"), "ci.yml must run TypeScript tests");
    assert.ok(content.includes("run_godot_tests.py"), "ci.yml must run Godot headless tests");
  });

  it("should have .github/workflows/release.yml for automated binary distribution", () => {
    assert.ok(existsSync(releasePath), "release.yml must exist");
    const content = readFileSync(releasePath, "utf8");
    assert.ok(content.includes("build-windows"), "release.yml must have Windows build job");
    assert.ok(content.includes("build-android"), "release.yml must have Android build job");
    assert.ok(content.includes("publish-release"), "release.yml must publish GitHub release");
    assert.ok(content.includes("TheAmberTerrarium.apk"), "release.yml must build direct-install APK");
    assert.ok(content.includes("TheAmberTerrarium.aab"), "release.yml must build Google Play AAB");
    assert.ok(content.includes("TheAmberTerrarium-Windows-x86_64.zip"), "release.yml must build Windows zip");
    assert.ok(content.includes("checksums.txt"), "release.yml must compute SHA256 checksums");
  });
});

describe("CI/CD Pipeline — Export Presets & Package Scripts", () => {
  const presetsPath = join(ROOT_DIR, "godot/export_presets.cfg");
  const pkgPath = join(ROOT_DIR, "package.json");

  it("should have Android APK preset in export_presets.cfg", () => {
    assert.ok(existsSync(presetsPath), "export_presets.cfg must exist");
    const content = readFileSync(presetsPath, "utf8");
    assert.ok(content.includes('name="Android APK"'), "Must have Android APK preset for direct mobile install");
    assert.ok(content.includes("TheAmberTerrarium.apk"), "Must specify output as TheAmberTerrarium.apk");
    assert.ok(content.includes("gradle_build/export_format=0"), "APK preset must use format 0 (APK)");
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
