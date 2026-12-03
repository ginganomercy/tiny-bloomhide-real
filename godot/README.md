# Tiny Bloomhide — Godot 4.7+ & MCP Animation Workflow Guide

Folder `godot/` adalah proyek **Tiny Bloomhide** (*Godot 4.7+ Mobile Landscape `1280×720`*) yang sudah dilengkapi sistem gerakan langsung di engine (*Shader Vertex FK + `Path2D` + `Tween` Bezier + `GPUParticles2D` + `PointLight2D` + Squash-and-Stretch*).

---

## 1. Status Lingkungan & Cara Menjalankan (`F5`)
> Status sistem: Godot Engine `v4.7.2` terverifikasi di `C:\Tools\Godot\Godot_v4.7.2-stable_win64.exe`.

1. **Godot Engine `4.7.2`** (terpasang di `C:\Tools\Godot\Godot_v4.7.2-stable_win64.exe`, atau pasang ulang via PowerShell):
   ```powershell
   New-Item -ItemType Directory -Path "C:\Tools\Godot" -Force | Out-Null
   Invoke-WebRequest -Uri "https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_win64.exe.zip" -OutFile "$env:TEMP\godot.zip"
   Expand-Archive "$env:TEMP\godot.zip" -DestinationPath "C:\Tools\Godot" -Force
   ```
2. **Sinkronkan Aset WebP & JSON ke `res://`:**
   Setiap kali sprite/manifest di repo utama diperbarui, jalankan:
   ```powershell
   bun run sync:assets
   # atau langsung: python scripts/pipeline/sync_godot_assets.py
   ```
   *(Mengisi `godot/data/` dan `godot/assets/sprites/` agar path `res://` valid 100% di Godot.)*
3. **Buka Proyek & Jalankan:**
   * Buka Godot 4 → **Import** → pilih `godot/project.godot` → tekan **`F5`** untuk melihat `MDW_01` terbang *Bezier*, `ORC_01` merayap menapak di `BranchOrchidPath`, `MRS_01` bercahaya `PointLight2D`, dan klik pada makhluk untuk memicu *Tap-Reactive Squash/Strike*!

---

## 2. Menghubungkan **Godot MCP** ke Antigravity (Agar AI Bisa Mengatur Node, Animasi & Scene Langsung)

Hasil pemeriksaan **Agent Marketplace Antigravity** saat ini belum memiliki *plugin* Godot bawaan, tetapi Antigravity mendukung MCP eksternal standar melalui konfigurasi `C:\Users\RAFLY A.R\.gemini\config\mcp_config.json`.

### Opsi MCP Paling Stabil untuk Stack Ini: **`Coding-Solo/godot-mcp`** (Node.js)
Cocok karena Node.js sudah terinstal di workspace ini:

1. **Clone & build Godot MCP Server:**
   ```powershell
   git clone https://github.com/Coding-Solo/godot-mcp.git C:\Tools\godot-mcp
   cd C:\Tools\godot-mcp
   npm install
   npm run build
   ```
2. **Daftarkan ke `C:\Users\RAFLY A.R\.gemini\config\mcp_config.json`** (tambahkan entry berikut di dalam object `"mcpServers"`):
   ```json
   {
     "mcpServers": {
       "godot": {
         "command": "node",
         "args": ["C:/Tools/godot-mcp/build/index.js"],
         "env": {
           "GODOT_PATH": "C:/Tools/Godot/Godot_v4.7.2-stable_win64.exe",
           "DEBUG": "true"
         }
       }
     }
   }
   ```
3. **Aktifkan:** Di Antigravity IDE klik **`Additional Options (...) > MCP Servers`** untuk memastikan status `godot` terhubung. Setelah aktif, asisten bisa membuat node `Skeleton2D`, mengatur `AnimationPlayer`, mengubah *keyframe*, menginspeksi error debug Godot, hingga memutar scene langsung.

*(Alternatif bila memakai **Godot .NET / C#**: `IvanMurzak/Godot-MCP` menyediakan dock plugin dalam editor + screenshot viewport otomatis.)*

---

## 3. Cara Membuat Gerakan Lebih Halus Lagi di Godot 4 (`Skeleton2D` / `Spine 2D`)

Sistem yang sudah terpasang di `godot/` saat ini memakai **`wingspan_creature_rig.gdshader` + `scripts/entities/InsectCreature2D.gd`** (otomatis menggerakkan sayap/antena/pegas ketuk + Rarity shader bahkan untuk sprite tunggal). Seluruh full-screen `.tscn` kini berada di `scenes/screens/` dan overlay reusable berada di `scenes/ui/`. Untuk level animasi **terbaik (anatomi persendian penuh)**:

1. **Pisahkan Bagian Tubuh di Krita / Photoshop:** ekspor `body.png`, `head.png`, `wing_top.png`, `wing_bottom.png`, `leg_a.png` transparan, lalu pasang di node **`Skeleton2D` + `Bone2D` + `Polygon2D` + `SkeletonModification2DFABRIK` (IK)** langsung di Godot 4 — *atau* rig di **Spine 2D / DragonBones**.
2. **Pasang `AnimationTree` (State Machine):** buat state `Idle`, `Walk`, `Fly`, `TapStrike` dengan *crossfade blend time* `0.22s`.
3. **Tempelkan `wingspan_creature_rig.gdshader`:** pertahankan `ShaderMaterial` kami pada setiap `Polygon2D` / `SpineSprite` agar sistem *Rarity Morph* (`Common → Mythic Iridescent`) dan *glow* kunang-kunang tetap bekerja otomatis.
