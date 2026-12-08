# Release Checklist — *Tiny Bloomhide* `v1.2.0` (Production Release)

## 1. Spesifikasi Target & Kompatibilitas Mobile
- **Resolusi Kanonis & Orientasi:** `1280×720` (`16:9`) & `2400×1080` (`20:9` Android modern), `stretch/mode = "canvas_items"`, `aspect = "expand"`, `physics_interpolation = true`, dikunci ke **Sensor Landscape (`screen/orientation = 4` / `window/handheld/orientation = 4`)** baik pada `project.godot`, `export_presets.cfg`, maupun runtime `MobileSafeAreaService`.
- **Target Renderer:** `gl_compatibility` (OpenGL ES 3.0 / ANGLE) — mencegah GPU TDR crashes pada integrated GPUs (Intel HD 620 & mobile Mali/Adreno).
- **Aksesibilitas Sentuh & Safe Area Sudut Membulat:**
  - `TOUCH_TARGET_MIN_PX = 44` pada seluruh tombol navigasi HUD, kontrol Terarium, D-Pad/Joystick overlay, dan modal.
  - Baseline corner safe margin `SAFE_CORNER_BASE_H_PX = 28` & `SAFE_CORNER_BASE_V_PX = 18` serta penyesuaian dinamis notch via `MobileSafeAreaService`, menjaga D-Pad & sudut layar bebas dari *rounded display bezels*.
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
- [ ] Jalankan `bun run build:portraits` (`scripts/pipeline/build_character_portraits.py`) untuk menghasilkan potret *Bust-Up* (`*_bust.webp` `560×600 RGBA`), lalu `bun run sync:assets` (`scripts/pipeline/sync_godot_assets.py`) agar `8` JSON konfigurasi & `54` sprite WebP sinkron ke `godot/`.
- [ ] Pastikan `campaign_story.json` (schemaVersion `2`) menyediakan Prolog (4 slide + 2 pilihan), 4 Babak (`10` chapter), 7 Halaman Diari Kakek Ardi, Dilema Darmawan, dan Epilog bercabang.
- [ ] Pastikan 12 spesies terdaftar lintas 5 bioma (`SUNLIT_MEADOW`, `MOSSY_HOLLOW`, `ORCHID_MIST_RIDGE`, `LANTERN_MARSH`, `AMBER_CANOPY`) dengan `<Bone>` `>= 3` di `data/wingspan_rigs.xml`.
- [ ] Pastikan tidak ada aset yang keluar batas anggaran WebP (`<= 3.5 MB` total manifest sprites).
- [ ] Partikel ambien bioma overworld menggunakan `CPUParticles2D` dengan batas alokasi `<= 16` partikel per bioma.

---

## 3. Suite Verifikasi Otomatis Wajib (Semua Wajib PASS)
1. `bun run test` — 45 suite TypeScript (`140` test) untuk aturan domain, breeding genetik, save atomik, kampanye cerita multi-babak (`story-campaign.test.ts`), guardrail potret karakter (`character-portraits.test.ts`), branding/icon integration (`branding-assets.test.ts`), dan kebersihan codebase (`codebase-hygiene.test.ts`).
2. `bun run test:godot` (`python scripts/run_godot_tests.py`) — Seluruh 26 suite headless Godot Engine (`unit/`, `integration/`, `pipeline/`):
   - `integration/test_dialogue_citampi_stage.gd`: Portrait stage besar ala Citampi Stories (`>= 240px`), dual-speaker focus, Prolog/Epilog/BreedingShop busts pada `1280×720` & `2400×1080`
   - `unit/test_game_state_service.gd`: Save state atomik, registri XML, zero-permadeath, backup `.bak`
   - `unit/test_story_campaign_service.gd`: Kampanye v2, migrasi v1→v2, Prolog, Jurnal 4 tab, Babak II–IV, Epilog Sanctuary
   - `integration/test_story_campaign_flow.gd`: Alur kampanye E2E lengkap (TitleScreen → Prolog → Babak I–IV → Epilog → Manual Save & Reload)
   - `integration/test_catalog_atlas_scene.gd`: Katalog & Atlas 12 spesies, hotspot UV, kuis entomologi
   - `integration/test_expedition_scene.gd`: Ekspedisi, vitalitas bioma, pelepasan konservasi
   - `integration/test_breeding_shop_scene.gd`: Lab genetika, pity hard cap, konter cerita Darmawan
   - `integration/test_terrarium_clean_ui.gd`: Layout terarium bersih & deep-link ensiklopedia
   - `pipeline/test_pixel_assets.gd`: Sprite pixel 32×32, 6 NPC sheet/portrait, peta `VALLEY_HUB`, zona rumput
   - `integration/test_overworld_movement.gd`: Gerak 4-arah overworld, kolisi, kamera
   - `integration/test_overworld_encounters.gd`: Tall grass encounter, wild critter, portal
   - `integration/test_overworld_npc_circadian.gd`: 6 NPC, Ink dialogue box multi-halaman/bercabang, pencahayaan sirkadian
   - `unit/test_biome_roster.gd`: Bioma ke-5 `AMBER_CANOPY` & roster 12 spesies
   - `integration/test_e2e_journey.gd`: Audio feedback, navigasi E2E lintas 5 scene
   - `integration/test_mobile_ux_safe_area.gd`: Sensor Landscape (`orientation=4`), safe-area sudut/notch `2400×1080`, pinch-to-zoom 1.0–2.2x
   - `integration/test_overworld_controls.gd`: D-Pad / Floating Joystick overlay, kompas bioma
   - `integration/test_os_lifecycle_modals.gd`: Resiliensi siklus hidup OS, tombol `Simpan` (`SaveToastBanner`), settings modal, tombol back
   - `unit/test_shader_particles_budget.gd`: Optimasi thermal shader & partikel ambien 5 bioma
   - `pipeline/test_repo_hygiene.gd`: Penataan folder `scripts/pipeline`, tools, developer CLI
   - `pipeline/test_store_readiness.gd`: Kesiapan paket toko (Android AAB, Windows, icons)
   - `integration/test_layout_bounds.gd`: Bebas overflow horizontal & aman di sudut membulat pada `1280×720` dan `2400×1080`
3. `python -m unittest discover -s scripts/ci -p "test_*.py" -v` — Verifikasi script otomasi konfigurasi rilis & Android export CI.

---

## 4. Konfigurasi Export (`godot/export_presets.cfg`)

### Preset 0 — Windows Desktop (`x86_64`)
- Target: `../builds/windows/TinyBloomhide.exe`
- Standalone self-contained binary (`embed_pck = true`)
- Ikon aplikasi: `res://assets/icons/app_icon.ico` (`16–256px` multi-layer)

### Preset 1 & 2 — Android (`AAB` & `Android APK`)
- Target: `../builds/android/TinyBloomhide.aab` & `TinyBloomhide.apk`
- Package unique name: `org.tinybloomhide.game`
- Version Code: `1`, Version Name: `1.0.0`
- Ikon Launcher: `app_icon_512.png`, `app_icon_192.png`, serta Adaptive Foreground & Background `432×432` px (`app_icon_adaptive_fg.png` / `app_icon_adaptive_bg.png`)
- Min SDK: `26` (Android 8.0 Oreo pada Gradle AAB), Target SDK: `36`
- Architectures: `arm64-v8a` dan `armeabi-v7a`
- Permissions: Zero-invasive permissions (`internet = false`, aman untuk Family Policy)
- Panduan penandatanganan Keystore: [android-keystore-guide.md](android-keystore-guide.md)
