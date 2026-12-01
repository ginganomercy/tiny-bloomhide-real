# Sprint Plan Ekspansi Lahan & Penyatuan Habitat Terarium (Sprint 5) — *The Amber Terrarium*

> **Konteks Masalah:** Pada tangkapan layar `/play`, Belalang Anggrek (`ORC_01`) sebelumnya tampak melayang di ruang udara kosong beserta bayangannya karena `STALKER_PERCHES` belum memiliki ranting fisik pijakan, `.habitat-floor` masih berupa pita datar, dan bayangan tidak terproyeksi ke permukaan kayu/lumut.

---

## Arsitektur Mikroekologi & Zona Pijakan Terarium

Setiap spesies menempati **zona biologis yang masuk akal** di atas pijakan fisik nyata (*foot-grounded contact constraint*):

| Zona Mikrohabitat | Ketinggian Normal `[0..1]` | Spesies Penghuni | Pijakan Fisik |
|---|---|---|---|
| **1. Kanopi Udara & Puncak Bunga** | `y = 0.30 – 0.47` | `MDW_01` (Kupu-kupu), `MRS_01` (Kunang-kunang) | Terbang kurva *Bezier* antar `airPerches` (*Lantana*, pucuk ranting, kanopi), proyeksi bayangan jatuh ke permukaan tanah |
| **2. Ranting Diagonal Utama** | `y = 0.36 – 0.79` | `ORC_01` (Belalang Anggrek) + `PUPA` menggantung | Berjalan naik-turun sepanjang `BRANCH_ORCHID_PERCH` dengan kaki terkunci tepat pada kayu miring (`footAnchorV = 0.88`) |
| **3. Teras Lahan Lumut, Kayu Lapuk & Batu** | `y = 0.56 – 0.89` | `MSH_03` (Kabuto), `MDW_02` (Kura Emas), `MSH_01` (Isopod), `EGG`/`JUVENILE` | Berpatroli di sepanjang `LOG_BARK_MAIN` & `MOSS_FLOOR_WIDE` dengan skala perspektif kedalaman & sudut kemiringan permukaan |

---

## Sprint 5A — *(Dilewati Sesuai Arahan)* Penyesuaian Grid CSS `.terrarium-layout`

- [x] *Dilewati:* Rasio kontainer `.glass-enclosure` (`1.55fr 1fr`) dipertahankan tanpa membongkar CSS layout; perluasan lahan dan pijakan dikerjakan langsung di kanvas diorama `TerrariumHabitatWorld` (Sprint 5B & 5C).

---

## Sprint 5B — *Hardscape* Fisik Terarium (Ranting Diagonal, Teras Lumut, Batu & Kolam Embun)

### 📂 Agent Context
- `data/terrarium_habitat.json` → konfigurasi *hardscape*, `walkableSplines`, `airPerches`, dan `footAnchorBySpecies`
- `preview/js/terrarium-habitat-world.js` → *renderer* lanskap multi-lapis konservatori & evaluasi kurva pijakan

#### 1. Skema Geometri *Hardscape* & Kurva Permukaan
**File target:** `data/terrarium_habitat.json`
- [x] Mendefinisikan `horizonY = 0.56`, `maxFloorY = 0.89`, `walkableSplines` (`BRANCH_ORCHID_PERCH`, `LOG_BARK_MAIN`, `MOSS_FLOOR_WIDE`), `airPerches`, dan `footAnchorBySpecies`.

#### 2. Renderer Hardscape Naturalis di `TerrariumHabitatWorld`
**File target:** `preview/js/terrarium-habitat-world.js`
- [x] Menggambar lanskap konservatori *botanical watercolor & sepia ink*: bukit lumut belakang (`horizonY = 0.56`), teras tanah & lumut bertingkat, batu kapur berlumut kiri, kolam embun dangkal, **cabang kayu diagonal `driftwood_main` berpucuk tunas anggrek** tempat pijakan `ORC_01`, serta rumput latar depan (*foreground grass*).

**Depends on:** Tidak ada  
**Definition of Done:**
- [x] `data/terrarium_habitat.json` lolos validasi test TypeScript (`npm test`).
- [x] Seluruh area kiri, tengah, hingga ranting kanan atas memiliki pijakan fisik alami (*zero dead empty sky*).

---

## Sprint 5C — *Foot-Grounding*, Proyeksi Bayangan Nyata & Jembatan Godot 4 + Spine

### 📂 Agent Context
- `preview/js/terrarium-sprite-animator.js` → *state machine* pergerakan & `_drawFxOverlay`
- `godot/` → proyek starter **Godot 4.3+ Mobile Landscape** + shader Rarity & loader GDScript

#### 1. Ikat Kaki Spesimen ke *Spline* Pijakan Fisik & Proyeksi Bayangan
**File target:** `preview/js/terrarium-sprite-animator.js`, `preview/game-vertical-slice.html`, `src/application/GameServerFacade.ts`
- [x] Mengikat `ORC_01` sepanjang `BRANCH_ORCHID_PERCH` serta kumbang/isopod sepanjang `LOG_BARK_MAIN` / `MOSS_FLOOR_WIDE` dengan rumus `centerYPx = footY * ch - spritePx * (anchorV - 0.5)`.
- [x] Bayangan serangga berpijak menempel tepat di kontak telapak kaki `(footX, footY)`, sedangkan bayangan penerbang (`MDW_01`, `MRS_01`) jatuh diproyeksikan ke permukaan tanah di bawahnya (`evalFloorHeightAtX`).

#### 2. Siapkan Struktur Proyek Godot 4 + Spine 2D Bridge
**File target:** `godot/project.godot`, `godot/shaders/wingspan_rarity.gdshader`, `godot/scripts/TerrariumSceneController.gd`, `godot/scenes/TerrariumMain.tscn`, `godot/README.md`
- [x] Menyiapkan proyek Godot 4 Mobile (`1280x720`), shader *Rarity Morph* (`COMMON → MYTHIC`) dengan proteksi pigmen daun, serta controller GDScript pembaca `terrarium_habitat.json` & `manifest.json`.

**Depends on:** Sprint 5B  
**Definition of Done:**
- [x] Seluruh serangga non-terbang menempel pada pijakan kayu/lumut di WebGL2 `/play` (*zero floating mantises*).
- [x] Berkas proyek starter Godot 4 tervalidasi lengkap bersama `tests/sprite-rig.test.ts` (`15/15` lulus).

---

## Sprint 5D — Integrasi Aset Lanjutan (*Spine / Godot / Post-Quota*) & Playtest Multi-Spesies

#### 1. Sambungkan Tanaman Inang & Fase Larva/Nimfa Penuh Saat Aset Siap
**File target:** `assets/sprites/manifest.json`
- [ ] Memasang *host plant* & fase larva/nimfa/kepompong *Wingspan* mandiri (baik dari *Spine 2D / DragonBones / Krita* maupun *image-generator* setelah reset kuota).

#### 2. Playtest Visual Langsung (`6/6` Slot Penuh) di Browser
**File target:** `http://127.0.0.1:4173/play`
- [ ] Verifikasi visual oleh user pada tampilan `/play` (`Ctrl + Shift + R`) dengan `ORC_01`, `MDW_01`, dan kumbang bergerak bersamaan di atas hardscape baru.
