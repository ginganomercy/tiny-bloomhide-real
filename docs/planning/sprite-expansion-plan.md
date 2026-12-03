# Planning Ekspansi Sprite & Animasi Multi-Pose — *The Amber Terrarium*

> **Tujuan:** Mengatasi kekakuan gerakan dari sistem saat ini (yang baru memiliki 1 gambar dewasa statis per spesies di `assets/sprites/`) dan menonaktifkan jalur tampilan SVG mentah lama (`specimen-studio.html`), agar animasi di layar **Mobile Landscape (`16:9`)** terlihat hidup, bervariasi, dan akurat secara biologis di setiap fase metamorfosis.

---

## Sprint 4A — Pembersihan Jalur Legacy & Standarisasi Resolusi Sprite Mobile

### 📂 Agent Context — Read before starting this Sprint
- `docs/game-knowledge-bible.md` → acuan *Dual-Contrast Visual* (*Wingspan* serangga + *Bold-Ink Chibi* NPC)
- `scripts/extract_cutouts.py` → pipeline ekstraksi PNG/WebP transparan saat ini
- `preview/wingspan-animator.html` → studio preview aktif

#### 1. Nonaktifkan Jalur Tampilan SVG Kasar dari Navigasi Utama
**File target:** `preview/specimen-studio.html`
- [x] Tandai `preview/specimen-studio.html` sebagai *archived/legacy wireframe* (arahkan pengguna ke `/` dan `/play`), serta pastikan tidak ada tautan aktif dari `wingspan-animator.html` atau `game-vertical-slice.html` menuju SVG mentah lama.

#### 2. Optimasi Resolusi & *Atlas Budget* di Skrip Ekstraksi
**File target:** `scripts/extract_cutouts.py`
- [x] Tambahkan konstanta bernama `TERRARIUM_SPRITE_MAX_DIM = 640` (untuk sprite kandang/ekspedisi agar hemat VRAM mobile, sambil menyimpan `1024px` hanya untuk tampilan *close-up* *Living Atlas*).
- [x] Tambahkan dukungan sub-folder per spesies (`assets/sprites/<speciesId>/<poseId>.webp`) dan generator otomatis `assets/sprites/manifest.json`.

#### 3. Schema Manifest Multi-Sprite (Seed Template)
**File target:** `assets/sprites/manifest.json`
- [x] Buat indeks manifest eksplisit untuk seluruh pose dan fase hidup tiap spesies:

```json
{
  "schemaVersion": 1,
  "maxTerrariumDimensionPx": 640,
  "speciesSprites": {
    "MDW_01": {
      "hostPlant": "assets/sprites/MDW_01/host_lantana.webp",
      "stages": {
        "EGG": "assets/sprites/shared/egg_lepidoptera.webp",
        "JUVENILE": "assets/sprites/shared/larva_swallowtail.webp",
        "PUPA": "assets/sprites/shared/pupa_chrysalis.webp"
      },
      "imagoPoses": {
        "IDLE_PERCHED": "assets/sprites/MDW_01/imago_perched.webp",
        "WINGS_OPEN": "assets/sprites/MDW_01/imago_wings_open.webp",
        "FLIGHT_GLIDE": "assets/sprites/MDW_01/imago_flight.webp"
      }
    }
  }
}
```

**Depends on:** Tidak ada (fondasi sebelum menggambar banyak pose baru)  
**Definition of Done:**
- [x] Tidak ada tombol navigasi di `/` atau `/play` yang membawa pemain ke halaman SVG mentah lama.
- [x] `scripts/extract_cutouts.py` menghasilkan sprite `<= 640px` berukuran `~16–105 KB` per file WebP tanpa mengorbankan ketajaman tepi.

---

## Sprint 4B — Sprite Fase Metamorfosis Nyata (`EGG`, `JUVENILE`, `PUPA`) + *Host Plant* Terpisah

### 📂 Agent Context — Read before starting this Sprint
- `docs/species-encyclopedia.md` → pembagian famili *Holometabola* vs *Hemimetabola*
- `docs/game-systems-logic.md` → siklus `EGG -> JUVENILE -> PUPA -> IMAGO`

#### 1. Buat Template Sprite Fase Muda Bergaya *Wingspan* (Shared per Famili)
**File target:** `assets/sprites/shared/egg_lepidoptera.webp`
- [x] Aset telur *Wingspan* bersih tersedia: `assets/sprites/shared/egg_lepidoptera.webp` & `egg_beetle_cluster.webp`.
- [ ] Aset larva/nimfa/kepompong asli (`larva_swallowtail.webp`, `larva_beetle_grub.webp`, `nymph_orchid_mantis.webp`, `pupa_chrysalis.webp`) masih **menunggu ilustrasi terpisah asli** (placeholder prosedural dibersihkan agar tidak menurunkan kualitas *Wingspan*).

#### 2. Pisahkan *Host Plant* dari Serangga untuk 6 Spesies
**File target:** `assets/sprites/MDW_01/host_lantana.webp`
- [x] `MDW_01` memiliki *host plant* *Lantana camara* mandiri yang bersih (`host_lantana.webp`).
- [ ] *Host plant* mandiri 5 spesies lain (`host_orchid`, `host_moss_branch`, `host_morning_glory`, `host_limestone_moss`, `host_lotus_reed`) masih menunggu ilustrasi terpisah bersih tanpa serangga.

**Depends on:** Sprint 4A — memerlukan konvensi folder `assets/sprites/<ID>/` dan resolusi `640px`.  
**Definition of Done:**
- [x] Di `/play`, fase `EGG` memakai ilustrasi telur asli; fase `JUVENILE`/`PUPA` sementara memakai fallback *Wingspan* bersih (tanpa placeholder vektor/SDF).
- [ ] Kelima *host plant* tersisa dipisah dari ilustrasi mandiri setelah aset asli siap.

---

## Sprint 4C — Ekspansi *Multi-Pose* Aktif untuk 6 Spesies *Vertical Slice*

### 📂 Agent Context — Read before starting this Sprint
- `assets/references/` → *style anchor* warna & teknik pensil warna *Wingspan* tiap spesies
- `data/wingspan_rigs.xml` → daftar 6 spesies *Vertical Slice*

#### 1. Kupu-kupu & Kunang-kunang (2 Spesies Terbang — Pose Aktif Terisolasi)
**File target:** `assets/sprites/MDW_01/imago_wings_open.webp`
- [x] **`MDW_01` (Kupu-kupu Ekor Layang):** `imago_perched.webp`, `imago_wings_open.webp`, dan `imago_flight.webp` siap & bersih.
- [x] **`MRS_01` (Kunang-kunang Sinkron):** `imago_perched_glow.webp` terisolasi bersih + fallback `MRS_01_cutout.webp`; 2 pose terbang tambahan menunggu ilustrasi asli.

#### 2. Belalang Anggrek, Kumbang & Isopod (Pose Aktif + Pelat Utama Bersih)
**File target:** `assets/sprites/ORC_01/imago_strike.webp`
- [x] **`ORC_01` (Belalang Anggrek):** `imago_sway.webp`, `imago_alert.webp`, dan `imago_strike.webp` terisolasi bersih.
- [ ] **`MSH_03`, `MDW_02`, `MSH_01`:** Sementara memakai pelat utama *Wingspan* bersih (`*_cutout.webp`) dengan rig FK & perilaku gerak di terarium sambil menunggu pose terpisah bebas-latar.

**Depends on:** Sprint 4B — memerlukan *host plant* terpisah agar serangga dapat berganti pose di atas tanaman yang sama.  
**Definition of Done:**
- [x] Tidak ada sprite tambalan kasar/berlubang pada `assets/sprites/manifest.json` (`MDW_01` dan `ORC_01` sudah 3 pose terisolasi penuh; spesies lain memakai pelat bersih).
- [x] Total ukuran paket sprite WebP berada di bawah `3.0 MB`.

---

## Sprint 4D — *State-Driven Sprite Animator* di Terarium Kaca Landscape

### 📂 Agent Context — Read before starting this Sprint
- `preview/game-vertical-slice.html` → layar *Landscape 16:9* Terarium Kaca
- `src/domain/RigLoader.ts` → loader konfigurasi visual

#### 1. Mesin Transisi Pose & Gerak Bebas di Kandang Terarium
**File target:** `preview/js/terrarium-sprite-animator.js` & `preview/js/wingspan-rig-engine.js`
- [x] Bangun *state machine* animasi + rig FK hierarkis `MAX_RIG_BONES = 6` + *dual-texture cross-fade* (`POSE_BLEND_MS = 220`):
  - Kupu-kupu (`MDW_01`) & Kunang-kunang (`MRS_01`) berpindah bebas antar bunga/tanaman inang (`PERCHED -> FLYING -> PERCHED`) dengan lintasan Bezier & kepakan bergantian.
  - Isopod (`MSH_01`) & Kumbang (`MSH_03`, `MDW_02`) berpatroli bolak-balik di lantai terarium (*step-cycle* `CRAWL_A` ↔ `CRAWL_B`).
  - *Tap-Reactive* memicu pose khusus + pegas teredam (*Isopod* menggulung, *Belalang* pose serang, *Kumbang* mengangkat tanduk, *Kumbang Emas* tameng merah, *Kunang-kunang* cahaya lentera).

#### 2. Uji Performa & Playtest Ulang di Perangkat Mobile Landscape
**File target:** Playtest Browser Chrome (`http://127.0.0.1:4173/` & `/play`)
- [ ] Verifikasi visual langsung di Chrome (memerlukan *remote debugging* Chrome `DevToolsActivePort` yang diaktifkan user pada host).

**Depends on:** Sprint 4C — memerlukan seluruh sprite *multi-pose* dan `manifest.json`.  
**Definition of Done:**
- [x] Mesin rig FK WebGL2, transisi pose, dan *state machine* terpasang di `/` dan `/play` serta lulus pengecekan sintaks & integrasi API HTTP.
- [x] Seluruh test TypeScript (`npm test`) dan validasi `manifest.json` lulus 100% (`14/14`).
