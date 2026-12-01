# 📚 Indeks Dokumentasi & Panduan Repositori — *The Amber Terrarium*

Dokumentasi proyek dikelompokkan ke dalam kategori fungsional untuk memudahkan penelusuran arsitektur, rencana pengembangan (*sprint plan*), riwayat sprint (Sprint 1–17), dan panduan operasional rilis komersial.

---

## 🏛️ 1. Arsitektur & Pengetahuan Domain Game (*Architecture & Lore*)

Sistem dibangun mengikuti standar *Layered Architecture* dengan isolasi boundary:
- **Presentation Layer**: UI mobile Godot 4.7.2 (`godot/scenes/`, `godot/scripts/ui/`), safe-area anchors, D-Pad/Joystick overlay, dan kanvas perkamen cat air.
- **Application Layer**: Layanan orkestrasi game (`godot/scripts/services/`, TypeScript facades) — `GameStateService`, `AudioFeedbackService`, `TerrariumSimulationService`, `ExpeditionService`.
- **Domain Layer**: Entitas dan logika inti — siklus metamorfosis holometabola/hemimetabola, kalkulasi breeding genetik, tabel drop bioma.
- **Infrastructure Layer**: Penyimpanan status persisten (`user://amber_save_state.json` + `AtomicSaveStore`), konfigurasi JSON, WebP sprites, audio mixer.

Dokumen detail:
- [game-knowledge-bible.md](file:///c:/Users/RAFLY%20A.R/Downloads/game-dev/docs/game-knowledge-bible.md) — *Bible pengetahuan game*: Konsep visual perkamen cat air Wingspan, palet warna, filosofi zero-permadeath, 5 bioma habitat, etika konservasi, dan sistem metamorfosis.
- [game-systems-logic.md](file:///c:/Users/RAFLY%20A.R/Downloads/game-dev/docs/game-systems-logic.md) — *Logika sistem*: Rincian matematis breeding genetik, pity hard cap, kurva pertumbuhan, tag ekologi, dan penentuan harga pesanan.
- [species-encyclopedia.md](file:///c:/Users/RAFLY%20A.R/Downloads/game-dev/docs/species-encyclopedia.md) — *Ensiklopedia serangga*: Taksonomi ilmiah 12 spesies, siklus metamorfosis, habitat, dan kuis edukasi entomologi.

---

## 🗺️ 2. Matriks Riwayat Sprint (*Sprint History Matrix 1–17*)

| Sprint | Fokus & Modul | Status | Artefak Kunci | Verifikasi |
|---|---|---|---|---|
| **Sprint 1** | Fondasi Save State, Registri Spesies XML & Atlas Edukasi | ✅ Selesai | `GameStateService.gd`, `species_registry.xml`, `species_catalog.json` | `verify_sprint1_state.gd` |
| **Sprint 2** | UI Terarium Cat Air & Loop Perawatan Serangga | ✅ Selesai | `TerrariumMain.tscn`, `TerrariumSceneController.gd`, `InsectCreature2D.gd` | TypeScript Vertical Slice |
| **Sprint 3** | Katalog Koleksi & Ensiklopedia Interaktif | ✅ Selesai | `CollectionCatalog.tscn`, `CollectionCatalogController.gd` | `verify_sprint3_catalog.gd` |
| **Sprint 4** | Ekspedisi Lapangan & Sistem Rilis Konservasi | ✅ Selesai | `FieldExpedition.tscn`, `FieldExpeditionController.gd` | `verify_sprint4_expedition.gd` |
| **Sprint 5** | Toko & Laboratorium Pembiakan Genetik | ✅ Selesai | `BreedingShop.tscn`, `BreedingShopController.gd` | `verify_sprint5_lab_shop.gd` |
| **Sprint 6** | Audit Ergonomi UI Terarium & Pembersihan Layar | ✅ Selesai | Responsive UI layout, deep links ensiklopedia | `verify_sprint6_clean_ui.gd` |
| **Sprint 7** | Aset Pixel Art 32x32 Overworld & Schema Peta | ✅ Selesai | `overworld_tileset.png`, `player_naturalist_sheet.png`, `overworld_maps.json` | `verify_sprint7_pixel_assets.gd` |
| **Sprint 8** | Pergerakan Pemain 4-Arah, Kamera & D-Pad Virtual | ✅ Selesai | `PlayerOverworld2D.gd`, `OverworldWorld.tscn`, `MobileDPadOverlay.tscn` | `verify_sprint8_movement.gd` |
| **Sprint 9** | Rumput Liar, Temu Serangga & Pintu Portal Antar-Peta | ✅ Selesai | `EncounterGrassZone.gd`, `OverworldWildCritter.gd`, `PortalDoor2D.gd` | `verify_sprint9_overworld_encounters.gd` |
| **Sprint 10** | NPC Interaktif, Kotak Dialog Tinta & Sirkadian 3-Fase | ✅ Selesai | `OverworldNpc2D.gd`, `InkDialogueBox.tscn`, `CircadianLighting2D.gd` | `verify_sprint10_npc_world.gd` |
| **Sprint 11** | Ekspansi Bioma Kanopi Damar & Roster Lengkap 12 Spesies | ✅ Selesai | 12 spesies WebP cutouts, `AMBER_CANOPY`, balancing XML | `verify_sprint11_biomes_roster.gd` |
| **Sprint 12** | Integrasi End-to-End Perjalanan Naturalis (Audio Akustik) | ✅ Selesai | `AudioFeedbackService.gd`, sound cues, E2E journey flow | `verify_sprint12_e2e_journey.gd` |
| **Sprint 13** | Ergonomi Mobile: Notch Safe Area, Pinch-to-Zoom & Sentuhan | ✅ Selesai | `MobileSafeAreaService.gd`, pinch gesture, selection halos | `verify_sprint13_mobile_ux.gd` |
| **Sprint 14** | Overlay Kontrol Ganda (D-Pad/Joystick) & Kompas Bioma | ✅ Selesai | D-Pad/Joystick toggle, Ecological Compass HUD, Gold sparkles | `verify_sprint14_overworld_controls.gd` |
| **Sprint 15** | Resiliensi Siklus Hidup OS, Ducking Audio & Back Button | ✅ Selesai | `MobileSettingsModal.tscn`, `QuitConfirmModal.tscn`, atomic save OS hook | `verify_sprint15_lifecycle.gd` |
| **Sprint 16** | Optimasi Shader GPU/Thermal & Partikel Ambien 5 Bioma | ✅ Selesai | `wingspan_creature_rig.gdshader`, `CPUParticles2D` ambient system | `verify_sprint16_performance.gd` |
| **Sprint 17** | Penataan Folder Repositori & Otomasi CLI Pengembang | ✅ Selesai | `scripts/pipeline/`, `scripts/tools/`, `package.json` CLI, docs matrix | `verify_sprint17_repo_hygiene.gd` |
| **Sprint 18** | Konfigurasi Rilis Toko Aplikasi (Android AAB / Windows Exe) | ✅ Selesai | `export_presets.cfg`, Android Keystore guide, Store checklist | `verify_sprint18_store_readiness.gd` |

---

## 🚀 3. Operasional, Pengujian & Panduan Rilis (*Release Guide*)

### Perintah Cepat Pengujian:
```bash
# Uji seluruh modul TypeScript (79+ unit tests)
bun run test

# Uji seluruh suite headless Godot 4 engine (18 verification suites)
bun run test:godot

# Validasi komprehensif (sync assets + TS + Godot)
bun run verify:all
```

### Dokumen Operasional:
- [github-actions-cicd-guide.md](file:///c:/Users/RAFLY%20A.R/Downloads/game-dev/docs/operations/github-actions-cicd-guide.md) — *Panduan CI/CD GitHub Actions*: Pipeline otomatisasi build APK & Windows zip, serta panduan instalasi 1-klik di HP Android via GitHub Releases.
- [android-keystore-guide.md](file:///c:/Users/RAFLY%20A.R/Downloads/game-dev/docs/operations/android-keystore-guide.md) — *Panduan Keystore Android*: Pembuatan RSA 2048/4096 keytool, konfigurasi CI/CD, dan Google Play App Signing.
- [release-checklist.md](file:///c:/Users/RAFLY%20A.R/Downloads/game-dev/docs/release-checklist.md) — *Checklist Rilis v1.0.0*: Target sentuh 44px, safe-area margin 12px, anggaran WebP (<3.5 MB), dan checklist Google Play Console.
- [mobile_production_audit_and_uiux_analysis.md](file:///C:/Users/RAFLY%20A.R/.gemini/antigravity/brain/c656e293-e24d-472e-b1d3-1d4147530044/mobile_production_audit_and_uiux_analysis.md) — *Laporan Audit Teknis Mobile*: Kepatuhan GLES3 / `gl_compatibility`, mitigasi TDR pada GPU terintegrasi, dan panduan ergonomi satu tangan.
- [playtest-vertical-slice-report.md](file:///c:/Users/RAFLY%20A.R/Downloads/game-dev/docs/playtest-vertical-slice-report.md) — Laporan playtest vertical slice babak I.
- [master_production_plan_v3_mobile_launch.md](file:///C:/Users/RAFLY%20A.R/.gemini/antigravity/brain/c656e293-e24d-472e-b1d3-1d4147530044/master_production_plan_v3_mobile_launch.md) — Dokumen master rencana peluncuran produksi mobile komersial.
