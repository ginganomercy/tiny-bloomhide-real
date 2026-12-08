# Arsitektur & Batas Modul (*Module Boundaries*) — Tiny Bloomhide

Dokumen ini mendefinisikan batas lapisan (*Layered Architecture*) antara engine visual **Godot 4.7.2**, simulasi domain **TypeScript**, dan skrip pipeline **Python/CI** agar ketergantungan selalu searah dari luar ke dalam.

```mermaid
flowchart TD
    Pres["Presentation Layer (godot/scenes/, godot/scripts/scenes/, ui/, overworld/)"]
    App["Application & Facade Layer (GameStateService.gd, src/application/)"]
    Dom["Domain Layer (services/domains/, src/domain/, data/*.xml)"]
    Infra["Infrastructure & Tooling (AtomicSaveStore.ts, XmlParser.ts, scripts/pipeline/)"]

    Pres --> App
    App --> Dom
    Dom --> Infra
```

## Aturan Ketergantungan
1. **Presentation → Application/Facade:** Scene controller Godot hanya memanggil `GameStateService` (Autoload Facade), `AudioFeedbackService`, dan `MobileSafeAreaService`, bukan langsung menulis file JSON `user://` atau menghitung rumus breeding inline.
2. **Data Single Source of Truth (`data/` → `godot/data/`):** Seluruh definisi spesies, rig anatomi, dan konfigurasi bioma berasal dari `data/*.xml` dan `data/*.json`, disinkronkan ke `godot/` lewat `bun run sync:assets` (`scripts/pipeline/sync_godot_assets.py`). Jangan mengedit file hasil sinkronisasi di `godot/data/` secara manual tanpa memperbarui sumbernya.
3. **Domain Parity (`src/` vs `godot/`):** Logika deterministik pada `src/domain/` dan `src/application/` menjadi referensi matematika yang diverifikasi oleh suite TypeScript dan dicerminkan pada modul domain GDScript.
4. **CI & Asset Tooling (`scripts/`):**
   - `scripts/pipeline/`: Skrip aktif build & sinkronisasi aset (`sync_godot_assets.py`, `build_character_portraits.py`, `build_character_expressions.py`, `build_pixel_overworld_assets.py`, `build_pixel_chibi_cast.py`, `build_logo_assets.py`).
   - `scripts/ci/`: Helper teruji untuk GitHub Actions (`configure_android_export.py`).
   - `scripts/tools/`: Utilitas offline & legacy preview server.
