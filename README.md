# The Amber Terrarium

Cozy botanical **Wingspan-style** naturalist terrarium collector & breeder built with **Godot 4.7+** (primary visual engine) and a **TypeScript Domain/Simulation Core**.

## Workspace Structure

```text
game-dev/
├── godot/                  # Primary Godot 4.7 Mobile Landscape (1280×720) project
│   ├── scenes/             # TerrariumMain.tscn (aquarium view) & CollectionCatalog.tscn (collector book)
│   ├── scripts/            # TerrariumSceneController.gd, InsectCreature2D.gd, CollectionCatalogController.gd
│   ├── shaders/            # wingspan_creature_rig.gdshader (secondary motion + rarity morphs)
│   ├── data/               # Synced runtime configs (terrarium_habitat.json, species_catalog.json)
│   └── assets/sprites/     # Synced WebP cutouts & conservatory backdrop
├── src/                    # Clean Architecture TypeScript simulation (domain, application, infrastructure)
├── tests/                  # Automated unit, simulation & rig/asset integrity tests (node --test)
├── data/                   # Single source of truth: species_registry.xml, wingspan_rigs.xml, terrarium_habitat.json
├── assets/
│   ├── sprites/            # Runtime transparent WebP sprites & manifest.json
│   ├── masters_png/        # Archived lossless PNG source plates for external rigging (Krita / Spine 2D)
│   ├── references/         # Wingspan & character visual references
│   └── svg/                # Vector reference rigs
├── scripts/                # sync_godot_assets.py, cutout_clean_species.py, dev-server.mjs
├── preview/                # Legacy WebGL2 browser studio & vertical slice prototype
└── docs/                   # Game design bible, biome plans & sprite plans
```

## Quick Commands

```powershell
# 1. Sync XML species catalog, habitat JSONs & clean WebP sprites into godot/
python scripts/sync_godot_assets.py

# 2. Run TypeScript build & automated verification suite (15 tests)
npm test

# 3. Launch Godot 4.7.2 Editor directly
& "C:\Tools\Godot\Godot_v4.7.2-stable_win64.exe" --editor --path ".\godot"
```

Lihat [godot/README.md](godot/README.md) untuk panduan koneksi **Godot MCP** ke Antigravity.
