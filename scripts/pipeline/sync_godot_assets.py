"""Synchronize runtime sprites, XML balance/catalog, story, and education data into godot/.

Godot 4's `res://` virtual filesystem requires all runtime scenes, textures, and
JSON configs to live inside the `godot/` directory root (`project.godot`).
Canonical location: scripts/pipeline/sync_godot_assets.py (Sprint 17 repo hygiene).
"""

from __future__ import annotations

import json
from pathlib import Path
import shutil
import xml.etree.ElementTree as ET


def find_workspace_root() -> Path:
    """Find repository workspace root by locating package.json and godot/."""
    current = Path(__file__).resolve()
    for parent in current.parents:
        if (parent / "package.json").exists() and (parent / "godot").exists():
            return parent
    return current.parents[2]


def _parse_balance_value(raw: str) -> int | float:
    return float(raw) if "." in raw else int(raw)


def _export_species_catalog(
    xml_path: Path,
    atlas_json_path: Path,
    out_json: Path,
) -> bool:
    """Compile species_registry.xml + entomology_atlas.json into unified Godot JSON."""
    if not xml_path.exists():
        return False
    tree = ET.parse(xml_path)
    root_el = tree.getroot()

    balance_constants: dict[str, int | float] = {}
    for c_el in root_el.findall("./BalanceConstants/Constant"):
        c_name = c_el.attrib.get("name", "").strip()
        c_val = c_el.attrib.get("value", "0").strip()
        if c_name:
            balance_constants[c_name] = _parse_balance_value(c_val)

    atlas_map: dict[str, object] = {}
    if atlas_json_path.exists():
        atlas_raw = json.loads(atlas_json_path.read_text(encoding="utf-8"))
        atlas_map = atlas_raw.get("speciesEducation", {})

    species_list: list[dict[str, object]] = []
    for sp_el in root_el.findall("./SpeciesList/Species"):
        sp_id = sp_el.attrib.get("id", "")
        env_el = sp_el.find("IdealEnvironment")
        growth_el = sp_el.find("GrowthSeconds")
        diets = [d.text.strip() for d in sp_el.findall("./PreferredDiets/Diet") if d.text]
        tags = [t.text.strip() for t in sp_el.findall("./EcologyTags/Tag") if t.text]
        morphs = [
            {
                "rarity": m.attrib.get("rarity", "COMMON"),
                "label": m.attrib.get("label", ""),
                "primary": m.attrib.get("primary", "#D97706"),
                "accent": m.attrib.get("accent", "#FEF3C7"),
                "iridescent": m.attrib.get("iridescent", "false") == "true",
            }
            for m in sp_el.findall("./Morphs/Morph")
        ]
        species_list.append({
            "id": sp_id,
            "biomeId": sp_el.attrib.get("biomeId", ""),
            "metamorphosis": sp_el.attrib.get("metamorphosis", "HOLOMETABOLA"),
            "basePriceCoins": int(sp_el.attrib.get("basePriceCoins", "100")),
            "indicator": sp_el.attrib.get("indicator", "false") == "true",
            "commonName": (sp_el.findtext("CommonName") or "").strip(),
            "scientificName": (sp_el.findtext("ScientificName") or "").strip(),
            "idealTempMinC": int(env_el.attrib.get("tempMinC", "22")) if env_el is not None else 22,
            "idealTempMaxC": int(env_el.attrib.get("tempMaxC", "28")) if env_el is not None else 28,
            "idealHumidityMinPct": int(env_el.attrib.get("humidityMinPct", "60")) if env_el is not None else 60,
            "idealHumidityMaxPct": int(env_el.attrib.get("humidityMaxPct", "80")) if env_el is not None else 80,
            "growthSeconds": {
                "egg": int(growth_el.attrib.get("egg", "90")) if growth_el is not None else 90,
                "juvenile": int(growth_el.attrib.get("juvenile", "200")) if growth_el is not None else 200,
                "pupa": int(growth_el.attrib.get("pupa", "0")) if growth_el is not None else 0,
            },
            "preferredDiets": diets,
            "ecologyTags": tags,
            "morphs": morphs,
            "education": atlas_map.get(sp_id, {}),
        })

    payload = {
        "schemaVersion": 1,
        "balanceConstants": balance_constants,
        "species": species_list,
    }
    out_json.write_text(json.dumps(payload, indent=2, ensure_ascii=False), encoding="utf-8")
    return True


def sync_godot_resources(root: Path) -> tuple[int, int]:
    """Copy clean WebP sprites and compiled JSON configs into godot/assets/ and godot/data/."""
    godot_dir = root / "godot"
    src_data = root / "data"
    dst_data = godot_dir / "data"
    dst_data.mkdir(parents=True, exist_ok=True)

    json_count = 0
    for rel_src, dst_name in (
        (src_data / "terrarium_habitat.json", "terrarium_habitat.json"),
        (src_data / "entomology_atlas.json", "entomology_atlas.json"),
        (src_data / "overworld_maps.json", "overworld_maps.json"),
        (src_data / "overworld_dialogues.json", "overworld_dialogues.json"),
        (src_data / "story" / "act1_vertical_slice.json", "act1_vertical_slice.json"),
        (src_data / "story" / "campaign_story.json", "campaign_story.json"),
    ):
        if rel_src.exists():
            shutil.copy2(rel_src, dst_data / dst_name)
            json_count += 1

    if _export_species_catalog(
        src_data / "species_registry.xml",
        src_data / "entomology_atlas.json",
        dst_data / "species_catalog.json",
    ):
        json_count += 1

    manifest_src = root / "assets" / "sprites" / "manifest.json"
    sprites_dst = godot_dir / "assets" / "sprites"
    sprites_dst.mkdir(parents=True, exist_ok=True)
    if manifest_src.exists():
        shutil.copy2(manifest_src, sprites_dst / "manifest.json")
        json_count += 1

    webp_count = 0
    src_sprites = root / "assets" / "sprites"
    expected_rels: set[Path] = set()
    for webp_file in src_sprites.rglob("*.webp"):
        rel = webp_file.relative_to(src_sprites)
        expected_rels.add(rel)
        target = sprites_dst / rel
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(webp_file, target)
        webp_count += 1

    for old_webp in sprites_dst.rglob("*.webp"):
        if old_webp.relative_to(sprites_dst) not in expected_rels:
            old_webp.unlink()
            imp = old_webp.with_name(old_webp.name + ".import")
            if imp.exists():
                imp.unlink()

    return json_count, webp_count


def main() -> None:
    """Sync runtime assets into godot/."""
    root = find_workspace_root()
    j_cnt, w_cnt = sync_godot_resources(root)
    print(f"Synced {j_cnt} JSON configs and {w_cnt} WebP sprites into godot/")


if __name__ == "__main__":
    main()
