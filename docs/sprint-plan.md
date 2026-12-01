# Sprint Plan Produksi Detail — *The Amber Terrarium* (`game-dev`)

> **Orientasi & Layar:** Mobile **Landscape (`16:9` Horizontal)** — kandang terarium kaca interaktif + panel inspektor samping, meja konter toko, dan buku terbuka *The Living Atlas*.  
> **Keputusan Arsitektur Visual & Animasi (Anti-Distorsi & Anti-Slop):**  
> 1. **Gaya Ilustrasi:** *Wingspan Naturalist* (pensil warna, arsiran grafit halus, dan cat air di atas *parchment*) untuk serangga & tanaman inang; *Bold-Ink Chibi* (`#2B2118`) untuk karakter manusia.  
> 2. **Aturan Anti-Distorsi (*Rigid vs Soft Skinning*):**  
>    - **Jangan** mendeformasi satu gambar datar secara melingkar pada bagian **kitin keras** (cangkang kumbang, tanduk, kaki) atau **sayap bertumpuk** (kupu-kupu)—itu menghasilkan efek karet meleleh (*jelly distortion*).  
>    - **Solusi Produksi:** Setiap spesimen *Wingspan* dipotong menjadi **Layer PNG Transparan Terpisah** (*Layered Cutout + Spine 2D / WebGL Layer Rigging*) dengan aturan: **transformasi kaku (`rigid rotation/hinge`) untuk kitin & sayap**, serta **deformasi halus (`soft bend`) hanya untuk antena, daun, dan ayunan bunga**.  
> 3. **Ciri Khas Latar Belakang (*3-Plane Biome Backdrop*):** Setiap serangga tampil di lingkungan bioma aslinya (*Sunlit Meadow*, *Mossy Hollow*, *Orchid Mist Ridge*, *Lantern Marsh*, *Amber Canopy*) dengan siluet latar, pencahayaan khas, dan partikel atmosfer unik.

---

## Sprint 0 — Fondasi Data, *Mesh Rigging* & Standar Pemotongan Layer

### 📂 Agent Context — Read before starting this Sprint
- `docs/game-knowledge-bible.md` → acuan jiwa game, 5 bioma, dan karakter *Bold-Ink Chibi*
- `docs/game-systems-logic.md` → acuan konstanta bernama & skema data
- `data/species_registry.xml` → daftar 6 spesies *Vertical Slice* & palet *Rarity*
- `data/wingspan_rigs.xml` → konfigurasi *biome backdrop*, konstanta shader, dan tulang animasi

#### 1. Pemisahan Layer PNG Transparan dari Referensi *Wingspan*
**File target:** `assets/sprites/MDW_01/layers_spec.json` *(serta folder `assets/sprites/ORC_01/` & `assets/sprites/MSH_03/`)*
- [ ] **Kupu-kupu Ekor Layang (`MDW_01`):** Potong & *inpaint* area tertutup menjadi **6 layer PNG transparan**:
  1. `host_lantana_branch.png` (ranting + daun + bunga Lantana utuh tanpa kupu-kupu)
  2. `wing_far.png` (sayap belakang/jauh — berputar di belakang badan dengan *perspective hinge*)
  3. `body_thorax_legs.png` (toraks, abdomen, kaki mencengkeram, kepala)
  4. `proboscis_antennae.png` (belalai melingkar + sepasang antena independen)
  5. `wing_near.png` (sayap depan/dekat — mengepak bebas di atas toraks tanpa menarik bunga)
  6. `rarity_mask.png` (masking area non-hijau untuk *Color Morph* & *Mythic Iridescent*)
- [ ] **Kumbang Tanduk Kabuto (`MSH_03`):** Potong menjadi **5 layer PNG transparan**:
  1. `host_moss_branch.png` (kulit ek + lumut + pakis terpisah agar daun pakis bisa bergoyang sendiri)
  2. `legs_far.png` (kaki sisi jauh)
  3. `carapace_body.png` (elitron & pronotum keras — memakai *rigid weight-shift*, **nol distorsi karet**)
  4. `head_y_horn.png` (kepala + tanduk Y — berotasi kaku pada sendi leher dengan *head-nod* alami)
  5. `legs_near.png` (kaki sisi dekat menapak di kulit kayu)
- [ ] **Belalang Anggrek (`ORC_01`):** Potong menjadi **5 layer PNG transparan**:
  1. `host_orchid_stem.png` (tangkai & bunga anggrek mekar)
  2. `legs_petal_back.png` (kaki kelopak belakang)
  3. `abdomen_thorax.png` (badan utama berayun lembut meniru bunga)
  4. `forelegs_raptorial.png` (tangan depan berduri dengan gerak siaga/serang tegas)
  5. `head_antennae.png` (kepala segitiga + antena bergetar halus)

#### 2. Skema XML Rig & Konfigurasi Ciri Khas Bioma
**File target:** `data/wingspan_rigs.xml`
- [ ] Definisikan elemen `<BiomeBackdrop>` untuk tiap spesies agar memiliki palet atmosfer, tipe pencahayaan, dan partikel ciri khas masing-masing (`SUNLIT_MEADOW`, `MOSSY_HOLLOW`, `ORCHID_MIST_RIDGE`, `LANTERN_MARSH`).
- [ ] Pastikan `src/domain/RigLoader.ts` memvalidasi setiap `<BiomeBackdrop>` dan mode gerak tulang (`RIGID_HINGE` vs `SOFT_SWAY`).

#### 3. Upgrade Preview Studio Lokal (*Biome Backdrop + Anti-Distortion*)
**File target:** `preview/wingspan-animator.html`
- [ ] Render **3-layer Biome Backdrop** unik di belakang setiap serangga (langit/kertas bernuansa bioma + siluet flora jarak jauh + *god-rays / mist / raindrop* + partikel khas bioma).
- [ ] Pisahkan mode gerak **kaku (*rigid*)** untuk kitin kumbang dan **mikro-gerakan terkontrol** agar tidak tampak seperti distorsi karet (*culun*), serta dukung mode *multi-layer PNG* saat file di `assets/sprites/` sudah tersedia.

**Depends on:** Tidak ada (Sprint pembuka)  
**Definition of Done:**
- [ ] `data/wingspan_rigs.xml` & `data/species_registry.xml` lulus validasi XML tanpa error.
- [ ] `npm test` lulus 100% (validasi rig, konstanta, dan path aset).
- [ ] Di `preview/wingspan-animator.html`, ketiga serangga tampil dengan latar bioma yang langsung bisa dibedakan sekilas mata dan tanpa efek distorsi karet pada cangkang kumbang maupun bunga Lantana.

---

## Sprint 1 — Lengkapi 3 Spesies Sisa & Aset Karakter *Bold-Ink Chibi*

### 📂 Agent Context — Read before starting this Sprint
- `docs/species-encyclopedia.md` → detail `MDW_02`, `MSH_01`, dan `MRS_01`
- `docs/game-knowledge-bible.md` → deskripsi 5 NPC & harmonisasi tinta `#2B2118`
- `assets/references/` → patokan kualitas *Wingspan* untuk 3 spesies pertama

#### 1. Produksi Referensi & Layer PNG 3 Spesies *Vertical Slice* Berikutnya
**File target:** `assets/sprites/MRS_01/layers_spec.json`
- [ ] Buat ilustrasi bergaya *Wingspan* + pemotongan layer untuk:
  - **Kumbang Kura-kura Emas (`MDW_02`)** di atas daun ubi jalar berembun (*Sunlit Meadow*).
  - **Isopod Bebek Karet (`MSH_01`)** di atas kayu lapuk berlumut & jamur kecil (*Mossy Hollow*).
  - **Kunang-kunang Sinkron (`MRS_01`)** terbang di atas daun teratai malam dengan layer `photophore_glow.png` terpisah (*Lantern Marsh*).

#### 2. Aset Karakter *Bold-Ink Chibi* (3 NPC Awal) & Bingkai UI Terarium
**File target:** `assets/sprites/characters/NPC_mira_halim_sheet.png`
- [ ] Gambar potret *Bold-Ink Chibi* (garis tinta tegas `#2B2118`, proporsi 1:2.2) untuk **Dr. Mira Halim**, **Pak Bram**, dan **Bu Sekar** dengan 3 variasi ekspresi (`neutral`, `amazed`, `worried`).
- [ ] Buat bingkai terarium kayu/kuningan 9-slice (`assets/sprites/ui/terrarium_brass_frame.png`) yang menyatu dengan kertas *parchment*.

**Depends on:** Sprint 0 — standar pemotongan layer dan *shader masking* dari Sprint 0.  
**Definition of Done:**
- [ ] Ke-6 spesies *Vertical Slice* memiliki layer aset lengkap dan tervalidasi oleh `RigLoader.ts`.
- [ ] Total ukuran aset terkompresi (WebP/PNG) untuk 6 spesies + 3 NPC di bawah `3.5 MB`.

---

## Sprint 2 — Mesin Game Inti & Integrasi *Pipeline* Terarium

### 📂 Agent Context — Read before starting this Sprint
- `docs/game-systems-logic.md` → Bagian 3–6 (*Biome Vitality*, *Breeding*, *Offline Care*, *Economy*)
- `src/domain/BreedingResolver.ts` & `src/application/TerrariumSimulationService.ts`

#### 1. Hubungkan Logika Domain TypeScript ke *Interactive Terrarium UI*
**File target:** `src/application/TerrariumSessionController.ts`
- [ ] Sambungkan `TerrariumSimulationService`, `BreedingResolver`, dan `AtomicSaveStore` ke antarmuka web/mobile interaktif sehingga pemain bisa menyemprot air (`applyMistSpray`), memberi makan *diet morph* (`applyDietFeed`), mengawinkan serangga, dan melihat perubahan *Rarity* secara langsung pada shader GPU.

#### 2. Sistem Ekspedisi Bioma & *Tag-Based Order Shop*
**File target:** `src/application/ShopLoopController.ts`
- [ ] Hubungkan `ExpeditionService` (*Capture* vs *Release to Wild* yang mengubah visual bioma) dan `OrderMatchingService` untuk melayani pelanggan reguler + 3 NPC cerita awal.

**Depends on:** Sprint 0 dan Sprint 1 — memerlukan seluruh 6 spesies dan aset karakter NPC.  
**Definition of Done:**
- [ ] Seluruh unit test *Breeding*, *Pity Hard Cap*, *Offline Catch-up*, *Biome Vitality*, *Order Matching*, dan *Atomic Save* lulus 100%.
- [ ] Sesi bermain penuh **Hari 1–3** dapat dimainkan *end-to-end* di browser/mobile WebView dengan `60 FPS` stabil.

---

## Sprint 3 — Narasi *Ink*, Monetisasi F2P Sandbox & *Blind Playtest*

### 📂 Agent Context — Read before starting this Sprint
- `docs/game-knowledge-bible.md` → Act I & dilema moral Tuan Darmawan
- `docs/game-systems-logic.md` → Bagian 6C (*Rewarded Ads* non-predatory)

#### 1. Integrasi Dialog Bercabang & *The Living Atlas*
**File target:** `data/story/act1_vertical_slice.json`
- [ ] Implementasikan alur cerita Act I (termasuk tawaran pertama Tuan Darmawan) dan buku ensiklopedia *The Living Atlas* yang menampilkan fakta sains nyata + *lineage* induk.

#### 2. Simulasi Ekonomi F2P & *Blind Playtest* Mobile
**File target:** `docs/playtest-vertical-slice-report.md`
- [ ] Tambahkan *adapter* mock `IAdRewardPort` (*Warmth Lamp* potong 50% waktu kepompong) dan ukur feedback dari 10–15 *playtester* mobile kasual (kualitas animasi tanpa distorsi, keterbacaan UI 1-tangan, dan daya tarik bioma).

**Depends on:** Sprint 2 — memerlukan *loop* toko, terarium, dan ekspedisi yang sudah berjalan.  
**Definition of Done:**
- [ ] Tidak ada *crash* atau *error* tak tertangani di log terstruktur selama sesi playtest 15 menit.
- [ ] Laporan *playtest* dan hasil *tuning* konstanta `species_registry.xml` terdokumentasi di `docs/playtest-vertical-slice-report.md`.
