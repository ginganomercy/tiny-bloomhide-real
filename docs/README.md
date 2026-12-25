# 📚 Indeks Dokumentasi & Panduan Repositori — *Tiny Bloomhide*

Dokumentasi proyek dikelompokkan ke dalam kategori fungsional untuk memudahkan penelusuran arsitektur, desain domain game, panduan operasional rilis, dan arsip rencana sprint (Sprint 1–84).

---

## 🏛️ 1. Arsitektur & Standar Kode (*Architecture & Conventions*)

- [module-boundaries.md](architecture/module-boundaries.md) — Batas lapisan (*Presentation → Application → Domain → Infrastructure*) serta aturan aliran data XML → JSON ke Godot `res://`.
- [coding-conventions.md](architecture/coding-conventions.md) — Standar penulisan TypeScript, GDScript, dan Python (type safety, docstrings, naming, dan konstanta).

---

## 🎨 2. Desain Domain Game (*Design & Lore*)

- [game-knowledge-bible.md](file:///c:/Users/RAFLY%20A.R/Downloads/game-dev/docs/design/game-knowledge-bible.md) — Konsep visual perkamen cat air Wingspan, palet warna, filosofi zero-permadeath, 5 bioma habitat, etika konservasi, dan metamorfosis.
- [game-systems-logic.md](file:///c:/Users/RAFLY%20A.R/Downloads/game-dev/docs/design/game-systems-logic.md) — Rincian matematis breeding genetik, pity hard cap, kurva pertumbuhan, tag ekologi, dan penentuan harga pesanan.
- [species-encyclopedia.md](file:///c:/Users/RAFLY%20A.R/Downloads/game-dev/docs/design/species-encyclopedia.md) — Taksonomi ilmiah 12 spesies, siklus metamorfosis, habitat, dan kuis edukasi entomologi.

---

## 🗺️ 3. Matriks Riwayat Sprint (*Sprint History Matrix 1–84*)

| Sprint | Fokus & Modul | Status | Artefak Kunci | Verifikasi |
|---|---|---|---|---|
| **Sprint 1** | Fondasi Save State, Registri Spesies XML & Atlas Edukasi | ✅ Selesai | `GameStateService.gd`, `species_registry.xml`, `species_catalog.json` | `unit/test_game_state_service.gd` |
| **Sprint 2** | UI Terarium Cat Air & Loop Perawatan Serangga | ✅ Selesai | `TerrariumMain.tscn`, `TerrariumSceneController.gd`, `InsectCreature2D.gd` | TypeScript Vertical Slice |
| **Sprint 3** | Katalog Koleksi & Ensiklopedia Interaktif | ✅ Selesai | `CollectionCatalog.tscn`, `CollectionCatalogController.gd` | `integration/test_catalog_atlas_scene.gd` |
| **Sprint 4** | Ekspedisi Lapangan & Sistem Rilis Konservasi | ✅ Selesai | `FieldExpedition.tscn`, `FieldExpeditionController.gd` | `integration/test_expedition_scene.gd` |
| **Sprint 5** | Toko & Laboratorium Pembiakan Genetik | ✅ Selesai | `BreedingShop.tscn`, `BreedingShopController.gd` | `integration/test_breeding_shop_scene.gd` |
| **Sprint 6** | Audit Ergonomi UI Terarium & Pembersihan Layar | ✅ Selesai | Responsive UI layout, deep links ensiklopedia | `integration/test_terrarium_clean_ui.gd` |
| **Sprint 7** | Aset Pixel Art 32x32 Overworld & Schema Peta | ✅ Selesai | `overworld_tileset.png`, `player_naturalist_sheet.png`, `overworld_maps.json` | `pipeline/test_pixel_assets.gd` |
| **Sprint 8** | Pergerakan Pemain 4-Arah, Kamera & D-Pad Virtual | ✅ Selesai | `PlayerOverworld2D.gd`, `OverworldWorld.tscn`, `MobileDPadOverlay.tscn` | `integration/test_overworld_movement.gd` |
| **Sprint 9** | Rumput Liar, Temu Serangga & Pintu Portal Antar-Peta | ✅ Selesai | `EncounterGrassZone.gd`, `OverworldWildCritter.gd`, `PortalDoor2D.gd` | `integration/test_overworld_encounters.gd` |
| **Sprint 10** | NPC Interaktif, Kotak Dialog Tinta & Sirkadian 3-Fase | ✅ Selesai | `OverworldNpc2D.gd`, `InkDialogueBox.tscn`, `CircadianLighting2D.gd` | `integration/test_overworld_npc_circadian.gd` |
| **Sprint 11** | Ekspansi Bioma Kanopi Damar & Roster Lengkap 12 Spesies | ✅ Selesai | 12 spesies WebP cutouts, `AMBER_CANOPY`, balancing XML | `unit/test_biome_roster.gd` |
| **Sprint 12** | Integrasi End-to-End Perjalanan Naturalis (Audio Akustik) | ✅ Selesai | `AudioFeedbackService.gd`, sound cues, E2E journey flow | `integration/test_e2e_journey.gd` |
| **Sprint 13** | Ergonomi Mobile: Notch Safe Area, Pinch-to-Zoom & Sentuhan | ✅ Selesai | `MobileSafeAreaService.gd`, pinch gesture, selection halos | `integration/test_mobile_ux_safe_area.gd` |
| **Sprint 14** | Overlay Kontrol Ganda (D-Pad/Joystick) & Kompas Bioma | ✅ Selesai | D-Pad/Joystick toggle, Ecological Compass HUD, Gold sparkles | `integration/test_overworld_controls.gd` |
| **Sprint 15** | Resiliensi Siklus Hidup OS, Ducking Audio & Back Button | ✅ Selesai | `MobileSettingsModal.tscn`, `QuitConfirmModal.tscn`, atomic save OS hook | `integration/test_os_lifecycle_modals.gd` |
| **Sprint 16** | Optimasi Shader GPU/Thermal & Partikel Ambien 5 Bioma | ✅ Selesai | `wingspan_creature_rig.gdshader`, `CPUParticles2D` ambient system | `unit/test_shader_particles_budget.gd` |
| **Sprint 17** | Penataan Folder Repositori & Otomasi CLI Pengembang | ✅ Selesai | `scripts/pipeline/`, `scripts/tools/`, `package.json` CLI, docs matrix | `pipeline/test_repo_hygiene.gd` |
| **Sprint 18** | Konfigurasi Rilis Toko Aplikasi (Android AAB / Windows Exe) | ✅ Selesai | `export_presets.cfg`, Android Keystore guide, Store checklist | `pipeline/test_store_readiness.gd` |
| **Sprint 19** | Identitas Visual & Aset Branding Tiny Bloomhide | ✅ Selesai | App icons (`192`/`512`/`1024`), brand assets | `pipeline/test_branding_assets.gd` |
| **Sprint 20** | Layar Pembuka Title Screen & Navigasi Awal | ✅ Selesai | `TitleScreen.tscn`, `TitleScreenController.gd` | `integration/test_title_screen.gd` |
| **Sprint 21** | Rebrand Menyeluruh ke *Tiny Bloomhide* | ✅ Selesai | `project.godot`, `export_presets.cfg`, `package.json` | `integration/test_rebrand_e2e.gd` |
| **Sprint 22** | Kehalusan Gerakan, Physics Interpolation & Sub-pixel UI | ✅ Selesai | `wingspan_creature_rig.gdshader`, `PlayerOverworld2D.gd`, emblem terpisah | `integration/test_motion_polish.gd` |
| **Sprint 23–25** | Hardening CI/CD, Pemisahan Build Android APK/AAB & `setup-android@v4` | ✅ Selesai | Composite actions, `configure_android_export.py`, `release.yml` | `pipeline/test_cicd_pipeline.gd` |
| **Sprint 26** | Hygiene Root Repositori, Deduplikasi `scripts/` & Unifikasi Branding | ✅ Selesai | Thin wrappers `scripts/`, pembersihan duplikat & unifikasi dokumen | `pipeline/test_repo_hygiene.gd` |
| **Sprint 27** | Penataan Folder `docs/` & Standar Docstring (TS, Python, GDScript Leaf) | ✅ Selesai | `docs/{architecture,design,operations,planning}`, JSDoc & `##` baseline | `bun run verify:all` |
| **Sprint 28** | Dekomposisi Layer Aplikasi TypeScript (`src/application/`) | ✅ Selesai | `InitialSaveStateFactory`, `ExpeditionEncounterResolver`, `OrderSettlementService` | `tests/domain/application-decomposition.test.ts` |
| **Sprint 29** | Dekomposisi Facade `GameStateService.gd` ke 6 Domain Services | ✅ Selesai | `godot/scripts/services/domains/*.gd` (`Repository`, `Lifecycle`, `Quiz`, `Expedition`, `Breeding`, `Economy`) | `unit/test_game_state_service.gd` |
| **Sprint 30** | Unifikasi `BotanicalTheme.gd` & Dekomposisi Scene Controllers | ✅ Selesai | `BotanicalTheme.gd`, `BreedingLabPresenter`, `OrderShopPresenter`, `Catalog*`, `Terrarium*`, `Overworld*` | `bun run verify:all` |
| **Sprint 31** | Folderisasi `godot/scenes/screens/` & `godot/scripts/{entities,scenes}/` | ✅ Selesai | Subfolder scene & entity + migrasi `.tscn`, `.uid`, `project.godot` | `bun run verify:all` |
| **Sprint 32** | Restrukturisasi Folder Test Domain & Guardrail Hygiene CI | ✅ Selesai | `tests/{domain,scenes,pipeline}/`, `godot/scripts/tests/{unit,integration,pipeline}/`, `codebase-hygiene.test.ts` | `bun run verify:all` |
| **Sprint 33** | Ingest SVG Brand Baru, Dekomposisi Layer & Multi-Size Icon Pipeline | ✅ Selesai | `tiny_bloomhide_{mark,full_vertical}.svg`, `build_logo_assets.py`, `BotanicalTheme.gd` | `pipeline/test_branding_assets.gd` |
| **Sprint 34** | Wiring Ikon Launcher Windows (`.ico`), Android Adaptive & Favicon Web | ✅ Selesai | `export_presets.cfg`, `README.md`, `preview/game-vertical-slice.html` | `pipeline/test_store_readiness.gd` |
| **Sprint 35** | Redesign `TitleScreen` Medallion Orchid Mantis & Animasi `#FFC93C` | ✅ Selesai | `TitleScreen.tscn`, `TitleScreenController.gd`, Cream `#FFFCFA` | `integration/test_title_screen.gd` |
| **Sprint 36** | Integrasi Segel Identitas (`BrandSeal`) di 5 Scene Gameplay & Atlas Maskot | ✅ Selesai | `UiNavStyleHelper.gd`, 5 scenes gameplay, `CatalogCardBuilder.gd` (`ORC_01`) | `integration/test_layout_bounds.gd` |
| **Sprint 37** | Poles Modal Sistem (`Settings`, `QuitConfirm`, `Encounter`) & Sparkle Highlight | ✅ Selesai | `MobileSettingsModal.tscn`, `QuitConfirmModal.tscn`, `OverworldEncounterModal.*` | `integration/test_os_lifecycle_modals.gd` |
| **Sprint 38** | Penguncian Guardrail Test Branding, Verifikasi Menyeluruh & Sinkronisasi Docs | ✅ Selesai | `branding-assets.test.ts`, `test_branding_assets.gd`, `docs/` | `bun run verify:all` |
| **Sprint 39** | P0 Fix Penamaan Binary, Sensor Landscape Android & Safe-Area Sudut 20:9 | ✅ Selesai | `TinyBloomhide.*`, `export_presets.cfg`, `MobileSafeAreaService.gd`, `MobileDPadOverlay.*` | `integration/test_layout_bounds.gd` |
| **Sprint 40** | Arsitektur Data Kampanye Multi-Babak & Migrasi Save v1→v2 | ✅ Selesai | `campaign_story.json` (v2), `StoryCampaignService.gd`, `StoryDirectorService.ts` | `unit/test_story_campaign_service.gd` |
| **Sprint 41** | Tombol Simpan Eksplisit (`💾 Simpan`), `SaveToastBanner` & Info Save TitleScreen | ✅ Selesai | `SaveToastBanner.*`, `MobileSettingsModal.*`, `TitleScreen.*`, `GameStateService.gd` | `integration/test_os_lifecycle_modals.gd` |
| **Sprint 42** | Cutscene Prolog Interaktif 4 Slide & Pilihan Fokus Awal | ✅ Selesai | `PrologueModal.tscn`, `PrologueModalController.gd`, `OverworldController.gd` | `unit/test_story_campaign_service.gd` |
| **Sprint 43** | Ekspansi 6 NPC Overworld, Badge `!`/`?` & Dialog Bercabang Multi-Halaman | ✅ Selesai | `NPC_laksmi` & `NPC_raka` sheets/cutouts, `InkDialogueBox.*`, `OverworldNpc2D.gd` | `integration/test_overworld_npc_circadian.gd` |
| **Sprint 44** | Modal Jurnal Kisah 4 Tab & Koleksi 7 Halaman Diari Kakek Ardi | ✅ Selesai | `StoryJournalModal.tscn`, `StoryJournalModalController.gd`, Overworld & Terarium HUD | `unit/test_story_campaign_service.gd` |
| **Sprint 45** | Implementasi Babak II–III: Diet Morph, Misi Malam Rawa Lentera & Dampak Dilema Darmawan | ✅ Selesai | `EconomyOrderService.gd`, `OrderSettlementService.ts`, `OrderShopPresenter.gd`, `overworld_dialogues.json` | `tests/domain/story-campaign.test.ts` |
| **Sprint 46** | Klimaks Babak IV Kanopi/Anggrek & Selebrasi Epilog menuju Sanctuary Bebas | ✅ Selesai | `EpilogueModal.tscn`, `EpilogueModalController.gd`, `MASTER_GUARDIAN`, `OverworldHudController.gd` | `unit/test_story_campaign_service.gd` |
| **Sprint 47** | Guardrail Flow Kampanye E2E, Simulasi Viewport `2400×1080` & Rilis `v1.1.0` | ✅ Selesai | `integration/test_story_campaign_flow.gd`, `test_layout_bounds.gd`, docs sync | `bun run verify:all` |
| **Sprint 48** | Ilustrasi Karakter Penuh (*Bold-Ink Chibi*) & Anti-Overwrite Pipeline | ⏳ 3/5 Jadi *(2 blokir kuota)* | `NPC_laksmi`, `NPC_raka`, `Player_naturalist` `(896×1200 RGBA)` + guard `build_pixel_overworld_assets.py` | `bun run verify:all` |
| **Sprint 49** | Pipeline Generator Potret *Bust-Up* (`*_bust.webp` `560×600`) & Manifest | ✅ Selesai | `build_character_portraits.py`, `overworld_dialogues.json` (`accentHex`, `castProfiles`) | `bun run build:portraits` |
| **Sprint 50** | Stage Dialog Besar Gaya *Citampi Stories* di Overworld | ✅ Selesai | `InkDialogueBox.tscn` (`PortraitStage` `250×265`), `InkDialogueBoxController.gd` | `bun run verify:all` |
| **Sprint 51** | Perbesaran Potret *Bust-Up* di Lab Cerita, Jurnal Warga, Prolog & Epilog | ✅ Selesai | `BreedingShop.tscn`, `OrderShopPresenter.gd`, `StoryJournalModal.*`, `PrologueModal.*`, `EpilogueModal.*` | `bun run verify:all` |
| **Sprint 52** | Guardrail Potret, Stage Dialog `2400×1080` & Sinkronisasi Docs `v1.2.0` | ✅ Selesai | `tests/pipeline/character-portraits.test.ts`, `integration/test_dialogue_citampi_stage.gd`, `docs/` | `bun run verify:all` |
| **Sprint 53** | Pipeline Hybrid Multi-Ekspresi (`40` *_expr_*.webp), Fallback Bust & `7` Ikon Emote | ✅ Selesai | `build_character_expressions.py`, `overworld_dialogues.json`, `campaign_story.json` (`emotion`/`emote`) | `bun run build:expressions` |
| **Sprint 54** | Stage Portrait Hidup: Napas/Kedip Shader, Balon Emote & Koreografi Dialog | ✅ Selesai | `character_portrait_live.gdshader`, `PortraitChoreographer.gd`, `InkDialogueBox`, `Prologue`/`Epilogue` | `unit/test_character_expressions.gd` |
| **Sprint 55** | State Machine Serangga Multi-Archetype & Reaksi Perawatan (`Mist`/`Feed`/`Tap`) | ✅ Selesai | `InsectFlightBehaviors.gd`, `InsectMotionController.gd`, `InsectCreature2D.gd`, `TerrariumSceneController.gd` | `unit/test_insect_motion_behaviors.gd` |
| **Sprint 56** | Upgrade Shader Rig v2 (`wing_beat_hz`, `peristalsis_mix`) & Klip Animasi Terartikulasi | ✅ Selesai | `wingspan_creature_rig.gdshader`, `InsectRigBuilder.gd` (`nectar_sip`, `curious_tilt`, `mist_shake`) | `unit/test_shader_particles_budget.gd` |
| **Sprint 57** | Critter Overworld Bergerak + Stealth-Startle & Live Rig di Atlas/Encounter Modal | ✅ Selesai | `OverworldCritterMotion.gd`, `OverworldWildCritter.gd`, `CatalogInspectorPresenter.gd`, `OverworldEncounterModalController.gd` | `unit/test_insect_motion_behaviors.gd` |
| **Sprint 58** | Guardrail Ekspresi/Gerak, Verifikasi Penuh & Sinkronisasi Docs `v1.3.0` | ✅ Selesai | `expression-motion-schema.test.ts`, `unit/test_{character_expressions,insect_motion_behaviors}.gd`, `docs/` | `bun run verify:all` |
| **Sprint 59** | Ilustrasi AI *Bold-Ink* Penuh (`NPC_darmawan` & `NPC_ardi`) + Kalibrasi Expression `v2` (`8/8` Cast) | ✅ Selesai | `NPC_{darmawan,ardi}_{cutout,bust}.webp`, `build_character_expressions.py`, `character-portraits.test.ts` | `bun run build:expressions` |
| **Sprint 60** | Overhaul Sprite Pixel Chibi Native `32×48` Anti-Copy-Paste & Idle Breath Overworld | ✅ Selesai | `build_pixel_chibi_cast.py`, `build_pixel_overworld_assets.py`, `OverworldNpc2D.gd` (`HEART_READY`) | `pipeline/test_pixel_assets.gd` |
| **Sprint 61** | Skema Kedalaman NPC (`deepProfile`, `Heart Events`, `Daily Chatter`) & Persistensi Save v2 | ✅ Selesai | `overworld_dialogues.json`, `StoryCampaignService.gd`, `GameStateService.gd`, `GameModels.ts` | `unit/test_npc_depth_and_pixel_chibi.gd` |
| **Sprint 62** | Interaksi Dialog Mendalam: `Kisah Hati`, `Obrolan Warga` & `Tunjukkan Serangga` | ✅ Selesai | `DialogueBondingController.gd`, `InkDialogueBox.{tscn,gd}` (`SocialRow`) | `unit/test_npc_depth_and_pixel_chibi.gd` |
| **Sprint 63** | Dossier Lengkap Warga di `StoryJournalModal` & Indikator `HEART_READY` Overworld | ✅ Selesai | `StoryJournalModalController.gd`, `OverworldWorldBuilder.gd` | `unit/test_npc_depth_and_pixel_chibi.gd` |
| **Sprint 64** | Verifikasi Menyeluruh, Guardrail Piksel Unik & Sinkronisasi Docs `v1.4.0` | ✅ Selesai | `test_npc_depth_and_pixel_chibi.gd`, `npc-depth-and-pixel.test.ts`, `docs/` | `bun run verify:all` |
| **Sprint 65** | Native `32×32` Citampi Overworld Tileset Overhaul (`256×96`, 4× detail) | ✅ Selesai | `build_pixel_world_tileset.py`, `overworld_tileset.png` | `pipeline/test_pixel_assets.gd` |
| **Sprint 66** | Living Overworld Transitions: Water Shimmer, Curb/Shore Trims & Dusk Tween | ✅ Selesai | `overworld_water_sunbeam.gdshader`, `OverworldWorldBuilder.gd`, `CircadianLighting2D.gd` | `unit/test_citampi_graphics_polish.gd` |
| **Sprint 67** | Kedalaman Multi-Plane Conservatory Terarium & Care Burst `CPUParticles2D` | ✅ Selesai | `TerrariumMain.tscn` (`<= 14`), `TerrariumHabitatLoader.gd`, `TerrariumSceneController.gd` | `unit/test_citampi_graphics_polish.gd` |
| **Sprint 68** | Polesan Kartu Perkamen Citampi, Tombol Taktil 3D & Status Pill HUD | ✅ Selesai | `BotanicalTheme.gd`, `UiNavStyleHelper.gd`, `OverworldHudController.gd`, `.tscn` HUDs | `unit/test_citampi_graphics_polish.gd` |
| **Sprint 69** | Stage Dialog Typewriter Cadence & Debu Pollen TitleScreen | ✅ Selesai | `PortraitChoreographer.gd`, `InkDialogueBoxController.gd`, `TitleScreenController.gd` | `unit/test_citampi_graphics_polish.gd` |
| **Sprint 70** | Guardrail Regresi Grafis Citampi, Verifikasi Penuh & Sinkronisasi Docs `v1.5.0` | ✅ Selesai | `test_citampi_graphics_polish.gd`, `citampi-graphics-polish.test.ts`, `docs/` | `bun run verify:all` |
| **Sprint 71–74** | Overworld Semi-3D HD-2D Diorama (`OverworldWorld3D`, 3-Tier Topografi, Konservatori/Toko 2.5D, `MultiMesh` Flora, `Sprite3D` Chibi & Router) | ✅ Selesai | `godot/scripts/diorama/*`, `OverworldWorld3D.tscn`, `water_plane_3d.gdshader`, `SceneVisualRouter.gd` | `integration/test_semi_3d_diorama.gd` |
| **Sprint 75–76** | Terarium Kotak Kaca 2.5D (`TerrariumMain3D`), `InsectCreature3D`, Orbit `±14°` & Efek Perawatan 3D | ✅ Selesai | `TerrariumMain3D.tscn`, `Terrarium3DController.gd`, `Terrarium3DHabitatBuilder.gd`, `wingspan_creature_3d.gdshader` | `integration/test_semi_3d_diorama.gd` |
| **Sprint 77–78** | Aktivasi Default `2.5D`, Guardrail `gl_compatibility`, Validasi Bounds `2400×1080` & Docs `v2.0.0` | ✅ Selesai | `test_semi_3d_diorama.gd`, `semi-3d-diorama.test.ts`, `test_layout_bounds.gd`, `docs/` | `bun run verify:all` |
| **Sprint 79–81** | Perbaikan Presisi Pintu Portal 3D, Tekstur Bangunan Citampi, Tangga/Pagar/Air Terjun, Clamp Kamera & 5 Partikel Bioma | ✅ Selesai | `World3DTextureFactory.gd`, `World3DAtmosphereFX.gd`, `World3DTerrainBuilder.gd` | `integration/test_semi_3d_diorama.gd` |
| **Sprint 82–84** | Pahatan Lumut/Driftwood/Anggrek 3D, Billboard Adaptif Kamera, Reaksi Perawatan & Verifikasi Penuh `v2.1.0` | ✅ Selesai | `Terrarium3DHabitatBuilder.gd`, `InsectCreature3D.gd`, `OverworldNpc3D.gd`, `docs/` | `bun run verify:all` |
| **Sprint 85–86** | Diorama Latar Title 3D (`TitleDiorama3D`, Figure-8 Camera, Ambiance Day/Dusk/Night) & Shader God-Rays `gl_compatibility` | ✅ Selesai | `TitleDiorama3D.tscn`, `TitleBackdrop3DController.gd`, `TitleCinematicStage.gd`, `title_cinematic_atmosphere.gdshader` | `integration/test_title_cinematic.gd` |
| **Sprint 87–88** | Kartu Menu Perkamen *Frosted*, Tombol Taktil 3D, Pill Cuaca & Koreografi Paralaks Kursor (`TitleScreen`) | ✅ Selesai | `TitleScreen.tscn`, `TitleScreenController.gd`, `TitleCinematicStage.gd` | `integration/test_title_cinematic.gd` |
| **Sprint 89–90** | Suite Regresi Sinematik Title Screen, Sinkronisasi Dokumentasi & Verifikasi Penuh `v2.2.0` | ✅ Selesai | `test_title_cinematic.gd`, `title-cinematic.test.ts`, `README.md`, `docs/README.md` | `bun run verify:all` |

---

## 🚀 4. Operasional, Pengujian & Arsip Perencanaan

### Perintah Cepat Pengujian
```bash
# Uji seluruh modul TypeScript (recursive: tests/{domain,scenes,pipeline}/)
bun run test

# Uji seluruh suite headless Godot 4 engine (recursive: godot/scripts/tests/{unit,integration,pipeline}/)
bun run test:godot

# Validasi komprehensif (sync assets + TS + Godot)
bun run verify:all
```

### Rilis Binary & Download
- Rilis resmi dipublikasikan melalui `.github/workflows/release.yml` di [GitHub Releases](https://github.com/ginganomercy/tiny-bloomhide-real/releases) dengan memicu tag `v*` (`git tag v1.2.0 && git push origin v1.2.0`) atau **Actions → Build & Publish Release Packages → Run workflow** (menghasilkan `TinyBloomhide.apk`, `TinyBloomhide.aab`, dan `TinyBloomhide-Windows-x86_64.zip`).

### Dokumen Operasional (`docs/operations/`)
- [github-actions-cicd-guide.md](operations/github-actions-cicd-guide.md) — Pipeline CI/CD GitHub Actions (Windows & Android APK/AAB terpisah) serta panduan sideloading Android.
- [android-keystore-guide.md](operations/android-keystore-guide.md) — Pembuatan RSA keytool, konfigurasi CI/CD secrets, dan Google Play App Signing.
- [release-checklist.md](operations/release-checklist.md) — Checklist rilis v1.2.0 (target sentuh 44px, Sensor Landscape Android, safe-area 20:9, Citampi dialogue portrait stage, anggaran WebP, Play Console).

### Arsip Perencanaan (`docs/planning/`)
- [sprint-plan.md](planning/sprint-plan.md), [sprint-plan-overworld-v2.md](planning/sprint-plan-overworld-v2.md), [sprint-22-motion-polish-plan.md](planning/sprint-22-motion-polish-plan.md)
- [sprite-expansion-plan.md](planning/sprite-expansion-plan.md), [terrarium-habitat-sprint-plan.md](planning/terrarium-habitat-sprint-plan.md), [playtest-vertical-slice-report.md](planning/playtest-vertical-slice-report.md)
