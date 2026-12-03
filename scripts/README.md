# 🛠️ Direktori Skrip & Alat Pipeline — *Tiny Bloomhide*

Direktori ini memuat alat otomasi pengembang untuk sinkronisasi aset, kompilasi data registri XML, pembuatan sprite pixel overworld, konfigurasi build Android CI, dan pengujian headless Godot 4.

---

## 📁 Struktur Direktori

```text
scripts/
├── ci/                                      # Utilitas CI/CD GitHub Actions (typed CLI + unit tests)
│   ├── configure_android_export.py          # Konfigurasi EditorSettings, keystore, & android_source.zip
│   └── test_configure_android_export.py     # Unit test konfigurasi ekspor Android
├── pipeline/                                # Sumber tunggal aktif build & sinkronisasi aset
│   ├── sync_godot_assets.py                 # Kompilasi registri XML + sinkronisasi data/sprite ke godot/
│   ├── build_pixel_overworld_assets.py      # Generator tileset 32x32, sprite 4-arah, dan peta VALLEY_HUB
│   └── build_logo_assets.py                 # Pemroses aset branding emblem & wordmark Tiny Bloomhide
├── tools/                                   # Alat bantu utilitas offline & server pratinjau
│   ├── dev-server.mjs                       # Server HTTP lokal untuk WebGL2 legacy preview
│   ├── build_app_icons.py                   # Generator ikon aplikasi multi-ukuran (192/512/1024)
│   ├── build_sprint11_species_cutouts.py    # Pemroses flood-fill transparan & resize WebP 6 spesies
│   ├── cutout_clean_species.py              # Pembersih latar belakang ilustrasi naturalis
│   ├── extract_cutouts.py                   # Ekstraksi cutout dari piringan ilustrasi
│   └── synthesize_stage_and_pose_assets.py  # Pembantu sintesis variasi pose dan siklus hidup
├── run_godot_tests.py                       # Runner headless test suites Godot 4 (23 suites)
├── run_ts_tests.mjs                         # Runner test TypeScript lintas platform
├── sync_godot_assets.py                     # Thin wrapper -> pipeline/sync_godot_assets.py
├── build_pixel_overworld_assets.py          # Thin wrapper -> pipeline/build_pixel_overworld_assets.py
└── dev-server.mjs                           # Thin wrapper -> tools/dev-server.mjs
```

---

## ⚡ Perintah CLI Pengembang (`package.json`)

| Perintah | Fungsi | Target Skrip |
|---|---|---|
| `bun run sync:assets` | Kompilasi registri XML dan sinkronisasi WebP/JSON ke `godot/` | `scripts/pipeline/sync_godot_assets.py` |
| `bun run build:pixel` | Re-generate pixel tileset 32x32, player/NPC sheet, peta JSON | `scripts/pipeline/build_pixel_overworld_assets.py` |
| `bun run build:icons` | Re-generate aset emblem & wordmark Tiny Bloomhide | `scripts/pipeline/build_logo_assets.py` |
| `bun run preview` | Menjalankan local preview server WebGL2 legacy | `scripts/dev-server.mjs` → `scripts/tools/dev-server.mjs` |
| `bun run test` | Menjalankan suite pengujian TypeScript / Node.js test runner | `tsc && node scripts/run_ts_tests.mjs` |
| `bun run test:godot` | Menjalankan seluruh pengujian headless Godot 4 | `python scripts/run_godot_tests.py` |
| `bun run verify:all` | Validasi komprehensif: sync assets + TS tests + headless Godot | Seluruh pipeline |
| `bun run build:windows` | Ekspor rilis Windows Desktop x86_64 via CLI Godot | Godot export preset |
| `bun run build:android` | Ekspor rilis Android AAB via CLI Godot | Godot export preset |
| `bun run build:apk` | Ekspor rilis Android APK via CLI Godot | Godot export preset |
| `bun run run:game` | Menjalankan game langsung via Godot runtime (`opengl3`) | Godot binary |
| `bun run run:editor` | Membuka project di Godot Editor GUI | Godot binary |
