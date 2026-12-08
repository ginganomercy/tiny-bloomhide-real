# Game Knowledge Bible — *Tiny Bloomhide* (*Konservatori Lembah Kabut*)

> **Genre:** Casual Story-Driven Insect Breeding, Foraging & Sanctuary Simulation  
> **Platform:** Mobile (Android Sensor Landscape `16:9` / `20:9`) & Windows Desktop  
> **Art Direction:** Dual-Contrast 2D Hand-Drawn — *Bold-Ink Chibi* untuk Karakter & *Naturalist Realistis* untuk Serangga/Terarium  
> **Core Pillars:** *Wonder (Takjub)* · *Tenderness (Merawat)* · *Belonging (Keterikatan Cerita)*

---

## 1. Jiwa & Filosofi Game (*The Soul*)

Banyak game jual-beli ternak jatuh menjadi sekadar mesin angka: *beli bibit -> tunggu timer -> jual -> ulangi*. Agar game ini memiliki jiwa dan dikenang pemain, setiap mekanik harus berakar pada satu tema utama:

> **"Hal-hal kecil yang sering diabaikan dunia justru adalah penjaga keseimbangan hidup."**

### Mengapa Serangga?
- **Kontras Emosional:** Mengubah makhluk yang sering dianggap sepele atau menakutkan menjadi sesuatu yang rapuh, indah, dan penuh cerita—membuat pemain belajar melihat dunia dari *skala milimeter*.
- **Filosofi Metamorfosis:** Setiap serangga melewati fase *Telur $\rightarrow$ Larva/Nimfa $\rightarrow$ Kepompong $\rightarrow$ Imago (Dewasa)*. Ini menjadi metafora halus bagi perjalanan para karakter manusia di dalam cerita (pemulihan dari duka, kesabaran, dan perubahan hidup).
- **Makna Dibalik Transaksi:** Pemain tidak sekadar menjual "item" untuk koin; pemain **mencocokkan makhluk hidup dengan manusia yang membutuhkannya**—atau mengembalikannya ke alam agar lembah kembali pulih.

---

## 2. Worldbuilding & Latar Tempat

### Nama Dunia/Lokasi: **Lembah Kabut (*Misty Vale*)**
Sebuah kota kecil di kaki pegunungan berhutan tropis-subtropis yang terkenal dengan udara lembab, kebun bunga liar, dan tradisi lama bernama **"Festival Sayap Malam"** (malam saat ribuan kunang-kunang dan ngengat berkumpul di lembah).

Dalam 10 tahun terakhir, Festival Sayap Malam tidak pernah terjadi lagi. Pembangunan jalan lingkar, lampu sorot kota, dan perkebunan monokultur membuat populasi serangga indikator menyusut tajam. Sebagian besar warga muda pergi ke kota besar.

### Markas Pemain: **Konservatori Kakek Ardi (*Tiny Bloomhide*)**
Sebuah rumah kaca tua berbingkai kayu ek dan tembaga di ujung jalan berbatu Lembah Kabut, peninggalan mendiang **Kakek Ardi**—seorang ilustrator alam dan naturalis legendaris lembah.

- **Kondisi Awal:** Kaca berdebu, sebagian rak terarium retak, kebun belakang ditumbuhi semak liar, dan buku catatan kakek—**The Living Atlas & 7 Halaman Diari Kakek Ardi**—tersebar di antara warga lembah.
- **Konflik Pembuka:** Dewan kota berencana melelang lahan konservatori kepada pengembang properti Tuan Darmawan dalam empat musim, kecuali kamu mampu menghidupkan kembali ekosistem lembah dan membuktikan mekarnya **Belalang Anggrek (`ORC_01`)** hidup beserta 5 Bioma yang pulih.
- **Peran Protagonis (Pemain):** Cucu Kakek Ardi yang pulang ke Lembah Kabut membawa kunci rumah kaca, kapsul ooteka Belalang Anggrek, dan pilihan fokus konservasi awal.
- **Sistem Penyimpanan Eksplisit (*Manual & Atomic Save*):** Selain *auto-save* saat transaksi dan suspend OS, pemain memiliki tombol **`Simpan`** eksplisit di HUD Overworld, Terarium, dan Pengaturan lengkap dengan *toast feedback* timestamp dan proteksi penulisan atomik `.bak`.

---

## 3. Ekosistem Bioma & Lore Grinding

Agar aktivitas *grinding* di F2P terasa menyatu dengan dunia (bukan sekadar tombol *farm* tanpa konteks), setiap bioma memiliki waktu aktif, ekologi umpan (*bait*), dan cerita pemulihan ekosistemnya sendiri.

| No | Bioma | Waktu & Cuaca Khas | Karakteristik Ekologi & Umpan | Contoh Spesies Ikonik (Realistis) | Peran dalam Cerita |
|---|---|---|---|---|---|
| 1 | **Padang Semanggi (*Sunlit Meadow*)** | Pagi–Siang, Cerah | Padang bunga liar & kebun terbengkalai. Umpan: *Nektar Bunga, Potongan Buah*. | Kupu-kupu *Swallowtail*, Kumbang Kura-kura Emas, Lebah Kayu Biru, Kepik Tujuh Titik. | Bioma awal; mengembalikan penyerbuk untuk kebun warga. |
| 2 | **Relung Lumut (*Mossy Hollow*)** | Sepanjang Hari, Teduh/Hujan | Hutan bambu lembab & kayu lapuk. Umpan: *Kayu Lapuk Fermentasi, Jamur Hutan*. | *Rubber Ducky Isopod*, Kumbang Tanduk (*Trypoxylus*), Kumbang Rusa (*Lucanus*). | Mengajarkan peran pengurai (*decomposer*) & kesabaran merawat larva. |
| 3 | **Punggung Anggrek (*Orchid Mist Ridge*)** | Pagi Berkabut | Lereng gunung berembun penuh anggrek liar. Umpan: *Madu Anggrek, Embun Kelopak*. | Belalang Anggrek (*Hymenopus*), Ngengat Luna (*Actias*), Kumbang Permata (*Chrysochroa*). | Bioma spesimen estetik; memicu *viral gallery* & reputasi toko. |
| 4 | **Rawa Lentera (*Lantern Marsh*)** | Senja–Malam | Perairan tenang dengan alang-alang & lumut bercahaya. Umpan: *Sari Teratai Malam, Buah Ara*. | Kunang-kunang Sinkron (*Pteroptyx*), Capung Raja Biru, Ngengat Elang. | Inti konflik Act 2: melawan polusi cahaya demi kembalinya Festival Sayap Malam. |
| 5 | **Kanopi Amber (*The Amber Canopy*)** | Musim/Kondisi Khusus | Puncak pohon tua yang hanya bisa diakses jika kesehatan 4 bioma lain sudah pulih. | Spesies *Mythic* (Kupu-kupu *Morpho* Raksasa, Kumbang Pelangi, Belalang Daun Raksasa). | Bioma *End-Game* & bukti keberhasilan pemulihan alam Lembah Kabut. |

### Mekanik Ekologi Berjiwa: **Kesehatan Bioma (*Biome Vitality*)**
Setiap bioma punya indikator **Vitality (0% – 100%)**:
- Jika pemain terus-menerus menangkap habis tanpa melepasliarkan (*over-foraging*), *Vitality* turun dan peluang munculnya *Rarity* tinggi berkurang.
- Jika pemain memilih fitur **"Release to Wild" (Lepas Liar)** terhadap serangga hasil ternak di terarium, *Vitality* bioma naik secara permanen! Semakin sehat bioma, semakin tinggi peluang memunculkan varian *Rare, Epic,* hingga *Mythic* secara alami.
- **Dampak Emosional & Gameplay:** *Grinding* beternak tidak cuma menghasilkan uang, tapi benar-benar menghijaukan kembali peta dunia game.

---

## 4. Sistem Rarity Berbasis Sains Nyata

Karena gaya visual adalah **2D Hand-Drawn Realistis**, tier *Rarity* tidak menggunakan efek kilau neon artifisial, melainkan fenomena biologis nyata yang memukau secara visual:

| Tier Rarity | Nama Klasifikasi | Dasar Biologis Nyata | Ciri Visual (*Shader / Art*) | Nilai Emosional / Gameplay |
|---|---|---|---|---|
| **Common** | *Standard Form* | Fenotipe liar umum. | Warna alami spesies standar. | Tulang punggung ekonomi toko harian & bahan awal *breeding*. |
| **Uncommon** | *Trophy / Bold Pattern* | Ukuran tubuh besar (*major morph* pada kumbang) atau pola sayap lebih tegas. | Sedikit lebih besar, kontras garis halus lebih tajam. | Disukai kolektor pemula & pesanan harian bernilai lebih tinggi. |
| **Rare** | *Color Morph* | Mutasi pigmen alami (misal: belalang anggrek merah muda pekat, kumbang biru metalik). | Palet warna spesial via *LUT Masking Shader*. | Syarat utama komisi cerita & fotografi makro. |
| **Epic** | *Leucistic / Melanistic* | Kelainan genetik langka: putih mutiara (*albino/leucistic*) atau hitam pekat mengkilap (*melanistic*). | Kontras ekstrem monokrom elegan + kilau kitin halus. | Sangat diburu NPC peneliti & kolektor; pemicu cabang dialog khusus. |
| **Mythic** | *Iridescent / Gynandromorph* | Fenomena struktur cahaya sayap (*structural coloration*) atau *bilateral gynandromorph* (separuh tubuh jantan, separuh betina simetris). | Efek *iridescence* berubah sudut cahaya atau pola asimetris indah. | Spesies puncak untuk *True Atlas*, Festival, atau dilema moral Tuan Darmawan. |

### Mekanik Diet-Influenced Morph (Sentuhan Merawat)
Saat merawat larva/nimfa di terarium, jenis pakan atau dekorasi mikro (misal: bunga kamboja vs lumut biru vs madu hutan) bukan sekadar mengisi bar lapar—ia menggeser probabilitas *Color Morph* saat serangga keluar dari kepompong. Ini memberi pemain rasa "perajin/peneliti" yang penuh perhatian, bukan sekadar menunggu *RNG*.

---

## 5. Karakter Inti (*Cast of Characters*)

Setiap NPC memiliki **luka batin, peran fungsional dalam gameplay, dan alur perkembangan (*Character Arc*)** yang bergantung pada serangga yang kamu berikan.

### 1. **Dr. Mira Halim** — *Peneliti Ekologi Muda*
- **Kepribadian:** Perfeksionis, berbicara cepat dan kaku saat gugup, sering membawa buku catatan basah karena hujan.
- **Konflik:** Proposal konservasinya ditolak dewan kota karena data lapangan lama dianggap sudah kedaluwarsa. Ia takut pekerjaannya selama 3 tahun sia-sia.
- **Peran Gameplay:** Membuka fitur **Analisis Gen & Silsilah (*Lineage*)**, memberi hadiah resep umpan ilmiah, dan membeli spesimen *High Rarity* untuk dokumentasi hidup (bukan dibunuh/diawetkan).
- **Arc:** Dari peneliti sinis yang cuma percaya angka statistik menjadi seseorang yang kembali terharu melihat makhluk hidup menetas di tangannya.

### 2. **Pak Bram** — *Pengrajin Kayu & Terarium Tua*
- **Kepribadian:** Hangat, bicara pelan, penuh nostalgia. Tangannya selalu berbau kayu pinus dan vernis.
- **Konflik:** Sejak istrinya berpulang 4 tahun lalu, rumahnya terlalu sunyi. Istrinya dulu selalu membuka jendela malam hanya untuk mendengar derik jangkrik dan melihat kunang-kunang masuk beranda.
- **Peran Gameplay:** Pembuat dan peng-upgrade **Terarium, Inkubator, dan Peralatan Lapangan** (jaring, botol observasi).
- **Arc:** Ketika kamu berhasil membiakkan spesies bersuara merdu atau kunang-kunang jinak untuk terarium berandanya, ia kembali membuka tirai rumahnya dan melukis sketsa terarium baru untukmu.

### 3. **Kira** — *Fotografer Alam Remaja*
- **Kepribadian:** Awalnya apatis, selalu menempel pada ponselnya karena terpaksa pindah dari kota besar mengikuti orang tua.
- **Konflik:** Merasa hidupnya berhenti di kota kecil yang membosankan—hingga ia melihat foto makro Kumbang Permata *Rare* di etalase tokomu.
- **Peran Gameplay:** Membeli serangga *Color Morph* (*Rare/Epic*) untuk sesi foto makro (serangga bisa dikembalikan atau dipelihara sebagai model!), lalu memposting hasil fotonya ke buletin/jaringan lokal—yang secara mekanik **menaikkan Reputasi Toko & mendatangkan pelanggan baru**.
- **Arc:** Menemukan passion sebagai fotografer konservasi dan menjadi juru bicara muda yang mempromosikan penyelamatan Lembah Kabut.

### 4. **Bu Sekar** — *Pemilik Toko Kue & Kebun Herbal*
- **Kepribadian:** Keibuan, blak-blakan, selalu membawa keranjang rempah atau kue madu hangat.
- **Konflik:** Kebun bunga edibel dan buah berinya gagal panen karena hama kutu daun dan kurangnya serangga penyerbuk.
- **Peran Gameplay:** Menjual bahan pakan & umpan organik (*Honey Nectar, Berry Mash*). Mengajarkan pemain tentang **fungsi ekologis serangga** (penyerbuk, predator hama seperti Kepik/Belalang Sembah, dan pengurai).
- **Arc:** Kebunnya mekar kembali dan ia menjadi penyokong utama Festival Sayap Malam dengan sajian kue madu khas lembah.

### 5. **Tuan Darmawan** — *Pengembang Properti & Kolektor Pribadi*
- **Kepribadian:** Sopan, karismatik, berbicara dengan logika bisnis dan estetika mewah. Ia terpesona oleh keindahan serangga, namun awalnya memandangnya sebagai trofi status dalam bingkai kaca.
- **Konflik & Dilema Moral (*Soul Choice*):** Membuka penawaran **4x lipat koin + 5 Permata Amber** untuk spesimen *Rare+*.
  - **Menolak (`REJECTED`):** Vitalitas seluruh 5 bioma naik `+10%`, skor konservasi `+15`, dan Trust Dr. Mira `+2`.
  - **Menerima (`ACCEPTED`):** Koin/Permata melimpah, tetapi vitalitas seluruh bioma turun `-5%`, skor konservasi `-15`, dan memicu dialog refleksi/tebusan hingga Babak IV.

### 6. **Nenek Laksmi** — *Penjaga Rawa Lentera & Penenun Sutra*
- **Peran Gameplay & Cerita:** Menjaga dermaga selatan Rawa Lentera dan memandu pemain menggunakan siklus **Siang → Senja → Malam** untuk mengamati **Kunang-kunang Sinkron (`BIOLUMINESCENT`)** pada Babak II & IV serta membuka Halaman Diari ke-4.

### 7. **Raka Pratama** — *Fotografer Ekspedisi Kanopi*
- **Peran Gameplay & Cerita:** Memantau gerbang timur laut Kanopi Damar untuk mendokumentasikan kebangkitan rantai makanan predator kanopi pada Babak III menjelang sidang Balai Kota.

---

## 6. Jembatan antara Narasi & Mekanik F2P

| Fitur Gameplay | Makna Naratif ("Kenapa Ini Ada?") | Fungsi Retensi & Monetisasi F2P |
|---|---|---|
| **The Living Atlas (Ensiklopedia)** | Buku peninggalan Kakek Arlo yang harus dilengkapi dengan ilustrasi, fakta sains nyata, catatan kakek, dan nama warga pemiliknya. | *Completionist Grind*: Pemain terdorong mengoleksi semua spesies & Rarity. |
| **Lineage Tag (Silsilah Induk)** | Mencatat asal-usul serangga (*"Keturunan Gen-4 dari Kumbang Tanduk Padang Semanggi"*). | Menciptakan keterikatan emosional agar serangga tidak terasa seperti item generik sekali pakai. |
| **Order Reguler vs Special Story Order** | Warga umum butuh serangga harian (ritme santai); 5 NPC inti datang membawa babak cerita baru. | Pelanggan reguler = *loop koin cepat*; NPC inti = motivasi jangka panjang. |
| **Release to Wild (Konservasi)** | Mengembalikan hasil ternak ke lembah agar Festival Sayap Malam hidup kembali. | *Sink* ekonomi yang sehat + membuka akses *Rarity* lebih tinggi secara alami. |
| **Terarium Custom (Dekorasi)** | Merangkai miniatur alam (lumut, kayu apung, anggrek mini, lampu hangat) di ruang kaca. | Sumber utama IAP kosmetik yang estetis tanpa mengganggu *balance* cerita (*non-P2W*). |

---

## 7. Arahan Sensori (Visual & Audio Identity)

### Visual (*Dual-Contrast Hand-Drawn: Bold Chibi + Naturalist Insects*)
- **Karakter Manusia (*Bold-Ink Chibi*):**
  - **Proporsi & Garis:** Proporsi kompak (sekitar 1:2 hingga 1:2.5 *head-to-body*), menggunakan **garis tinta tegas (*crisp variable-weight line art*)**, lipatan baju terstruktur, serta bayangan *cel-shading* bertekstur yang tajam (bukan chibi pastel polos/lembek).
  - **Stage Dialog Besar Gaya *Citampi Stories* & Pipeline *Bust-Up*:** Selain *full-body cutout* (`896×1200 RGBA`), `scripts/pipeline/build_character_portraits.py` (`bun run build:portraits`) memproduksi varian potret **Bust-Up (`560×600 RGBA`)** agar pada saat berbicara di Overworld (`InkDialogueBox.tscn`), gambar NPC tampil besar (`250×265px`) menjulang di atas bingkai teks berdampingan dengan Protagonis (`215×230px`), serta jelas terbaca di counter `BreedingShop` (`168×196px`), kartu `StoryJournalModal`, `PrologueModal`, dan `EpilogueModal`.
  - **Fungsi Desain:** Siluet karakter dan ekspresi wajah langsung terbaca jelas di layar *smartphone* saat berdialog, namun tetap mampu membawa nada cerita yang dewasa, hangat, dan serius (seperti kontras karakter di *Don't Starve* versi hangat / *Citampi Stories* / *Made in Abyss*).
- **Serangga & Terarium (*Hand-Drawn Naturalist*):**
  - Tetap digambar **realistis secara anatomi** ala ilustrasi buku lapangan abad ke-19 (Maria Sibylla Merian / Ernst Haeckel) dengan detail urat sayap, kilau kitin, dan tekstur daun.
- **Aturan Harmonisasi Gaya (Penting untuk Tim Art!):** Agar karakter *chibi* dan serangga realistis tidak terlihat seperti dua game berbeda yang ditempel paksa, satukan keduanya dengan **tinta line-art yang sama** (cokelat-arang tua `#2B2118`, bukan hitam pekat `#000000`), **palet warna bumi hangat**, dan **overlay tekstur kertas katun halus (*parchment grain*)**.
- **Tekstur UI:** Kertas katun krem hangat (*parchment*), bingkai kuningan/tembaga (*brass*), dan laci kayu.
- **Aturan Kurasi Spesies Awal ("Anti-Ick Rule"):** 20 spesies pertama difokuskan pada *charismatic microfauna* (kupu-kupu, kumbang tanduk mengkilap, kunang-kunang, belalang anggrek, kumbang kura-kura emas, *rubber ducky isopod*). Spesies yang berpotensi memicu fobia (laba-laba/lipan) hanya masuk opsional di bioma lanjut dengan **Phobia Filter Toggle**.

### Audio (*Tactile Nature ASMR*)
- **Ambient Dinamis:** Suara rintik hujan lembut di atap kaca konservatori, derik jangkrik malam, gemerisik daun saat menyapu semak di bioma.
- **Tactile SFX:** Bunyi semprotan air (*mist spritz*) saat merawat terarium, bunyi tutup kaca dibuka, gesekan pensil/pena saat mencatat entri baru di *The Living Atlas*, dan ketukan lembut pada kaca terarium.
- **Musik:** Akustik minimalis (gitar nilon, kalimba, piano lembut, flute) yang menyesuaikan fase hari dan bioma.

---

## 8. Struktur Kampanye Cerita (*Prolog → Babak I–IV → Epilog*)

0. **Prolog Interaktif (*Rumah Kaca yang Tertidur*):** 4-slide narasi pembuka warisan Kakek Ardi, ancaman lelang Tuan Darmawan, dan pilihan fokus hari pertama (`FOCUS_POLLINATORS` vs `FOCUS_ORCHID_STUDY`).
1. **Babak I — *Akar di Bawah Kaca* (Hari 1–3):** Memulihkan penyerbuk kebun Bu Sekar, menguji rak pengurai Pak Bram, dan menyerahkan spesimen bukti hidup pertama kepada Dr. Mira.
2. **Babak II — *Lentera & Serasah Hutan* (Hari 4–6):** Eksperimen pakan morf (`ORCHID_PINK_MORPH`, `AMBER_GOLD_MORPH`), misi malam Rawa Lentera bersama Nenek Laksmi, serta kubah kaca ganda Pak Bram.
3. **Babak III — *Sidang Balai Kota & Godaan Kolektor* (Hari 7–8):** Puncak konflik dengan Tuan Darmawan, spesimen kamuflase untuk Dewan Kota, serta dokumentasi predator Kanopi Damar bersama Raka Pratama (`AZURE_MIST_MORPH`).
4. **Babak IV — *Puncak Punggung Anggrek* (Hari 9–10):** Menyatukan cahaya Rawa Lentera dan mekarnya **Belalang Anggrek (`ORC_01`)** dewasa tingkat *Rare+* di hadapan seluruh warga & Dewan Kota, sekaligus membuka Halaman Diari ke-7.
5. **Epilog & Mode Sanctuary Bebas (*Festival Mekarnya Lembah Kabut*):** Selebrasi kemenangan konservatori (dengan dua varian penutup berdasarkan pilihan Dilema Darmawan), penganugerahan lencana `MASTER_GUARDIAN`, dan permainan *Endless Post-Game* untuk melengkapi 100% Atlas & Morph Mythic.
