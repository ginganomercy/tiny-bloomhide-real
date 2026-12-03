# Release Checklist — *Tiny Bloomhide* (Production Release)

## 1. Spesifikasi Target & Kompatibilitas Mobile
- **Resolusi Kanonis:** `1280×720` Mobile Landscape (`stretch/mode = "canvas_items"`, `aspect = "expand"`, `physics_interpolation = true`).
- **Target Renderer:** `gl_compatibility` (OpenGL ES 3.0 / ANGLE) — mencegah GPU TDR crashes pada integrated GPUs (Intel HD 620 & mobile Mali/Adreno).
- **Aksesibilitas Sentuh & Safe Area:**
  - `TOUCH_TARGET_MIN_PX = 44` pada seluruh tombol navigasi HUD, kontrol Terarium, D-Pad/Joystick overlay, dan modal.
  - `SAFE_AREA_EDGE_MARGIN_PX = 12` minimum pada bezel layar, diatur otomatis via `MobileSafeAreaService`.
  - Micro-press scaling feedback `0.96×` pada interaksi tombol.
- **Audio Akustik & Manajemen Fokus:**
  - *Autoload* `AudioFeedbackService` aktif dengan mixer volume SFX/BGM terpisah.
  - Ducking audio otomatis saat kehilangan fokus OS (`NOTIFICATION_APPLICATION_FOCUS_OUT`) dan atomic save state saat suspend.
- **Ikon Aplikasi & Splash Screen:**
  - Ikon store beresolusi tinggi: `res://assets/icons/app_icon_1024.png` (1024×1024 PNG).
  - Ikon medium / boot splash: `res://assets/icons/app_icon_512.png` (512×512 PNG).
  - Launcher icon & segel HUD: `res://assets/icons/app_icon_192.png`, `app_icon_64.png`, `app_icon_32.png`, serta `app_icon_adaptive_fg/bg.png` (`432×432`).
  - Boot splash background: Cream Orchid `#FFFCFA` (`Color(1.0, 0.992, 0.984, 1.0)`).

---

## 2. Validasi Konten & Aset
- [ ] Jalankan `bun run sync:assets` (`python scripts/pipeline/sync_godot_assets.py`) agar 7 JSON konfigurasi & 44 sprite WebP sinkron ke `godot/`.
- [ ] Pastikan 12 spesies terdaftar lintas 5 bioma (`SUNLIT_MEADOW`, `MOSSY_HOLLOW`, `ORCHID_MIST_RIDGE`, `LANTERN_MARSH`, `AMBER_CANOPY`) dengan `<Bone>` `>= 3` di `data/wingspan_rigs.xml`.
- [ ] Pastikan tidak ada aset yang keluar batas anggaran WebP (`<= 3.5 MB` total manifest sprites).
- [ ] Partikel ambien bioma overworld menggunakan `CPUParticles2D` dengan batas alokasi `<= 16` partikel per bioma.

---

## 3. Suite Verifikasi Otomatis Wajib (Semua Wajib PASS)
1. `bun run test` — 43 suite TypeScript (`134` test) untuk aturan domain, breeding genetik, save atomik, branding/icon integration (`branding-assets.test.ts`), dan kebersihan codebase (`codebase-hygiene.test.ts`).
2. `bun run test:godot` (`python scripts/run_godot_tests.py`) — Seluruh 23 suite headless Godot Engine (`unit/`, `integration/`, `pipeline/`):
   - `unit/test_game_state_service.gd`: Save state atomik, registri XML, zero-permadeath, backup `.bak`
   - `integration/test_catalog_atlas_scene.gd`: Katalog & Atlas 12 spesies, hotspot UV, kuis entomologi
   - `integration/test_expedition_scene.gd`: Ekspedisi, vitalitas bioma, pelepasan konservasi
   - `integration/test_breeding_shop_scene.gd`: Lab genetika, pity hard cap, konter cerita Darmawan
   - `integration/test_terrarium_clean_ui.gd`: Layout terarium bersih & deep-link ensiklopedia
   - `pipeline/test_pixel_assets.gd`: Sprite pixel 32×32, peta `VALLEY_HUB`, zona rumput
   - `integration/test_overworld_movement.gd`: Gerak 4-arah overworld, kolisi, kamera
   - `integration/test_overworld_encounters.gd`: Tall grass encounter, wild critter, portal
   - `integration/test_overworld_npc_circadian.gd`: 4 NPC, Ink dialogue box, pencahayaan sirkadian
   - `unit/test_biome_roster.gd`: Bioma ke-5 `AMBER_CANOPY` & roster 12 spesies
   - `integration/test_e2e_journey.gd`: Audio feedback, navigasi E2E lintas 5 scene
   - `integration/test_mobile_ux_safe_area.gd`: Mobile safe area notch, pinch-to-zoom 1.0–2.2x, halos
   - `integration/test_overworld_controls.gd`: D-Pad / Floating Joystick overlay, kompas bioma
   - `integration/test_os_lifecycle_modals.gd`: Resiliensi siklus hidup OS, settings modal, tombol back
   - `unit/test_shader_particles_budget.gd`: Optimasi thermal shader & partikel ambien 5 bioma
   - `pipeline/test_repo_hygiene.gd`: Penataan folder `scripts/pipeline`, tools, developer CLI
   - `pipeline/test_store_readiness.gd`: Kesiapan paket toko (Android AAB, Windows, icons)
   - `integration/test_layout_bounds.gd`: Bebas overflow horizontal di 5 scene utama

---

## 4. Konfigurasi Export (`godot/export_presets.cfg`)

### Preset 0 — Windows Desktop (`x86_64`)
- Target: `../builds/windows/TheAmberTerrarium.exe`
- Standalone self-contained binary (`embed_pck = true`)
- Ikon aplikasi: `res://assets/icons/app_icon.ico` (`16–256px` multi-layer)

### Preset 1 & 2 — Android (`AAB` & `Android APK`)
- Target: `../builds/android/TheAmberTerrarium.aab` & `TheAmberTerrarium.apk`
- Package unique name: `org.tinybloomhide.game`
- Version Code: `1`, Version Name: `1.0.0`
- Ikon Launcher: `app_icon_512.png`, `app_icon_192.png`, serta Adaptive Foreground & Background `432×432` px (`app_icon_adaptive_fg.png` / `app_icon_adaptive_bg.png`)
- Min SDK: `26` (Android 8.0 Oreo pada Gradle AAB), Target SDK: `36`
- Architectures: `arm64-v8a` dan `armeabi-v7a`
- Permissions: Zero-invasive permissions (`internet = false`, aman untuk Family Policy)
- Panduan penandatanganan Keystore: [android-keystore-guide.md](android-keystore-guide.md)
