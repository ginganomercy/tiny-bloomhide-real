<p align="center">
  <img src="assets/branding/tiny_bloomhide_banner_horizontal.svg" alt="Tiny Bloomhide — Kecil, Mekar, Tak Terlihat" width="680" />
</p>

# Tiny Bloomhide

*Kecil · Mekar · Tak Terlihat* — Cozy botanical **Wingspan-style** naturalist terrarium collector, field overworld explorer, and genetics breeder built with **Godot `4.7.2`** (`gl_compatibility`, Mobile Landscape `1280×720`) and a **TypeScript Domain/Simulation Core**.

[![Continuous Integration](https://github.com/ginganomercy/tiny-bloomhide-real/actions/workflows/ci.yml/badge.svg)](https://github.com/ginganomercy/tiny-bloomhide-real/actions/workflows/ci.yml)
[![Build & Publish Release Packages](https://github.com/ginganomercy/tiny-bloomhide-real/actions/workflows/release.yml/badge.svg)](https://github.com/ginganomercy/tiny-bloomhide-real/actions/workflows/release.yml)

---

## Download & Play (Latest Release)

Semua installer resmi dibangun otomatis melalui GitHub Actions (`release.yml`) dan dipublikasikan di halaman Releases:

- **Halaman Rilis Resmi:** [GitHub Releases (`releases/latest`)](https://github.com/ginganomercy/tiny-bloomhide-real/releases/latest) *(atau [semua daftar rilis & pre-release](https://github.com/ginganomercy/tiny-bloomhide-real/releases))*

| Platform | Package | Link Download Langsung (Latest Release) | Cara Menjalankan |
|---|---|---|---|
| **Android 8.0+ (HP/Tablet)** | `.apk` (Direct Install) | [`TinyBloomhide.apk`](https://github.com/ginganomercy/tiny-bloomhide-real/releases/latest/download/TinyBloomhide.apk) | Unduh di browser HP → izinkan *Install Unknown Apps* → klik **Install** |
| **Windows 10 / 11 (64-bit)** | `.zip` (Standalone Portable) | [`TinyBloomhide-Windows-x86_64.zip`](https://github.com/ginganomercy/tiny-bloomhide-real/releases/latest/download/TinyBloomhide-Windows-x86_64.zip) | Ekstrak folder zip → jalankan `TinyBloomhide.exe` |
| **Google Play Store Bundle** | `.aab` (App Bundle) | [`TinyBloomhide.aab`](https://github.com/ginganomercy/tiny-bloomhide-real/releases/latest/download/TinyBloomhide.aab) | Unggah ke Google Play Console |
| **Integritas File** | SHA256 Checksums | [`checksums.txt`](https://github.com/ginganomercy/tiny-bloomhide-real/releases/latest/download/checksums.txt) | Verifikasi hash SHA256 seluruh file biner |

> [!NOTE]
> Link langsung `/releases/latest/download/...` aktif segera setelah **GitHub Release** non-prerelease pertama dipublikasikan. Jika build terbaru ditandai sebagai **Pre-release**, unduh aset langsung dari daftar aset pada halaman [Releases](https://github.com/ginganomercy/tiny-bloomhide-real/releases).

Panduan instalasi lengkap Android & Windows tersedia di [docs/operations/github-actions-cicd-guide.md](docs/operations/github-actions-cicd-guide.md).

---

## Core Gameplay & Systems

- **Overworld `VALLEY_HUB` & 5 Bioma:** Eksplorasi Lembah Kabut 4-arah (`Padang Semanggi`, `Relung Lumut`, `Punggung Anggrek`, `Rawa Lentera`, `Kanopi Damar Tua`), pencahayaan sirkadian (`Day` / `Dusk` / `Night`), dialog NPC interaktif, kompas bioma, serta kontrol ganda **D-Pad / Floating Joystick**.
- **Conservatory Terrarium:** 12 spesies serangga Nusantara dengan siklus hidup lengkap (`EGG → JUVENILE → PUPA → IMAGO → ELDER`), **zero-permadeath** (*dormancy* alih-alih mati), kontrol suhu & kelembapan, semprot embun & pakan morph, serta pinch-to-zoom `1.0x–2.2x`.
- **Field Atlas & Naturalist Quiz:** Lensa Anatomi UV interaktif (*clickable pins*), taksonomi ilmiah lengkap, panduan mikroklimat, dan kuis naturalis berhadiah koin.
- **Breeding Lab, Konservasi & Story Orders:** Pembiakan genetik dengan *Diet Morph* dan *Pity Hard Cap* untuk rarity `COMMON → MYTHIC`, ekspedisi pemulihan *Biome Vitality*, pelepasan liar konservasi, serta pesanan cerita & dilema moral Tuan Darmawan.

---

## Workspace Structure

```text
game-dev/
├── .github/
│   ├── actions/              # Composite setup actions (python-assets, godot, android-export)
│   └── workflows/            # ci.yml (PR/push verify) & release.yml (Windows + Android APK/AAB)
├── godot/                    # Primary Godot 4.7.2 Mobile Landscape (1280×720) project
│   ├── scenes/
│   │   ├── screens/          # TitleScreen, OverworldWorld, TerrariumMain, CollectionCatalog, BreedingShop, FieldExpedition
│   │   └── ui/               # MobileDPadOverlay, MobileSettingsModal, QuitConfirmModal, InkDialogueBox, OverworldEncounterModal
│   ├── scripts/
│   │   ├── entities/         # InsectCreature2D, InsectRigBuilder, InsectMotionController, InsectFlightBehaviors
│   │   ├── overworld/        # OverworldController, PlayerOverworld2D, CircadianLighting2D, NPC/Critter/Motion/Portal
│   │   ├── scenes/           # Scene controllers & presenters ({title,terrarium,catalog,breeding,expedition}/)
│   │   ├── services/         # Autoload Facades (GameStateService, AudioFeedbackService, MobileSafeAreaService) + domains/
│   │   ├── tests/            # 32 Godot headless verification suites ({unit,integration,pipeline}/)
│   │   └── ui/               # BotanicalTheme, PortraitChoreographer, UiNavStyleHelper & modal/DPad controllers
│   ├── shaders/              # wingspan_creature_{rig,3d}, wingspan_rarity, character_portrait_live, overworld_water_sunbeam, water_plane_3d, title_cinematic_atmosphere (.gdshader)
│   ├── data/                 # Synced runtime configs (terrarium_habitat.json, species_catalog.json, overworld_maps.json)
│   └── assets/               # Synced WebP cutouts, pixel sheets, branding icons & backdrops
├── src/                      # Clean Architecture TypeScript simulation ({domain,application,infrastructure}/)
├── tests/                    # Automated TypeScript suites ({domain,scenes,pipeline}/, node --test)
├── data/                     # Single source of truth: species_registry.xml, wingspan_rigs.xml, JSON configs
├── assets/                   # Master PNG plates, reference sheets, runtime WebP sprites & SVG logos
├── scripts/
│   ├── ci/                   # Android keystore & export_presets CLI helpers (+ Python unittest)
│   ├── pipeline/             # Asset sync, logo generator & pixel overworld builder
│   ├── tools/                # Offline cutout tools & local preview server
│   ├── run_godot_tests.py    # Recursive Godot headless test runner (unit/integration/pipeline)
│   └── run_ts_tests.mjs      # Recursive TypeScript test runner
├── preview/                  # [LEGACY ARCHIVE] Experimental WebGL2 vertical slice prototype
└── docs/                     # Architecture guides, game design bible, operations & sprint plans
```

---

## Development & Verification Commands

**Prasyarat:** [Bun](https://bun.sh/) / Node.js 20+, Python 3.11+, dan Godot Engine `4.7.2`.

```powershell
# 1. Sinkronkan katalog XML, peta overworld, manifest & WebP sprites ke godot/
bun run sync:assets

# 2. Jalankan verifikasi penuh lokal (asset sync + 50 suite TypeScript + 32 suite Godot headless)
bun run verify:all

# 3. Jalankan unit test helper CI Python
python -m unittest discover -s scripts/ci -p "test_*.py" -v

# 4. Buka game atau Editor Godot 4.7.2 langsung
bun run run:game
bun run run:editor
```

---

## Documentation Index

| Kategori | Dokumen Utama | Isi Singkat |
|---|---|---|
| **Index Dokumentasi** | [docs/README.md](docs/README.md) | Peta dokumentasi & matriks riwayat Sprint 1–90 (v2.2.0 Living 3D Cinematic Title) |
| **Godot & MCP Guide** | [godot/README.md](godot/README.md) | Menjalankan proyek di Godot 4.7.2, shader rig & setup Godot MCP |
| **Arsitektur & Konvensi** | [module-boundaries.md](docs/architecture/module-boundaries.md) · [coding-conventions.md](docs/architecture/coding-conventions.md) | Batas layer, dependency direction, type safety & docstring rules |
| **Desain Game & Spesies** | [game-knowledge-bible.md](docs/design/game-knowledge-bible.md) · [game-systems-logic.md](docs/design/game-systems-logic.md) · [species-encyclopedia.md](docs/design/species-encyclopedia.md) | Lore, formula genetika/ekonomi & ensiklopedia 12 spesies |
| **CI/CD & Rilis Toko** | [github-actions-cicd-guide.md](docs/operations/github-actions-cicd-guide.md) · [android-keystore-guide.md](docs/operations/android-keystore-guide.md) · [release-checklist.md](docs/operations/release-checklist.md) | Cara memicu rilis, instal APK/Windows, keystore Play Store & checklist rilis |
