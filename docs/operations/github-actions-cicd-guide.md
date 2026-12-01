# 🚀 Panduan Pipeline CI/CD GitHub Actions & Instalasi Game — *The Amber Terrarium*

Dokumen ini menjelaskan arsitektur otomatisasi **Continuous Integration & Continuous Delivery (CI/CD)** menggunakan **GitHub Actions**, serta panduan langkah-demi-langkah bagi pemain atau tester untuk **mengunduh dan menginstal game langsung dari GitHub Releases**.

---

## 🏗️ 1. Arsitektur Pipeline CI/CD

Pipeline dibagi menjadi dua workflow otomatis di direktori `.github/workflows/`:

```
                    ┌────────────────────────────┐
                    │  Git Push / Pull Request   │
                    └─────────────┬──────────────┘
                                  │
                                  ▼
                ┌───────────────────────────────────┐
                │        ci.yml (Verification)      │
                │  - Bun install & build            │
                │  - Asset Sync (7 JSON, 44 WebP)   │
                │  - 90 TypeScript Domain Tests     │
                │  - 18 Godot Headless Engine Tests │
                └───────────────────────────────────┘
                                  │
            ┌─────────────────────┴─────────────────────┐
            │ Git Tag (v*.*.*) / Manual Dispatch        │
            ▼                                           ▼
┌─────────────────────────────────┐   ┌──────────────────────────────────┐
│   release.yml: Build Windows    │   │    release.yml: Build Android    │
│  - Setup Godot Linux            │   │  - Setup JDK 17 & Android SDK    │
│  - Export Windows Desktop (.exe)│   │  - Keystore setup (Secret/Auto)  │
│  - Package .zip with README     │   │  - Export .apk (Direct Install)  │
│                                 │   │  - Export .aab (Play Store)      │
└────────────────┬────────────────┘   └─────────────────┬────────────────┘
                 │                                      │
                 └──────────────────┬───────────────────┘
                                    │
                                    ▼
                ┌───────────────────────────────────────┐
                │    release.yml: Publish Release       │
                │  - Compute SHA256 Checksums           │
                │  - Create GitHub Release              │
                │  - Upload .apk, .aab, .zip, checksums │
                └───────────────────────────────────────┘
```

---

## 📱 2. Cara Menginstal Game di HP Android Langsung dari GitHub

Pemain atau penguji tidak perlu menunggu persetujuan toko aplikasi. Game dapat langsung dipasang ke HP Android:

### Langkah 1: Unduh File APK
1. Buka halaman GitHub repositori proyek Anda di browser HP (Chrome / Firefox / Samsung Internet).
2. Masuk ke tab **Releases** (atau buka `https://github.com/<owner>/<repo>/releases`).
3. Pada rilis terbaru, gulir ke bagian **Assets**.
4. Ketuk dan unduh file:
   **`TheAmberTerrarium.apk`**

### Langkah 2: Izinkan Pemasangan (*Install Unknown Apps*)
1. Setelah unduhan selesai, ketuk notifikasi unduhan atau buka file melalui aplikasi **Files / Download**.
2. Jika Android menampilkan peringatan keamanan:  
   *"For your security, your phone is not allowed to install unknown apps from this source"*
3. Ketuk **Settings** > Aktifkan toggle **Allow from this source** (*Izinkan dari sumber ini*).
4. Kembali ke layar instalasi dan ketuk **Install**.

### Langkah 3: Jalankan Game
1. Ikon **The Amber Terrarium** (logo kumbang emas botanical) akan muncul di menu aplikasi HP Anda.
2. Buka game: Orientasi layar akan otomatis mengunci ke **Landscape**, antarmuka safe-area notch aktif, dan kontrol D-Pad/Joystick siap digunakan!

---

## 💻 3. Cara Menjalankan Game di Windows Desktop

1. Di halaman **Releases**, unduh file:  
   **`TheAmberTerrarium-Windows-x86_64.zip`**
2. Klik kanan file zip dan pilih **Extract All...** (Ekstrak Semua).
3. Buka folder hasil ekstrak dan klik dua kali:  
   **`TheAmberTerrarium.exe`**
4. Game berjalan secara mandiri (*standalone single-binary* dengan embedded PCK) menggunakan driver OpenGL ES 3.0 yang stabil tanpa dependensi instalasi tambahan.

---

## 📦 4. Aset yang Dihasilkan pada Setiap Rilis

| Nama File | Ukuran Tipikal | Platform / Fungsi | Cara Penggunaan |
|---|---|---|---|
| **`TheAmberTerrarium.apk`** | ~35 MB | Android 8.0+ (Oreo s/d 14+) | **Instal langsung di HP Android** |
| **`TheAmberTerrarium.aab`** | ~33 MB | Google Play Console | Unggah ke Play Console (App Bundle) |
| **`TheAmberTerrarium-Windows-x86_64.zip`** | ~40 MB | Windows 10/11 64-bit | Ekstrak & jalankan `.exe` |
| **`checksums.txt`** | < 1 KB | Seluruh Platform | Verifikasi integritas hash SHA256 |

---

## 🔑 5. Konfigurasi GitHub Secrets (Opsional tapi Direkomendasikan)

Jika Anda ingin biner `.apk` dan `.aab` ditandatangani menggunakan sertifikat rilis privat resmi Anda (bukan sertifikat auto-fallback), tambahkan rahasia berikut di **Settings > Secrets and variables > Actions**:

| Secret Name | Deskripsi | Contoh Nilai |
|---|---|---|
| `ANDROID_KEYSTORE_BASE64` | File `.keystore` yang di-encode ke Base64 | `MIIKewIBAzCCCm...` |
| `ANDROID_KEYSTORE_PASSWORD` | Kata sandi release keystore | `PasswordAman123!` |
| `ANDROID_KEY_ALIAS` | Alias kunci sertifikat | `amber_release_key` |

> [!NOTE]
> **Toleransi Kegagalan (Fail-Safe):** Jika rahasia di atas belum diisi oleh pengembang, workflow secara otomatis membuat sertifikat release mandiri saat kompilasi. Dengan demikian, pipeline GitHub Actions **tidak akan pernah gagal (build error)** hanya karena belum mengisi secret.

---

## 🚀 6. Cara Memicu Rilis Otomatis

### Opsi A: Mendorong Git Tag (Otomatis)
Cukup buat tag rilis baru dan push ke GitHub:
```bash
git tag v1.0.0
git push origin v1.0.0
```
Pipeline akan otomatis berjalan, memvalidasi 100% test, membangun binary Windows & Android, dan membuat halaman GitHub Release siap unduh.

### Opsi B: Pemicu Manual via GitHub Web UI
1. Buka tab **Actions** di repositori GitHub Anda.
2. Di panel kiri, klik **Build & Publish Release Packages**.
3. Klik tombol **Run workflow**.
4. Masukkan tag versi (contoh: `v1.0.0`) dan centang apakah ini *pre-release*.
5. Klik tombol hijau **Run workflow**.
