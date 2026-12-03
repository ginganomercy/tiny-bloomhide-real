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
    assert.ok(content.includes("#E8348A"), "Mark must contain orchid petal magenta stop");
    assert.ok(content.includes("#5B2BD6"), "Mark must contain orchid sepal violet stop");
    assert.ok(content.includes("#2B1745"), "Mark must contain deep plum ink");
    assert.ok(!content.includes("c2pa:manifest"), "Mark SVG must strip bloated C2PA metadata");
    assert.ok(!content.includes("KECIL · MEKAR"), "Mark must NOT contain small tagline text");
  });

  it("should have tiny_bloomhide_full_vertical.svg for title screen poster", () => {
    assert.ok(existsSync(verticalPath), "tiny_bloomhide_full_vertical.svg must exist");
    const content = readFileSync(verticalPath, "utf8");
    assert.ok(content.includes('id="brand-medallion"'), "Vertical logo must group brand-medallion");
    assert.ok(content.includes('id="brand-sparkles"'), "Vertical logo must group brand-sparkles");
    assert.ok(content.includes('id="brand-mascot"'), "Vertical logo must group brand-mascot");
    assert.ok(content.includes('id="brand-wordmark"'), "Vertical logo must group brand-wordmark");
    assert.ok(!content.includes("c2pa:manifest"), "Vertical logo SVG must strip C2PA metadata");
  });

  it("should extract modular TitleScreen branding layers (medallion, sparkles, emblem, wordmark)", () => {
    const modularSvgs = [
      "assets/branding/tiny_bloomhide_emblem_clean.svg",
      "assets/branding/tiny_bloomhide_medallion_bg.svg",
      "assets/branding/tiny_bloomhide_sparkles.svg",
      "assets/branding/tiny_bloomhide_wordmark.svg",
    ];
    for (const rel of modularSvgs) {
      assert.ok(existsSync(join(GODOT_DIR, rel)), `${rel} must exist inside godot/`);
    }
  });

  it("should have tiny_bloomhide_banner_horizontal.svg for header banners", () => {
    assert.ok(existsSync(bannerPath), "tiny_bloomhide_banner_horizontal.svg must exist");
    const content = readFileSync(bannerPath, "utf8");
    assert.ok(content.includes('viewBox="0 0 960 320"'), "Banner should use 960x320 viewBox");
    assert.ok(content.includes("#E8348A"), "Banner must use canonical orchid palette");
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

    const icon32 = join(GODOT_DIR, "assets/icons/app_icon_32.png");
    const adaptFg = join(GODOT_DIR, "assets/icons/app_icon_adaptive_fg.png");
    const adaptBg = join(GODOT_DIR, "assets/icons/app_icon_adaptive_bg.png");
    const winIco = join(GODOT_DIR, "assets/icons/app_icon.ico");
    assert.ok(existsSync(icon32), "app_icon_32.png must exist");
    assert.ok(existsSync(adaptFg), "app_icon_adaptive_fg.png must exist");
    assert.ok(existsSync(adaptBg), "app_icon_adaptive_bg.png must exist");
    assert.ok(existsSync(winIco) && statSync(winIco).size > 1000, "app_icon.ico must exist with multi-size frames");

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

describe("Sprint 33–38 — Full Brand & App Icon Integration Guardrails", () => {
  it("should wire desktop ICO and Android adaptive icons in export_presets.cfg", () => {
    const presets = readFileSync(join(GODOT_DIR, "export_presets.cfg"), "utf8");
    assert.ok(presets.includes('application/icon="res://assets/icons/app_icon.ico"'), "Windows Desktop must use app_icon.ico");
    assert.ok(presets.includes('launcher_icons/main_192x192="res://assets/icons/app_icon_192.png"'), "Android presets must use app_icon_192.png");
    assert.ok(presets.includes('launcher_icons/adaptive_foreground_432x432="res://assets/icons/app_icon_adaptive_fg.png"'), "Android presets must use adaptive foreground");
    assert.ok(presets.includes('launcher_icons/adaptive_background_432x432="res://assets/icons/app_icon_adaptive_bg.png"'), "Android presets must use adaptive background");
  });

  it("should wire SVG favicon in preview HTML and clean banner in README", () => {
    const html = readFileSync(join(ROOT_DIR, "preview/game-vertical-slice.html"), "utf8");
    assert.ok(html.includes('tiny_bloomhide_mark.svg'), "Preview HTML must include SVG brand favicon");
    const readme = readFileSync(join(ROOT_DIR, "README.md"), "utf8");
    assert.ok(readme.includes("tiny_bloomhide_banner"), "README must showcase Tiny Bloomhide banner");
  });

  it("should integrate modular TitleScreen branding layers and brand theme palette", () => {
    const titleTscn = readFileSync(join(GODOT_DIR, "scenes/screens/TitleScreen.tscn"), "utf8");
    for (const nodeName of ["MedallionBg", "MantisLogo", "SparklesLayer", "WordmarkLogo"]) {
      assert.ok(titleTscn.includes(`name="${nodeName}"`), `TitleScreen.tscn must include ${nodeName}`);
    }
    const themeGd = readFileSync(join(GODOT_DIR, "scripts/ui/BotanicalTheme.gd"), "utf8");
    assert.ok(themeGd.includes("COLOR_BRAND_ORCHID_PURPLE"), "BotanicalTheme must expose Orchid Purple brand token");
    assert.ok(themeGd.includes("COLOR_BRAND_LIP_GOLD"), "BotanicalTheme must expose Lip Gold brand token");
  });

  it("should embed BrandSeal across all 5 core gameplay scenes and mascot catalog badge", () => {
    const coreScenes = [
      "scenes/screens/OverworldWorld.tscn",
      "scenes/screens/TerrariumMain.tscn",
      "scenes/screens/CollectionCatalog.tscn",
      "scenes/screens/BreedingShop.tscn",
      "scenes/screens/FieldExpedition.tscn",
    ];
    for (const rel of coreScenes) {
      const content = readFileSync(join(GODOT_DIR, rel), "utf8");
      assert.ok(content.includes('name="BrandSeal"'), `${rel} must contain BrandSeal TextureRect`);
    }
    const terrariumTscn = readFileSync(join(GODOT_DIR, "scenes/screens/TerrariumMain.tscn"), "utf8");
    assert.ok(terrariumTscn.includes('name="EvolutionSeal"'), "TerrariumMain EvolutionModal must display EvolutionSeal");

    const cardBuilder = readFileSync(join(GODOT_DIR, "scripts/scenes/catalog/CatalogCardBuilder.gd"), "utf8");
    assert.ok(cardBuilder.includes('MASCOT_SPECIES_ID: String = "ORC_01"'), "CatalogCardBuilder must highlight ORC_01 mascot");
  });

  it("should brand Settings, Quit, and Encounter modals without generic fallback emojis", () => {
    const settingsTscn = readFileSync(join(GODOT_DIR, "scenes/ui/MobileSettingsModal.tscn"), "utf8");
    assert.ok(settingsTscn.includes('name="BrandSeal"'), "MobileSettingsModal must include BrandSeal");
    assert.ok(settingsTscn.includes("Tiny Bloomhide · Lembah Kabut Studio"), "MobileSettingsModal must display studio credits header");

    const quitTscn = readFileSync(join(GODOT_DIR, "scenes/ui/QuitConfirmModal.tscn"), "utf8");
    assert.ok(quitTscn.includes('name="BrandSeal"'), "QuitConfirmModal must include BrandSeal");
    assert.ok(!quitTscn.includes("🚪"), "QuitConfirmModal must replace generic door emoji");

    const encounterTscn = readFileSync(join(GODOT_DIR, "scenes/ui/OverworldEncounterModal.tscn"), "utf8");
    assert.ok(encounterTscn.includes('name="BrandSeal"'), "OverworldEncounterModal must include BrandSeal");
    assert.ok(encounterTscn.includes('name="SparkleBanner"'), "OverworldEncounterModal must include SparkleBanner");
  });
});
