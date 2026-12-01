# Master Sprint Plan v2 — *The Amber Terrarium: Hybrid Pixel Overworld & Naturalist Conservatory*

> **Visi Produk Final (Arsitektur Kombinasi):**
> 1. **Gameplay Eksplorasi Utama — *Pokémon-Style Top-Down Pixel Overworld* (`1280×720` Mobile Landscape):** Pemain menggerakkan karakter naturalis **4 arah (Atas, Bawah, Kiri, Kanan)** menyusuri Desa Lembah Kabut & 5 Bioma Habitat untuk mencari serangga liar di rumput bergoyang, menghindari suara berisik (*stealth*), berinteraksi dengan NPC (**Bu Sekar**, **Pak Bram**, **Dr. Mira Halim**, **Tuan Darmawan**), membaca papan ekologi, dan memulihkan *Biome Vitality*.
> 2. **Konservatori Terarium Visual (*Clean Sanctuary*):** Pintu Rumah Kaca di peta membawa pemain masuk ke ruang diorama cat air *Wingspan* yang bersih dan tenang (tanpa teks panjang yang menutup layar) untuk merawat metamorfosis (`EGG → JUVENILE → PUPA → IMAGO`), mengatur suhu/kelembapan, dan memberi pakan *Diet Morph*.
> 3. **Ensiklopedia & Lab (*Pokédex Serangga*):** Seluruh penjelasan mendalam (taksonomi, alasan mikroklimat, peran ekologi, siklus metamorfosis, konservasi, pin anatomi UV, dan kuis naturalis) dipusatkan di halaman **Ensiklopedia / Atlas**, bukan di HUD Terarium.

---

## Ringkasan Fondasi Terkini (Sprint 1–5 Selesai)

| Sprint | Cakupan Selesai | Bukti Artefak Utama |
|---|---|---|
| **Sprint 1–2** | *Save* atomik, simulasi metamorfosis, nol *permadeath* (*dormant*), rig bioma | `godot/scripts/services/GameStateService.gd`, `godot/scripts/InsectCreature2D.gd` |
| **Sprint 3** | Halaman Koleksi & Ensiklopedia (*Atlas + Lensa Anatomi UV + Kuis*) | `godot/scenes/CollectionCatalog.tscn`, `godot/scripts/CollectionCatalogController.gd` |
| **Sprint 4** | Ekspedisi Bioma, *BiomeVitality*, identifikasi jejak, mini-game jaring, lepas liar | `godot/scenes/FieldExpedition.tscn`, `godot/scripts/FieldExpeditionController.gd` |
| **Sprint 5** | Lab Breeding Genetika, *Diet Morph*, *Pity Hard Cap*, Konter Cerita Babak I | `godot/scenes/BreedingShop.tscn`, `godot/scripts/BreedingShopController.gd` |

---

## Sprint 6 — *Clean UI* Terarium & Pemusatan Detail Biologis di Ensiklopedia

### 📂 Agent Context — Read before starting this Sprint
- `godot/scenes/TerrariumMain.tscn` → struktur `TopHudLayer` dan `BottomDock` saat ini
- `godot/scripts/TerrariumSceneController.gd` → `_refresh_hud()` yang masih merender `microclimateReason` panjang di bilah bawah
- `godot/scenes/CollectionCatalog.tscn` → layout *Inspector* Ensiklopedia sebelah kanan
- `godot/scripts/CollectionCatalogController.gd` → `_populate_atlas_inspector()` dan pemilih tab awal
- `godot/scripts/services/GameStateService.gd` → state bersama lintas scene

#### 1. Rampingkan HUD `TerrariumMain` Agar Lapang & Profesional (*Visual-First*)
**File target:** `godot/scenes/TerrariumMain.tscn`, `godot/scripts/TerrariumSceneController.gd`
- [ ] Ganti `BottomDock` (`offset_top = -102.0`) menjadi dock melayang tipis (`TERRARIUM_DOCK_MAX_HEIGHT = 68`, margin bawah `10px`) sehingga area pandang konservatori kaca mendominasi `>= 82%` tinggi layar.
- [ ] Hapus teks paragraf `microclimateReason` dari `TerrariumMain`; ganti dengan **indikator status 1 baris ringkas**: `Iklim Ideal ✓` (hijau) atau `Iklim Kurang Ideal ⚠ (Target 24–29°C · 55–75%)` (oranye) atau `Dorman — Perlu Embun & Pakan` (merah).
- [ ] Kecilkan `SpecimenStrip` menjadi *pill chip* kompak horizontal (tinggi maks `34px`) dengan pengguliran horizontal (`ScrollContainer`) bila slot melebihi `4`.
- [ ] Rampingkan tombol aksi perawatan (`Embun`, `Pakan`, `Morf -35`, `? Info`) agar tinggi tombol seragam `36–40px` tanpa tertarik melar vertikal.

#### 2. Deep-Link `Terarium → Ensiklopedia` & Pengayaan Kartu Ilmu di Atlas
**File target:** `godot/scripts/services/GameStateService.gd`, `godot/scripts/TerrariumSceneController.gd`, `godot/scenes/CollectionCatalog.tscn`, `godot/scripts/CollectionCatalogController.gd`
- [ ] Tambah `pending_atlas_species_id: String = ""` di `GameStateService` serta tombol `? Info` di HUD Terarium yang langsung membuka `CollectionCatalog.tscn` pada tab **Atlas & Lensa Anatomi** dengan spesies tersebut terpilih.
- [ ] Perkayas tab Atlas di `CollectionCatalogController.gd` agar memuat bagian **Panduan Perawatan & Habitat** secara lengkap: rentang `idealTempMinC..MaxC` & `idealHumidityMinPct..MaxPct`, daftar `preferredDiets` + tag `Diet Morph`, bioma asal + status *Biome Vitality* saat ini, dan nilai dasar koin.

#### 3. Verifikasi Layout Clean UI `720p` & Deep-Link
**File target:** `godot/scripts/tests/verify_sprint6_clean_ui.gd`
- [ ] Uji otomatis bahwa tinggi minimum `BottomDock` di `TerrariumMain.tscn` `<= 78px` dan `ClimateReasonLabel` tidak melebihi 1 baris ringkas (`text.length() <= 64`).
- [ ] Uji transisi `open_species_in_atlas("ORC_01")` memilih `active_tab = "ATLAS"` & `selected_key = "ORC_01"`.

**Depends on:** Sprint 5 — memerlukan seluruh scene navigasi & `GameStateService` aktif.  
**Definition of Done:**
- [ ] `TerrariumMain.tscn` tidak lagi menampilkan paragraf penjelasan biologis panjang; seluruh detail ilmiah terbaca utuh di tab Atlas `CollectionCatalog`.
- [ ] `verify_sprint6_clean_ui.gd` & seluruh test Sprint 1–5 + `npm test` lulus `100%` tanpa `SCRIPT ERROR`.

---

## Sprint 7 — Fondasi Aset Pixel Overworld (`32×32`) & Skema Peta Bioma Lembah Kabut

### 📂 Agent Context — Read before starting this Sprint
- `godot/project.godot` → pengaturan viewport `1280×720` (`canvas_items` stretch)
- `godot/data/species_catalog.json` → 5 bioma (`SUNLIT_MEADOW`, `MOSSY_HOLLOW`, `ORCHID_MIST_RIDGE`, `LANTERN_MARSH`, `AMBER_CANOPY`)
- `docs/game-knowledge-bible.md` → palet warna *parchment* & tinta `#2B2118` agar dunia pixel harmonis dengan UI

#### 1. Pipeline & Generator Sprite/Tileset Pixel Crisp (`NEAREST` Filter)
**File target:** `scripts/build_pixel_overworld_assets.py`, `godot/assets/pixel/overworld_tileset.png`, `godot/assets/pixel/player_naturalist_sheet.png`, `godot/assets/pixel/npc_overworld_sheet.png`, `godot/assets/pixel/wild_critter_bubbles.png`
- [ ] Definisikan konstanta grid `PIXEL_TILE_SIZE = 32`, `PLAYER_SPRITE_WIDTH = 32`, `PLAYER_SPRITE_HEIGHT = 48`, `WALK_FRAMES_PER_DIR = 4` (arah: `DOWN`, `UP`, `LEFT`, `RIGHT`).
- [ ] Pastikan seluruh resource pixel memakai `texture_filter = TEXTURE_FILTER_NEAREST` secara eksplisit per node agar tidak merusak filter halus (*linear*) pada lukisan cat air Terarium.
- [ ] Hasilkan tileset utama: rumput lembah, jalan batu, air kolam animasi 2-frame, semak tinggi (*tall grass* pemicu encounter), rumpun lantana, kayu lumut lapuk, tebing anggrek berkabut, jembatan kayu rawa lentera, pagar, dan fasad bangunan **Rumah Kaca Konservatori**.

#### 2. Skema Data Peta & Zona Bioma JSON (*Inline Seed Template*)
**File target:** `godot/data/overworld_maps.json`
- [ ] Buat peta hub terhubung **`VALLEY_HUB`** (`40×26` tile) yang membagi lembah menjadi zona **Konservatori Pusat** (pintu masuk Terarium & Lab/Konter) + 4 jalur arah menuju zona bioma aktif (`SUNLIT_MEADOW` timur, `MOSSY_HOLLOW` barat, `ORCHID_MIST_RIDGE` utara, `LANTERN_MARSH` selatan) menggunakan struktur berikut:
```json
{
  "schemaVersion": 1,
  "tileSizePx": 32,
  "maps": {
    "VALLEY_HUB": {
      "displayName": "Lembah Kabut · Konservatori & Bioma",
      "widthTiles": 40,
      "heightTiles": 26,
      "spawnTile": [19, 13],
      "portals": [
        { "id": "DOOR_TERRARIUM", "tile": [19, 10], "targetScene": "res://scenes/TerrariumMain.tscn", "label": "Masuk Rumah Kaca Terarium" },
        { "id": "DOOR_LAB_SHOP", "tile": [24, 10], "targetScene": "res://scenes/BreedingShop.tscn", "label": "Konter Toko & Lab Genetika" }
      ],
      "encounterZones": [
        { "zoneId": "ZONE_MEADOW", "biomeId": "SUNLIT_MEADOW", "rectTiles": [28, 7, 10, 10], "defaultBaitTag": "POLLINATOR" },
        { "zoneId": "ZONE_HOLLOW", "biomeId": "MOSSY_HOLLOW", "rectTiles": [2, 8, 9, 10], "defaultBaitTag": "DECOMPOSER" },
        { "zoneId": "ZONE_ORCHID", "biomeId": "ORCHID_MIST_RIDGE", "rectTiles": [14, 1, 12, 6], "defaultBaitTag": "CAMOUFLAGE" },
        { "zoneId": "ZONE_MARSH", "biomeId": "LANTERN_MARSH", "rectTiles": [14, 19, 12, 6], "defaultBaitTag": "BIOLUMINESCENT" }
      ]
    }
  }
}
```

**Depends on:** Sprint 6 — memastikan pemisahan visual Terarium vs Eksplorasi jelas terlebih dahulu.  
**Definition of Done:**
- [ ] Semua PNG pixel overworld terimport di `godot/assets/pixel/` dan ukurannya kelipatan eksak `32px`.
- [ ] `verify_sprint7_pixel_assets.gd` memvalidasi dimensi sprite sheet, struktur JSON `overworld_maps.json`, serta tidak ada koordinat portal/zona keluar batas peta.

---

## Sprint 8 — Mesin Gerak 4-Arah Gaya Pokémon, Kamera *Pixel-Snapped* & *Virtual D-Pad Mobile*

### 📂 Agent Context — Read before starting this Sprint
- `godot/data/overworld_maps.json` → dimensi peta, titik *spawn*, kolisi, dan portal
- `godot/project.godot` → `input/` action map & rendering `mobile`

#### 1. Controller Karakter Pemain 4-Arah (`Atas / Bawah / Kiri / Kanan`)
**File target:** `godot/scripts/overworld/PlayerOverworld2D.gd`
- [ ] Daftarkan *input actions* `move_up`, `move_down`, `move_left`, `move_right`, `interact` (Keyboard `WASD` + Panah + `Space`/`E`, sekaligus terhubung ke sinyal *Virtual D-Pad* layar sentuh).
- [ ] Implementasikan `CharacterBody2D` dengan gerak 4-arah tegas (*cardinal priority*, tanpa *sliding* miring aneh jika mengikuti grid klasik *Pokémon*, atau *grid-interpolated* `MOVE_SPEED_PX_PER_SEC = 128.0`) lengkap dengan *step cycle* animasi kaki & arah hadap (`facing_dir: Vector2i`) untuk raycast interaksi (`INTERACT_REACH_PX = 36.0`).
- [ ] Tambah mode **Jalan Pelan / Mengendap (`sneak`)** vs jalan normal agar relevan dengan mekanik jaring serangga.

#### 2. Scene Overworld Utama & HUD Kompak Mobile
**File target:** `godot/scenes/OverworldWorld.tscn`, `godot/scripts/overworld/OverworldController.gd`, `godot/scenes/ui/MobileDPadOverlay.tscn`
- [ ] Bangun `OverworldWorld.tscn` berhierarki: `GroundTileLayer` → `TallGrassLayer` → `YSortActors` (`PlayerOverworld2D`, pohon, pintu rumah kaca, NPC) → `LightingOverlay` → `Camera2D` (`CAMERA_ZOOM = Vector2(2.0, 2.0)`, `position_smoothing_enabled = true`, batas `limit_*` sesuai lebar peta).
- [ ] Buat `MobileDPadOverlay.tscn` di sudut kiri bawah (4 tombol arah `52×52px` ergonomis ibu jari) dan sudut kanan bawah (**Tombol Aksi Kontekstual**: `Bicara`, `Masuk`, `Ayun Jaring`, + pintasan ikon **Terarium**, **Ensiklopedia**, **Lab & Toko** di kanan atas).
- [ ] Persistensikan `overworldPosition: {mapId, x, y, facing}` ke `GameStateService.gd` saat berpindah scene sehingga pemain kembali ke depan pintu yang tepat saat keluar dari Terarium.

#### 3. Verifikasi Pergerakan 4-Arah & Kolisi
**File target:** `godot/scripts/tests/verify_sprint8_movement.gd`, `tests/sprint8-overworld-foundation.test.ts`
- [ ] Simulasikan input 4-arah (`UP/DOWN/LEFT/RIGHT`) secara *headless*: buktikan koordinat pemain berubah sesuai arah, kolisi tembok/air menahan gerakan, dan posisi tersimpan di `GameStateService`.

**Depends on:** Sprint 7 — memerlukan tileset, sprite sheet pemain 4-arah, dan `overworld_maps.json`.  
**Definition of Done:**
- [ ] Pemain dapat berjalan mulus 4 arah menggunakan keyboard maupun *Virtual D-Pad* mouse/sentuh di resolusi `1280×720`.
- [ ] `verify_sprint8_movement.gd` dan `npm test` lulus `100%`.

---

## Sprint 9 — *Tall Grass Encounter*, Perilaku Serangga Liar di Peta & Portal Terarium

### 📂 Agent Context — Read before starting this Sprint
- `godot/scripts/services/GameStateService.gd` → `preview_expedition_encounter()`, `commit_expedition_capture()`, `get_vitality_drop_info()`
- `godot/scenes/FieldExpedition.tscn` → logika identifikasi jejak + timing jaring santai yang sudah teruji

#### 1. Zona Rumput Bergoyang & Siluet Serangga Liar di Overworld
**File target:** `godot/scripts/overworld/EncounterGrassZone.gd`, `godot/scripts/overworld/OverworldWildCritter.gd`
- [ ] Setiap `ENCOUNTER_STEP_CHANCE = 0.16` langkah di zona bioma (dengan *step cooldown* `MIN_STEPS_BETWEEN_ENCOUNTERS = 4` agar tidak menjengkelkan), memunculkan tanda seru pixel (`!`) & efek rumput bergoyang di tile sekitar pemain (`OverworldWildCritter`).
- [ ] Beri mekanik naturalis santai: mendekati serangga liar sambil mengendap atau langsung menekan tombol **Jaring / Amati (`A`)** dalam radius `CAPTURE_INTERACT_RADIUS_PX = 48.0` memicu modal **Encounter Lapangan** tanpa keluar dari nuansa peta.

#### 2. Modal Encounter Terintegrasi & Pintu Portal Konservatori
**File target:** `godot/scenes/ui/OverworldEncounterModal.tscn`, `godot/scripts/overworld/PortalDoor2D.gd`, `godot/scripts/overworld/OverworldController.gd`
- [ ] Sambungkan `OverworldEncounterModal` ke `GameStateService.preview_expedition_encounter()` dan `commit_expedition_capture()`: pemain memilih umpan cepat (atau memakai umpan aktif dari tas), menjawab **Identifikasi Jejak (+12 Purity)**, dan memainkan bar **Jaring Santai (+8 Purity)** di atas peta sebelum memilih **Kirim ke Terarium** atau **Lepas Langsung (+Vitality)**.
- [ ] Hubungkan `DOOR_TERRARIUM` ke `TerrariumMain.tscn` dan `DOOR_LAB_SHOP` ke `BreedingShop.tscn` lewat `PortalDoor2D` (*area trigger* atau tombol `Masuk` saat berdiri di depan pintu), sekaligus jadikan `OverworldWorld.tscn` sebagai `run/main_scene` di `godot/project.godot` (dengan opsi tombol langsung `Ke Terarium` di HUD).

**Depends on:** Sprint 8 — memerlukan `PlayerOverworld2D` dan `OverworldController` yang sudah bergerak & bertabrakan dengan peta.  
**Definition of Done:**
- [ ] Memasuki *tall grass* memicu kemunculan serangga liar sesuai bioma (`SUNLIT_MEADOW`, `MOSSY_HOLLOW`, `ORCHID_MIST_RIDGE`, `LANTERN_MARSH`), menangkap berhasil menyimpan ke `GameStateService`, dan pintu Terarium masuk keluar lancar sambil menjaga posisi pemain.
- [ ] `verify_sprint9_overworld_encounters.gd` lulus `100%`.

---

## Sprint 10 — NPC Hidup di Peta (*Dialogue Ink*), Papan Ilmu & Siklus Waktu Siang–Senja–Malam

### 📂 Agent Context — Read before starting this Sprint
- `godot/data/act1_vertical_slice.json` → naskah cerita **Bu Sekar**, **Pak Bram**, **Dr. Mira Halim**, **Tuan Darmawan**
- `godot/assets/sprites/characters/` → potret *Bold-Ink Chibi* resolusi tinggi untuk *dialogue box*

#### 1. NPC Overworld + Kotak Dialog Bergaya Pokémon × *Bold-Ink Chibi*
**File target:** `godot/scripts/overworld/OverworldNpc2D.gd`, `godot/scenes/ui/InkDialogueBox.tscn`, `godot/data/overworld_dialogues.json`
- [ ] Tempatkan sprite pixel **Bu Sekar** (di kebun bunga timur), **Pak Bram** (di beranda konter & bengkel kayu), **Dr. Mira Halim** (dekat papan observasi bioma utara), dan **Tuan Darmawan** (muncul saat `darmawanUnlocked = true`).
- [ ] Saat pemain menekan tombol **Bicara (`Space`/`E`/`A`)** menghadap NPC, buka `InkDialogueBox.tscn` berisi potret *Bold-Ink Chibi* + teks percakapan bertahap + tombol pintas **Serahkan Spesimen Misi** atau buka tab Konter.
- [ ] Tambah **Papan Informasi Bioma (*Signpost*)** di setiap gerbang bioma untuk edukasi singkat ekosistem habitat (seperti papan rute di game Pokémon).

#### 2. Siklus Sirkadian (`DAY / DUSK / NIGHT`) & Efek Cahaya Rawa Lentera
**File target:** `godot/scripts/overworld/CircadianLighting2D.gd`, `godot/scripts/overworld/OverworldController.gd`
- [ ] Terapkan pengatur waktu siklus atau tombol pengubah fase waktu (`Siang / Senja / Malam`, konstanta `CIRCADIAN_CYCLE_DURATION_SEC = 360.0`) menggunakan `CanvasModulate` warna hangat senja/biru malam + `PointLight2D` lentera rumah kaca & kunang-kunang liar (`MRS_01`) di `LANTERN_MARSH` saat malam hari.
- [ ] Sinkronkan fase waktu ini langsung sebagai parameter `time_of_day` saat memicu *encounter* di zona rumput (`DIURNAL` ramai siang, `NOCTURNAL` ramai malam).

**Depends on:** Sprint 9 — memerlukan sistem interaksi objek peta dan modal encounter yang sudah berjalan.  
**Definition of Done:**
- [ ] Seluruh 4 NPC & papan bioma dapat diajak berinteraksi dari 4 arah di peta, misi Hari 1–3 dapat diselesaikan lewat dialog overworld, dan `MRS_01` lebih sering muncul di `LANTERN_MARSH` pada fase `NIGHT`.
- [ ] `verify_sprint10_npc_world.gd` lulus `100%`.

---

## Sprint 11 — Ekspansi Bioma ke-5 (`AMBER_CANOPY`), Roster 12 Spesies & *Living Restoration Map*

### 📂 Agent Context — Read before starting this Sprint
- `data/species_registry.xml` & `scripts/sync_godot_assets.py` → sumber tunggal definisi spesies & sinkronisasi ke `godot/`
- `docs/game-knowledge-bible.md` → desain bioma `AMBER_CANOPY` & spesies tambahan (mis. Kumbang Rusa / Kupu Sayap Daun / Lebah Anggrek / Belalang Ranting)

#### 1. Tambah 6 Spesies Baru + Buka Bioma `AMBER_CANOPY`
**File target:** `data/species_registry.xml`, `assets/sprites/manifest.json`, `godot/data/species_catalog.json`, `godot/data/overworld_maps.json`
- [ ] Tambahkan 6 spesies baru (termasuk penghuni khusus `AMBER_CANOPY` dan spesies indikator baru) lengkap dengan data taksonomi, pin anatomi UV, kuis 2 soal, kurva pertumbuhan, dan sprite multi-pose di bawah total anggaran bundel `<= 6.0 MB`.
- [ ] Tambah zona peta atas-timur **`ZONE_CANOPY`** di `overworld_maps.json` yang terbuka setelah pemain memulihkan minimal `1` bioma atau menyelesaikan Hari 2 Pak Bram.

#### 2. Visual Pemulihan Ekosistem Nyata di Peta Overworld
**File target:** `godot/scripts/overworld/OverworldController.gd`, `godot/scripts/overworld/OverworldWildCritter.gd`
- [ ] Saat `biomeVitality[biomeId] <= DEPLETED_MAX (29)`: tampilkan rumput kering/gundul dan nol partikel kupu latar.
- [ ] Saat `biomeVitality[biomeId] >= VITALITY_THRESHOLD_RESTORED (80)`: otomatis nyalakan tile bunga mekar ekstra, partikel serbuk sari/kunang ambien di zona bioma tersebut, serta munculnya **Spesies Indikator Langka** berpatroli bebas di luar rumput.

**Depends on:** Sprint 10 — memerlukan peta overworld sirkadian dan sistem NPC aktif.  
**Definition of Done:**
- [ ] Total `12` spesies tervalidasi di XML (`RegistryLoader.ts`), Ensiklopedia (`12/12` kartu & lencana), Terarium, dan 5 bioma Overworld.
- [ ] Mengubah `biomeVitality` melintasi ambang `80%` memicu perubahan visual tile/partikel langsung di peta overworld (`verify_sprint11_biomes_roster.gd` lulus).

---

## Sprint 12 — Audio Akustik, Polish UX Mobile, *Export Preset* & Verifikasi *End-to-End*

### 📂 Agent Context — Read before starting this Sprint
- `godot/project.godot` → pengaturan audio, orientasi mobile, dan `run/main_scene`
- `godot/scripts/services/GameStateService.gd` → integrasi sinyal peristiwa untuk SFX (`specimen_evolved`, `badge_unlocked`, tangkap, langkah kaki)

#### 1. Layanan Audio Akustik & *Game Feel*
**File target:** `godot/scripts/services/AudioFeedbackService.gd`, `godot/scenes/OverworldWorld.tscn`, `godot/scenes/TerrariumMain.tscn`
- [ ] Tambah *Autoload* `AudioFeedbackService.gd` (*pool* `AudioStreamPlayer` ber-cooldown `MIN_STEP_SFX_INTERVAL_SEC = 0.24`) untuk suara langkah rumput, gemerisik encounter `!`, jaring mengayun, semprot embun, suara kunang/malam, dan jingle lembut saat lencana Atlas terbuka atau telur menetas.
- [ ] Sediakan sakelar **Mute / Volume BGM & SFX** persisten di `GameStateService.state["audioSettings"]`.

#### 2. Mobile Safe-Area, *Export Presets* & Suite E2E Penuh
**File target:** `godot/export_presets.cfg`, `godot/scripts/tests/verify_sprint12_e2e_journey.gd`, `docs/release-checklist.md`
- [ ] Pastikan seluruh kontrol HUD (`MobileDPadOverlay`, `TerrariumMain`, `CollectionCatalog`, `BreedingShop`) memiliki ukuran sentuh minimal `TOUCH_TARGET_MIN_PX = 44` dan margin aman `SAFE_AREA_EDGE_MARGIN_PX = 12`.
- [ ] Tambah `export_presets.cfg` untuk Windows Desktop dan Android Mobile (`arm64-v8a`, `ETC2/ASTC`).
- [ ] Buat `verify_sprint12_e2e_journey.gd` menguji siklus lengkap tanpa putus: **Jalan 4-arah di Overworld -> Picu Encounter Rumput -> Tangkap -> Masuk Pintu Terarium -> Rawat & Evolusi -> Buka Detail Spesies di Ensiklopedia -> Jawab Kuis (+Koin & Lencana) -> Breeding di Lab -> Penuhi Pesanan Cerita NPC -> Simpan & Muat Ulang Save Atomik**.

**Depends on:** Sprint 11 — seluruh 5 bioma, 12 spesies, dan sistem NPC telah lengkap.  
**Definition of Done:**
- [ ] `verify_sprint12_e2e_journey.gd`, seluruh suite headless Sprint 1–12 (`0 SCRIPT ERROR`), dan `npm test` lulus `100%`.
- [ ] Paket build desktop/Android selesai dibuat tanpa missing resource pada `res://`.

---

## Analisis Trade-off & Risiko Arsitektur Roadmap v2

1. **Dual Aesthetics (*Pixel Overworld* vs *Watercolor Conservatory*):**
   - *Untung:* Mempertahankan ilustrasi naturalist *Wingspan* yang kuat untuk edukasi anatomi serangga di Terarium & Ensiklopedia tanpa mengorbankan keseruan eksplorasi klasik Pokémon 4-arah.
   - *Risiko:* Transisi mendadak antar layar pixel dan layar cat air terasa patah jika tidak dijembatani. *Mitigasi:* Pakai skema warna & bingkai HUD perkamen hangat `#F1E9D2` + tinta `#2B2118` yang seragam di semua scene serta animasi transisi *crossfade* singkat (`0.25s`).
2. **Kompleksitas Kontrol Mobile + Camera Pixel Zoom:**
   - *Risiko:* Kamera `2×` zoom di layar HP `1280×720` bisa menimbulkan garis tepi tile pecah (*tile seams*) bila koordinat mengambang pecahan. *Mitigasi:* Aktifkan `rendering/2d/snap/snap_2d_transforms_to_pixel = true` & `snap_2d_vertices_to_pixel = true` serta pastikan *Camera2D* hanya berada di *node* peta overworld, bukan pada HUD/UI `CanvasLayer`.
3. **Beban Konten Aset Sprint 7 & 11:**
   - *Risiko:* Penambahan tileset 5 bioma + 6 spesies baru berisiko membengkakkan ukuran bundel atau merusak path `res://`. *Mitigasi:* Semua aset mentah tetap dikelola di luar `godot/` lalu dipvalidasi ukuran & disinkronkan via `scripts/sync_godot_assets.py` + `tests/sprite-rig.test.ts`.
