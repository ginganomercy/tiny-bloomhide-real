# 🔐 Panduan Penandatanganan & Keystore Android — *The Amber Terrarium*

Panduan ini mengatur standar keamanan penerbitan Android App Bundle (`.aab`) untuk rilis komersial di **Google Play Store**.

---

## 1. Persyaratan Lingkungan (*Prerequisites*)

- **Java Development Kit (JDK 17+)**: Memiliki utilitas `keytool`.
- **Android SDK Platform-Tools & Build-Tools (API 34)**: Min SDK 26, Target SDK 34.
- **Godot 4.7.2 Android Export Templates**: Sudah terpasang pada environment build.

Verifikasi instalasi `keytool`:
```bash
keytool -help
```

---

## 2. Pembuatan Release Keystore Baru

Jalankan perintah berikut di PowerShell atau terminal aman (jangan simpan di dalam folder publik):

```powershell
keytool -v -genkeypair `
  -keystore "the_amber_terrarium_release.keystore" `
  -alias "amber_release_key" `
  -keyalg RSA `
  -keysize 2048 `
  -validity 10000 `
  -storetype JKS
```

### Parameter Kritis:
| Parameter | Nilai yang Direkomendasikan | Alasan Keamanan |
|---|---|---|
| `-keystore` | `the_amber_terrarium_release.keystore` | Nama file keystore privat |
| `-alias` | `amber_release_key` | Alias unik untuk sertifikat rilis |
| `-keyalg` | `RSA` | Standar enkripsi asimetris Android |
| `-keysize` | `2048` (atau `4096`) | Standar industri Google Play |
| `-validity` | `10000` (hari ~27 tahun) | Memastikan sertifikat aktif selama siklus hidup game |
| `-storetype` | `JKS` / `PKCS12` | Format container sertifikat standar |

> [!CAUTION]
> **JANGAN PERNAH MENYIMPAN KEYSTORE KE GIT REPOSITORY!**  
> Pastikan `.keystore` dan `.jks` ada di `.gitignore`. Kehilangan keystore sebelum mendaftar di Play App Signing dapat menyebabkan game tidak bisa di-update selamanya.

---

## 3. Konfigurasi di Godot Engine

### Opsi A: Melalui Editor GUI (Pengembangan Lokal)
1. Buka Godot Editor (`bun run run:editor`).
2. Masuk ke **Project** > **Export...** > Pilih preset **Android**.
3. Di panel kanan pada kategori **Keystore**:
   - **Release User**: `amber_release_key`
   - **Release Password**: *(Kata sandi keystore Anda)*
   - **Release**: Path ke file `the_amber_terrarium_release.keystore`

### Opsi B: Melalui Environment Variables (CI/CD Pipeline)
Untuk build otomatis di GitHub Actions / GitLab CI tanpa memasukkan password ke repository:
```bash
export GODOT_ANDROID_KEYSTORE_RELEASE="/secure/path/to/the_amber_terrarium_release.keystore"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER="amber_release_key"
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$SECURE_STORE_PASSWORD"
```

---

## 4. Google Play App Signing

Google Play Store mewajibkan pengunggahan dalam format **Android App Bundle (`.aab`)**:
1. Keystore yang dibuat di atas berfungsi sebagai **Upload Key**.
2. Google Play akan memverifikasi Upload Key Anda, lalu menandatangani APK distribusi akhir pengguna dengan **Google Play App Signing Key**.
3. Jika Upload Key Anda hilang, Google Play Developer Console menyediakan opsi reset upload key melalui identitas verifikasi akun pengembang.

---

## 5. Perintah Ekspor Produksi via CLI

Setelah template Android dan keystore siap, buat paket rilis `.aab`:

```powershell
& "C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path godot --export-release "Android" ../builds/android/TheAmberTerrarium.aab
```

Atau menggunakan pintasan npm/bun:
```bash
bun run build:android
```

Paket rilis `.aab` siap diunggah ke Google Play Console pada jalur **Internal Testing** atau **Production Track**.
