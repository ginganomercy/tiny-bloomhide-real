# 🛠️ Direktori Skrip & Alat Pipeline — *The Amber Terrarium*

Direktori ini memuat alat otomasi pengembang untuk sinkronisasi aset, kompilasi data registri, pembuatan sprite pixel overworld, dan pengujian headless Godot 4.
Struktur ditata ulang pada **Sprint 17 (Repo Hygiene & Developer CLI)** untuk memisahkan skrip pipeline produksi dari alat utilitas offline.

---

## 📁 Struktur Direktori

```
scripts/
├── pipeline/                              # Pipeline build & sinkronisasi aset aktif
│   ├── sync_godot_assets.py               # Kompilasi registri XML + sinkronisasi data/sprite ke godot/
│   └── build_pixel_overworld_assets.py    # Generator tileset 32x32, sprite 4-arah, dan peta VALLEY_HUB
├── tools/                                 # Alat bantu utilitas offline & server pratinjau
│   ├── dev-server.mjs                     # Server HTTP lokal untuk WebGL2 browser preview
│   ├── build_sprint11_species_cutouts.py  # Pemroses flood-fill transparan & resize WebP 6 spesies
│   ├── cutout_clean_species.py            # Pembersih latar belakang ilustrasi naturalis
│   ├── extract_cutouts.py                 # Ekstraksi cutout dari piringan ilustrasi
│   └── synthesize_stage_and_pose_assets.py# Pembantu sintesis variasi pose dan siklus hidup
├── run_godot_tests.py                     # Runner headless test suites Godot 4 (17 suites)
├── sync_godot_assets.py                   # Stub kompatibilitas mundur -> pipeline/sync_godot_assets.py
├── build_pixel_overworld_assets.py        # Stub kompatibilitas mundur -> pipeline/build_pixel_overworld_assets.py
└── dev-server.mjs                         # Stub server preview lokal
```

---

## ⚡ Perintah CLI Pengembang (`package.json`)

| Perintah | Fungsi | Target Skrip |
|---|---|---|
| `bun run sync:assets` | Kompilasi registri XML dan sinkronisasi WebP/JSON ke `godot/` | `scripts/pipeline/sync_godot_assets.py` |
| `bun run build:pixel` | Re-generate pixel tileset 32x32, player/NPC sheet, peta JSON | `scripts/pipeline/build_pixel_overworld_assets.py` |
| `bun run preview` | Menjalankan local preview server WebGL2 (port 4173) | `scripts/dev-server.mjs` / `scripts/tools/dev-server.mjs` |
| `bun run test` | Menjalankan suite pengujian TypeScript / Node.js test runner | `tsc && node --test dist/tests` |
| `bun run test:godot` | Menjalankan seluruh pengujian headless Godot 4 | `python scripts/run_godot_tests.py` |
| `bun run verify:all` | Validasi komprehensif: sync assets + unit test + headless Godot | Seluruh pipeline |
| `bun run build:windows`| Ekspor rilis Windows Desktop x86_64 via CLI Godot | Godot export preset |
| `bun run build:android`| Ekspor rilis Android APK/AAB via CLI Godot | Godot export preset |
| `bun run run:game` | Menjalankan game langsung via Godot runtime (GLES3) | Godot binary |
| `bun run run:editor` | Membuka project di Godot Editor GUI | Godot binary |
