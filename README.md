# Tiny Bloomhide

*Kecil · Mekar · Tak Terlihat* — Cozy botanical **Wingspan-style** naturalist terrarium collector, field overworld explorer, and breeder built with **Godot `4.7.2`** (primary visual engine) and a **TypeScript Domain/Simulation Core**.

## Workspace Structure

```text
game-dev/
├── .github/                  # GitHub Actions CI/CD workflows & reusable composite actions
├── godot/                    # Primary Godot 4.7 Mobile Landscape (1280×720) project
│   ├── scenes/               # TitleScreen, OverworldWorld, TerrariumMain, CollectionCatalog, BreedingShop, FieldExpedition
│   ├── scripts/              # Scene controllers, overworld, services, UI helpers & 23 headless test suites
│   ├── shaders/              # wingspan_creature_rig.gdshader & wingspan_rarity.gdshader
│   ├── data/                 # Synced runtime configs (terrarium_habitat.json, species_catalog.json)
│   └── assets/               # Synced WebP cutouts, pixel sheets & conservatory backdrops
├── src/                      # Clean Architecture TypeScript simulation (domain, application, infrastructure)
├── tests/                    # Automated unit, simulation & CI/asset integrity tests (node --test)
├── data/                     # Single source of truth: species_registry.xml, wingspan_rigs.xml, JSON configs
├── assets/
│   ├── sprites/              # Runtime transparent WebP sprites & manifest.json
│   ├── masters_png/          # Archived lossless PNG source plates
│   ├── references/           # Visual reference sheets
│   └── svg/                  # Vector rigs & tiny-bloomhide-logo.svg
├── scripts/
│   ├── ci/                   # GitHub Actions Android export & keystore CLI helpers
│   ├── pipeline/             # Canonical asset sync, logo builder & pixel overworld generator
│   ├── tools/                # Offline cutout tools & local preview server
│   └── run_godot_tests.py    # Headless Godot 4 verification suite runner
├── preview/                  # [LEGACY] Experimental WebGL2 vertical slice prototype
└── docs/                     # Architecture guides, game design bible, operations & sprint plans
```

## Quick Commands

```powershell
# 1. Sync XML species catalog, habitat JSONs & clean WebP sprites into godot/
bun run sync:assets

# 2. Run full local verification (asset sync + TypeScript tests + 23 Godot headless suites)
bun run verify:all

# 3. Run Python CI helper unit tests
python -m unittest discover -s scripts/ci -p "test_*.py" -v

# 4. Launch Godot 4.7.2 Editor directly
bun run run:editor
```

Lihat [godot/README.md](godot/README.md) untuk panduan menjalankan engine & konfigurasi **Godot MCP**, serta [docs/README.md](docs/README.md) untuk indeks dokumentasi lengkap.
