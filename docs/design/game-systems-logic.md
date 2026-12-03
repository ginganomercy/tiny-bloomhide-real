# Game Systems & Logic Architecture — *The Amber Terrarium*

> **Dokumen ini adalah acuan logika inti (Game Design + Engineering Logic)** untuk tim Programmer, Game Designer, dan Balance Analyst. Semua angka parameter di sini dinyatakan sebagai **Named Constants** agar dapat dikelola melalui *ScriptableObject / JSON* dan **Remote Config** (tanpa *hardcode* di dalam kode).

---

## 1. Core Loop & State Machine

Game berjalan dalam **3 Ruang Konteks** yang saling terhubung dalam satu siklus *casual mobile session* (3–10 menit per sesi):

```
[1. FIELD EXPEDITION]  --(Telur / Spesimen Liar)-->  [2. TERRARIUM & LAB]
         ^                                                    |
         | (Lepas Liar / Naikkan Biome Vitality)              | (Spesimen Dewasa / Morph)
         |                                                    v
         +----------------- [3. CONSERVATORY SHOP & STORY] <--+
```

### State Siklus Hidup Individu (*Insect Lifecycle State Machine*)
Untuk kedalaman biologis yang realistis, spesies terbagi menjadi dua tipe metamorfosis nyata:

1. **Holometabola (Metamorfosis Sempurna — misal Kumbang, Kupu-kupu, Ngengat, Lebah):**
   `EGG` $\rightarrow$ `LARVA` $\rightarrow$ `PUPA` $\rightarrow$ `IMAGO` (Dewasa) $\rightarrow$ `ELDER` (Pensiun *breeding*, tetap bisa dipajang/dilepas)
2. **Hemimetabola / Ametabola (Metamorfosis Tidak Sempurna — misal Belalang Sembah, Belalang Daun, Capung, Isopod):**
   `EGG` $\rightarrow$ `NYMPH_STAGE_1` $\rightarrow$ `NYMPH_STAGE_2` $\rightarrow$ `IMAGO` $\rightarrow$ `ELDER`

**Aturan Penting:**
- **Tidak ada kematian permanen (*No Permadeath*):** Karena game bertema *cozy/casual*, jika pemain lupa memberi makan/menyemprot air, pertumbuhan serangga hanya **terjeda (*Dormant / Stressed*)**, bukan mati. Ini mencegah pemain merasa bersalah atau pensiun dini (*churn*) akibat lupa login 2 hari.
- **Efek Perawatan Optimal (*Optimal Care Bonus*):** Menjaga `Moisture` (kelembaban) dan `Nutrition` di zona ideal mempercepat timer tumbuh sebesar `CARE_SPEED_MULTIPLIER` dan menaikkan peluang mutasi *Morph*.

---

## 2. Skema Data Entitas Inti (*Data-Driven Models*)

Pisahkan **Static Registry (Template Spesies)** dari **Dynamic Save Data (Individu Serangga)** agar hemat memori dan aman untuk migrasi save (`SAVE_SCHEMA_VERSION`).

### A. `SpeciesDefinition` (Read-Only Config)
```json
{
  "speciesId": "orch_mantis_01",
  "scientificName": "Hymenopus coronatus",
  "commonName": "Belalang Anggrek",
  "biomeId": "ORCHID_MIST_RIDGE",
  "metamorphosisType": "HEMIMETABOLA",
  "ecologyTags": ["PREDATOR", "CAMOUFLAGE", "DIURNAL", "FLORAL"],
  "idealTempC": [22, 27],
  "idealHumidityPct": [65, 85],
  "preferredDiets": ["NECTAR_FLY", "ORCHID_POLLEN"],
  "baseGrowthSeconds": {
    "EGG": 120,
    "JUVENILE": 300,
    "PUPA": 0
  },
  "basePriceCoins": 420,
  "isIndicatorSpecies": true,
  "phobiaCategory": "NONE"
}
```

### B. `InsectInstance` (Dynamic Save Entity)
```json
{
  "instanceId": "uuid-v4",
  "speciesId": "orch_mantis_01",
  "rarity": "RARE",
  "morphId": "CRIMSON_PETAL",
  "sizeFactor": 1.14,
  "purityScore": 78,
  "lifecycleStage": "IMAGO",
  "stageProgressSec": 0,
  "hydration": 85.0,
  "satiety": 90.0,
  "dietMorphAccumulation": {
    "CRIMSON_PETAL": 3,
    "ALBINO_TRACE": 1
  },
  "breedCountRemaining": 3,
  "generation": 4,
  "lineageLabel": "Keturunan Gen-4 Lembah Anggrek",
  "isWildCaught": false,
  "isLockedFavorite": false
}
```

---

## 3. Logika Ekspedisi, Umpan & *Biome Vitality*

Pemain tidak berjalan bebas di peta terbuka, melainkan memilih **Bioma** lalu memasang **Umpan (*Bait*) + Perangkap Observasi** (aktif maupun pasif), diikuti mini-game tangkap santai (*Hold-and-Swipe / Timing Net*).

### A. Formula Peluang Kemunculan Spesies (*Spawn Weight*)
Setiap slot umpan di bioma menghitung bobot kemunculan untuk setiap spesies yang cocok dengan **Waktu Saat Ini** (`DAY`, `DUSK`, `NIGHT`) dan **Cuaca** (`CLEAR`, `MISTY`, `RAINY`):

$$\text{EffectiveWeight}(S) = \text{BaseWeight}(S) \times \text{BaitAffinity}(S, B) \times \text{TimeWeatherMatch}(S)$$

- Jika umpan tidak sesuai diet/habitat spesies, `BaitAffinity = BAIT_MISMATCH_FACTOR` (kecil, tapi bukan nol untuk spesies umum).
- Jika umpan sangat cocok (*Signature Bait*), `BaitAffinity = BAIT_SIGNATURE_MULTIPLIER`.

### B. Logika *Biome Vitality* (Ekologi Dinamis)
Setiap bioma menyimpan nilai `vitalityScore` dari `VITALITY_MIN` (`0`) sampai `VITALITY_MAX` (`100`).

1. **Penangkapan Liar (*Over-Foraging Penalty*):**
   - Setiap kali pemain mengambil spesimen liar dari bioma, `vitalityScore` berkurang sebesar `VITALITY_CAPTURE_COST` (misal `-2`).
   - Tidak pernah memblokir pemain bermain (*Vitality = 0* tetap memunculkan *Common*), tetapi menutup akses *Epic/Mythic* liar.
2. **Lepas Liar (*Release to Wild*):**
   - Melepasliarkan spesimen hasil ternak dari terarium menaikkan `vitalityScore` sesuai Rarity-nya (`VITALITY_GAIN_BY_RARITY[rarity]`).
   - **Bonus Cerita:** Ketika `vitalityScore` menyentuh ambang `VITALITY_THRESHOLD_RESTORED` (`80`), bioma berubah secara visual (bunga mekar lebih lebat, kabut bercahaya) dan membuka **Spesies Indikator** bioma tersebut.

### C. Tabel Drop Rate Rarity Liar Berdasarkan *Biome Vitality*

| Tier Vitality Bioma | Rentang Skor | Common | Uncommon | Rare | Epic | Mythic |
|---|---|---|---|---|---|---|
| **Depleted (Tertekan)** | 0 – 29 | 82.0% | 15.0% | 3.0% | 0.0% | 0.0% |
| **Recovering (Pulih)** | 30 – 69 | 62.0% | 24.0% | 11.0% | 2.8% | 0.2% |
| **Flourishing (Lestari)** | 70 – 100 | 45.0% | 28.0% | 18.0% | 7.5% | 1.5% |

*(Catatan: Untuk spesimen **Mythic**, terdapat mekanik **Pity Counter** — lihat Bagian 4C.)*

---

## 4. Logika Breeding, Genetika & Rarity

Sistem genetika dibuat **cukup dalam untuk *theorycrafting* pemain**, namun **cukup sederhana untuk dipahami secara visual** tanpa rumus Mendel yang membingungkan.

### A. Aturan Kompatibilitas Kawin
Dua individu (`ParentA`, `ParentB`) bisa dikawinkan di **Breeding Terrarium** jika:
1. Keduanya berada di fase `IMAGO`.
2. Keduanya memiliki `breedCountRemaining > 0`.
3. Salah satu kondisi terpenuhi:
   - **Same Species Breeding:** `ParentA.speciesId == ParentB.speciesId` (menghasilkan spesies sama dengan peluang naik *Rarity* + *Purity*).
   - **Cross-Morph / Hybrid Discovery (Opsional untuk Famili Dekat):** Hanya pada pasangan spesies tertentu yang terdaftar di `CrossBreedTable` (misal *Kupu-kupu Morpho* $\times$ *Ngengat Bulan* tidak bisa, tapi dua variasi *Isopod* dari genus sama bisa menghasilkan varian pola baru!).

### B. Kalkulasi Hasil Keturunan (*Offspring Resolution*)

#### 1. Rarity Keturunan
Setiap pasangan punya **Target Tier** berdasarkan rata-rata atau tier tertinggi induk:
- `BaseRarityScore = (RarityIndex(ParentA) + RarityIndex(ParentB)) / 2`
- Ditambah bonus:
  - `+ PurityBonus` (jika rata-rata `purityScore >= PURITY_HIGH_THRESHOLD`)
  - `+ TerrariumEnvironmentBonus` (jika suhu & kelembaban terarium berada di tengah rentang ideal)
  - `+ DietMorphBonus` (jika induk dirawat dengan pakan premium sebelum kawin)
- Hasilnya dikonversi menjadi probabilitas turun 1 tier, bertahan di tier induk tertinggi, atau **Upgrade +1 Tier Rarity**.

#### 2. *Diet-Influenced Morph* (Peran Aktif Pemain Saat Metamorfosis)
Selama anak masih di fase `LARVA` / `NYMPH`, setiap kali pemain memberi pakan jenis tertentu (misal *Orchid Pollen* atau *Charcoal Oak*), nilai `dietMorphAccumulation[morphTag]` bertambah.
Saat berubah menjadi `IMAGO`:
- Jika `rarity >= RARE` dan poin akumulasi diet mencapai `DIET_MORPH_MIN_STACKS`, serangga **terkunci ke Morph yang ditargetkan pemain** daripada diacak murni!
- **Dampak Gameplay:** Mengurangi rasa frustrasi RNG (*"Saya bisa mengarahkan warna pink dengan memberi makan nektar anggrek!"*).

#### 3. Purity Score & Size Factor
- `purityScore` (`0–100`): Dihitung dari `avg(ParentA.purity, ParentB.purity) + RandomRange(PURITY_VARIANCE_MIN, PURITY_VARIANCE_MAX)`.
- `sizeFactor` (`0.80 – 1.35`): Jika `sizeFactor >= TROPHY_SIZE_THRESHOLD` (`1.20`), serangga mendapat lencana **Trophy Size** (+25% harga jual & skor kompetisi).

### C. Sistem *Pity Counter* (Anti-Frustrasi F2P)
Agar *grinding* F2P terasa adil dan terukur:
- Simpan `pityRareCount`, `pityEpicCount`, dan `pityMythicCount` di save file pemain.
- Setiap kali hasil tangkapan/breeding gagal mencapai tier target, counter naik `+1`.
- Jika `pityMythicCount >= PITY_THRESHOLD_MYTHIC`, peluang mendapatkan *Mythic* naik progresif (+10% per percobaan berikutnya) hingga dijamin muncul pada percobaan ke-`PITY_HARD_CAP_MYTHIC`, lalu counter di-reset ke `0`.

---

## 5. Logika Terarium & Simulasi Perawatan

Setiap **Terrarium** memiliki atribut lingkungan sendiri:
- `terrariumTempC` (diatur oleh *Heater / Cooling Mist* upgrade)
- `terrariumHumidityPct` (diatur oleh *Mist Sprayer* & jenis substrat seperti *Sphagnum Moss*)
- `capacitySlots` (awal: `2`, dapat di-upgrade hingga `6` dengan koin/komisi Pak Bram)

### Perhitungan `CareEfficiency` (Tick setiap 60 detik atau *Offline Catch-up Calculation*)
Saat pemain kembali ke game (*offline progression*), hitung selisih waktu `deltaSec = min(now - lastActiveAt, MAX_OFFLINE_GROWTH_SEC)`:
1. Cek kecocokan suhu & kelembaban:
   - Di dalam rentang ideal $\rightarrow$ `EnvFactor = 1.0`
   - Melenceng $\rightarrow$ `EnvFactor = ENV_PENALTY_FACTOR` (`0.6`, tidak merusak/membunuh, hanya memperlambat).
2. Konsumsi `hydration` dan `satiety` seiring waktu; jika salah satu turun ke `0`, status menjadi `DORMANT` (pertumbuhan berhenti sampai diberi makan/semprot air—sekaligus memicu interaksi taktil yang menyenangkan saat pemain membuka game!).

---

## 6. Logika Ekonomi, Harga Jual & Monetisasi F2P

### A. Formula Harga Jual Dinamis
$$\text{SellPrice} = \text{BasePrice} \times \text{RarityMult} \times \text{SizeMult} \times \text{PurityMult} \times \text{OrderMatchMult}$$

- **Rarity Multiplier:** `Common = 1.0`, `Uncommon = 1.6`, `Rare = 3.0`, `Epic = 6.5`, `Mythic = 15.0`.
- **Size & Purity:** `SizeMult = sizeFactor`, `PurityMult = 1.0 + (purityScore / 200.0)` (maks `1.5x`).
- **OrderMatchMult:**
  - Jual bebas di konter (pelanggan umum): `1.0x`
  - Cocok dengan 1 tag keinginan pelanggan (*Tag Match*): `1.25x`
  - Cocok sempurna (*Exact Species + Morph/Rarity Match*): `1.6x` + **Reputation XP**
  - Tawaran Tuan Darmawan (khusus *Epic/Mythic*): `4.0x` Koin + **Amber Gems**, tetapi mengurangi `ConservationAlignment` (berpengaruh ke cabang cerita!).

### B. Ekonomi Faucet vs Sink (Mencegah Inflasi)
- **Faucets (Sumber Koin & Gems):** Penjualan ke pelanggan harian, komisi NPC cerita, pencapaian *The Living Atlas* (first-discovery reward), *Daily Login*, dan *Rewarded Ads*.
- **Sinks (Penyerap Koin agar Ekonomi Sehat):**
  1. Pembuatan umpan & pakan spesial (*Diet Morph Ingredients*).
  2. Sewa/perjalanan ekspedisi ke bioma jarak jauh (*Lantern Marsh / Amber Canopy*).
  3. Upgrade perangkat terarium Pak Bram (inkubator paralel, pengatur suhu otomatis, kaca pembesar).
  4. **Release to Wild Bonus Program:** Pemain menukar potensi uang jual serangga demi menaikkan *Biome Vitality* & membuka akses *Mythic*.

### C. Titik Monetisasi F2P Non-Predatory
1. **Rewarded Video Ads (100% Opt-in):**
   - *Warmth Lamp:* Potong sisa waktu inkubasi/kepompong sebesar `50%` (maks `AD_SKIP_DAILY_CAP` kali/hari).
   - *Extra Trap Check:* Tambah 1 percobaan tangkap di bioma saat umpan hampir habis.
   - *Macro Showcase Bonus:* Gandakan bonus koin dari pelanggan VIP/Kira (tidak berlaku untuk tawaran Tuan Darmawan agar tidak merusak dilema moral!).
2. **In-App Purchase (IAP):**
   - *QoL Helper:* Asisten kebun/auto-mister (menjaga kelembaban terarium selama `12 jam` offline), slot inkubator tambahan, perluasan tas spesimen.
   - *Cosmetic Bundles:* Dekorasi terarium tematik (Lentera Bambu, Rumah Kaca Victoria, Batu Kristal Kuarsa).

---

## 7. Logika Permintaan Pelanggan & Story Trigger

### Dua Jalur Antrean Pelanggan
1. **Reguler Queue (Grinding Cepat):**
   - Muncul setiap `REGULER_CUSTOMER_INTERVAL_SEC` atau saat konter kosong (maks antrean `3`).
   - Meminta berdasarkan **Tag Ekologi**, bukan nama spesies kaku—misal: *"Butuh serangga `[POLLINATOR]` minimal `Uncommon`"* atau *"Cari serangga `[BIOLUMINESCENT]` untuk lampu belajar anakku"*.
   - **Kenapa Tag-Based?** Pemain merasa pintar karena bisa memilih dari beberapa spesies di stoknya yang memenuhi syarat, tidak dipaksa *grinding* satu spesies tunggal terus-menerus!
2. **Narrative / VIP Queue (Progres Cerita):**
   - Dipicu oleh `StoryStateMachine` (berbasis *Ink / Yarn* atau node graph) berdasarkan kombinasi:
     - `ActProgress` & `DayCount`
     - `BiomeVitality`
     - `AtlasDiscoveryCount`
     - `NPCTrustLevel[npcId]`
   - Contoh kondisi trigger: `IF (biome.LANTERN_MARSH.vitality >= 50 AND npc.MIRA.trust >= 3) -> Trigger Event: "Sinyal Kunang-Kunang Pertama"`.

---

## 8. Registry Konstanta Awal (*Balance Baseline Constants*)

Semua angka di bawah ini disimpan di `GameBalanceConfig` dan wajib bisa di-*override* oleh **Firebase Remote Config** saat *soft launch*:

| Nama Konstanta | Nilai Awal | Tujuan / Keterangan |
|---|---|---|
| `SAVE_SCHEMA_VERSION` | `1` | Versi skema save untuk migrasi aman antar-update |
| `MAX_OFFLINE_GROWTH_SEC` | `28800` | Batas akumulasi pertumbuhan offline (8 jam) |
| `CARE_SPEED_MULTIPLIER` | `1.35` | Percepatan tumbuh saat kelembaban & pakan optimal |
| `ENV_PENALTY_FACTOR` | `0.60` | Perlambatan tumbuh saat suhu/kelembaban tidak ideal |
| `BAIT_MISMATCH_FACTOR` | `0.25` | Bobot spawn jika umpan kurang cocok |
| `BAIT_SIGNATURE_MULTIPLIER` | `3.50` | Pengali bobot spawn jika memakai umpan favorit spesies |
| `VITALITY_CAPTURE_COST` | `2` | Penurunan Vitality per tangkapan liar |
| `VITALITY_THRESHOLD_RESTORED` | `80` | Ambang skor bioma pulih & membuka Spesies Indikator |
| `PURITY_HIGH_THRESHOLD` | `75` | Ambang Purity untuk bonus peluang naik Rarity saat breeding |
| `TROPHY_SIZE_THRESHOLD` | `1.20` | Ambang `sizeFactor` untuk lencana *Trophy Size* |
| `DIET_MORPH_MIN_STACKS` | `3` | Jumlah minimal pemberian pakan khusus untuk mengunci *Color Morph* |
| `PITY_THRESHOLD_RARE` | `8` | Percobaan gagal sebelum bonus pity *Rare* aktif |
| `PITY_THRESHOLD_EPIC` | `18` | Percobaan gagal sebelum bonus pity *Epic* aktif |
| `PITY_THRESHOLD_MYTHIC` | `40` | Percobaan gagal sebelum bonus pity *Mythic* aktif |
| `PITY_HARD_CAP_MYTHIC` | `50` | Batas maksimal jaminan muncul *Mythic* (100%) |
| `AD_SKIP_DAILY_CAP` | `6` | Batas maksimal iklan percepat metamorfosis per hari |
| `REGULER_CUSTOMER_INTERVAL_SEC` | `45` | Jeda kedatangan pelanggan reguler baru |
