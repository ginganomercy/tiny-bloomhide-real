# Sprint 22 — Motion Smoothness, Sub-Pixel UI Animation & Physics Interpolation (`Tiny Bloomhide`)

> **Konteks Masalah (Brownfield Audit):**
> Saat ini proyek mengaktifkan `2d/snap/snap_2d_transforms_to_pixel=true` dan `2d/snap/snap_2d_vertices_to_pixel=true` secara global di `godot/project.godot` (awalnya demi mencegah *tile seams* Overworld `2×`). Dampaknya:
> 1. **Logo TitleScreen (`MantisLogo`) terasa patah-patah / *stair-stepping*:** Skala `1.0 ↔ 1.035` sepanjang `2.4s` (~6.7 px/detik) dipaksa snap ke piksel bulat, serta teks `"TINY Bloomhide"` & `"KECIL · MEKAR · TAK TERLIHAT"` ikut ikut membesar-mengecil bersama maskot dengan `mipmaps/generate=false`.
> 2. **Micro-judder di Overworld & Terarium:** `physics/common/physics_interpolation` belum diaktifkan (default `false` di Godot 4.7), `PlayerOverworld2D` berhenti/mulai secara instan tanpa kurva akselerasi ringan, dan animasi cat air Terarium ikut terkena *integer vertex snap*.
> 3. **Micro-animasi Tombol UI (`MobileSafeAreaService`):** Tween tekan tombol `1.0 → 0.96` (`0.08s`) ikut mengalami *pixel snapping*.

---

## Sprint 22 — Sub-Pixel Animation, Logo Emblem Separation & 2D Physics Interpolation

### 📂 Agent Context — Read before starting this Sprint
- `godot/project.godot` → pengaturan global rendering (`snap_2d_*`, `physics_interpolation`, `gl_compatibility`)
- `godot/scenes/TitleScreen.tscn` → struktur node `BrandSection` (`MantisLogo`, `TaglineLabel`) dan `MenuSection`
- `godot/scripts/ui/TitleScreenController.gd` → implementasi `_start_mascot_breathing()` dan transisi fade
- `godot/assets/branding/tiny_bloomhide_mark.svg` → vektor maskot Belalang Anggrek bersih tanpa teks wordmark
- `godot/assets/branding/tiny_bloomhide_full_vertical.png.import` → konfigurasi `mipmaps/generate` tekstur logo
- `scripts/pipeline/build_logo_assets.py` → generator PNG aset branding
- `godot/scripts/overworld/PlayerOverworld2D.gd` → pergerakan 4-arah, `Camera2D` smoothing, dan walk animation
- `godot/scripts/services/MobileSafeAreaService.gd` → tween press feedback global pada tombol

---

#### 1. Nonaktifkan Global Pixel-Snap & Aktifkan 2D Physics Interpolation
**File target:** `godot/project.godot`
- [ ] Ubah `2d/snap/snap_2d_transforms_to_pixel=false` dan `2d/snap/snap_2d_vertices_to_pixel=false` agar seluruh UI `Control`, `TextureRect`, shader cat air Terarium, dan `Camera2D` terender mulus secara *sub-pixel*.
- [ ] Aktifkan `physics/common/physics_interpolation=true` (fitur bawaan Godot 4.7) agar `CharacterBody2D` (`PlayerOverworld2D`) dan kamera pengikut tetap halus pada monitor 60Hz/120Hz/144Hz.
- [ ] Pertahankan `texture_filter = 1` (`TEXTURE_FILTER_NEAREST`) secara lokal hanya pada node pixel-art (`OverworldWorld`, `GroundTileLayer`, `DecorTileLayer`, `YSortActors`, `PlayerSprite`) agar estetika pixel Overworld tetap tajam.

#### 2. Mipmap & Pemisahan Emblem Maskot vs Wordmark Statis (Tanpa Text Wobble)
**File target:** `scripts/pipeline/build_logo_assets.py`, `godot/assets/branding/tiny_bloomhide_full_vertical.png.import`, `godot/scenes/TitleScreen.tscn`, `godot/scripts/ui/TitleScreenController.gd`
- [ ] Perbarui `scripts/pipeline/build_logo_assets.py` untuk ikut merender `godot/assets/branding/tiny_bloomhide_emblem_clean.png` (512×512 transparan dari maskot Belalang Anggrek murni) serta `tiny_bloomhide_wordmark.png` (800×240 transparan untuk teks `"TINY Bloomhide"` + `"KECIL · MEKAR · TAK TERLIHAT"`), **tetap mempertahankan** `tiny_bloomhide_full_vertical.png` demi kompatibilitas test Sprint 19–21.
- [ ] Aktifkan `mipmaps/generate=true` pada seluruh `.png.import` di `godot/assets/branding/` lalu jalankan `Godot --editor --quit` agar *downscale filtering* bebas *shimmering*.
- [ ] Di `godot/scenes/TitleScreen.tscn`: tempatkan emblem maskot (`%MantisLogo` atau `%MascotEmblem` dengan `%MantisLogo` tetap terjaga kompatibilitasnya) secara terpisah dari wordmark/tagline statis sehingga **hanya maskot Belalang Anggrek** yang mengambang & bernapas lembut, sementara tipografi `"TINY Bloomhide"` tetap tajam dan stabil (tidak membesar-mengecil patah).
- [ ] Tingkatkan koreografi `_start_mascot_breathing()` di `godot/scripts/ui/TitleScreenController.gd` menggunakan konstanta bernama (`BREATHING_FLOAT_OFFSET_PX`, `BREATHING_ROTATION_RAD`, `BREATHING_SCALE_TARGET`, `BREATHING_CYCLE_DURATION_SEC`) dengan parallel `Tween` (`scale` + *organic gentle vertical float* `position.y` + micro-tilt ±1°) memakai kurva sinusoidal kontinu (`Tween.TRANS_SINE`, `Tween.EASE_IN_OUT`), serta tambahkan transisi masuk tombol menu (*staggered subtle fade-in* non-blocking).

#### 3. Haluskan Respons Pergerakan & Kamera Overworld + Micro-Tween UI
**File target:** `godot/scripts/overworld/PlayerOverworld2D.gd`, `godot/scripts/services/MobileSafeAreaService.gd`
- [ ] Tambahkan konstanta bernama `MOVE_ACCEL_PX_PER_SEC2` dan `MOVE_DECEL_PX_PER_SEC2` pada `PlayerOverworld2D.gd` (`move_toward` ringan ~0.04–0.06 detik saat start/stop) sehingga karakter terasa responsif namun tidak melompat kaku antar frame.
- [ ] Optimalkan konfigurasi `OverworldCamera`: atur `position_smoothing_speed` dengan konstanta bernama `CAMERA_SMOOTHING_SPEED` serta aktifkan `process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS` agar sinkron sempurna dengan `physics_interpolation=true`.
- [ ] Di `MobileSafeAreaService.gd`: pastikan setiap tween tombol (`_on_btn_down`, `_on_btn_up`) menghentikan tween aktif sebelumnya pada tombol yang sama (menyimpan referensi tween di `set_meta("_scale_tween", tw)` lalu `kill()`) agar ketukan cepat berulang tidak saling bertabrakan (*tween fighting*).

#### 4. Audit Regresi Visual & Suite Verifikasi Sprint 22
**File target:** `godot/scripts/tests/verify_sprint22_motion_polish.gd`, `tests/sprint22-motion-polish.test.ts`, `scripts/run_godot_tests.py`
- [ ] Buat `verify_sprint22_motion_polish.gd`: verifikasi `snap_2d_* == false`, `physics_interpolation == true`, konfigurasi mipmap branding PNG, tween `TitleScreen` berjalan mulus tanpa bertabrakan, akselerasi halus `PlayerOverworld2D`, serta anti-tween-fighting pada `MobileSafeAreaService`.
- [ ] Buat `tests/sprint22-motion-polish.test.ts`: validasi kontrak konstanta bernama, file konfigurasi `project.godot`, serta eksistensi aset & skrip Sprint 22.
- [ ] Daftarkan `verify_sprint22_motion_polish.gd` ke `scripts/run_godot_tests.py` dan ambil screenshot OpenGL3 (`OverworldWorld` zoom 2× + `TitleScreen`) untuk memverifikasi nol *tile seams* setelah `snap_2d` dimatikan.

---

### Analisis Trade-off & Risiko Produksi

| Risiko / Trade-off | Mitigasi |
|---|---|
| **Mematikan `snap_2d_transforms_to_pixel` berpotensi memunculkan celah 1px (*tile seams*) antar tile 32×32 di Overworld** | `TileSetAtlasSource` di Godot 4 memakai `use_texture_padding = true` secara default, ditambah `CAMERA_2D_PROCESS_PHYSICS` + `physics_interpolation=true`. Wajib diverifikasi visual lewat screenshot OpenGL3 di Overworld pada posisi koordinat pecahan. |
| **Kompatibilitas Test Sprint 20 (`verify_sprint20_title_screen.gd` & `sprint20-title-screen.test.ts`)** | Test Sprint 20 memeriksa `%MantisLogo`, `tiny_bloomhide_full_vertical.png`, `_start_mascot_breathing`, dan `BREATHING_SCALE_TARGET`. Kontrak nama node & konstanta tersebut **wajib dipertahankan**. |
| **Performa GPU Intel HD 620 / Mali-G51 (`gl_compatibility`)** | Mipmaps pada PNG kecil (512px) hampir tidak menambah beban VRAM (<1 MB), sementara `physics_interpolation` 2D jauh lebih ringan dibanding efek stutter rendering yang membebani mata pemain. |

---

**Depends on:** Sprint 21 — selesainya rebrand aset `Tiny Bloomhide` dan scene `TitleScreen.tscn`.  
**Definition of Done:**
- [ ] `snap_2d_transforms_to_pixel=false`, `snap_2d_vertices_to_pixel=false`, dan `physics_interpolation=true` aktif di `godot/project.godot`.
- [ ] Animasi logo `TitleScreen` mengambang dan bernapas mulus secara sub-pixel tanpa teks bergetar/pecah (*stair-stepping*).
- [ ] Screenshot OpenGL3 Overworld membuktikan tidak ada *tile seam* pada gerakan kamera/pemain.
- [ ] `bun run test` (40+ suite), `python scripts/run_godot_tests.py` (23/23 suite), dan `verify_layout_bounds.gd` lulus 100% tanpa error.
