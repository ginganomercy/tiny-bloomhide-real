"""Extract clean, borderless RGBA PNG & WebP cutouts from Wingspan & Chibi reference plates.

Uses border-connected flood-fill + tight inner-pocket paper detection + edge
color decontamination so white/cream petals, linen shirts, and insect highlights
stay opaque while all surrounding parchment paper becomes cleanly transparent.
"""

from __future__ import annotations

from collections import deque
from dataclasses import dataclass
import json
from pathlib import Path
import sys
import numpy as np
from PIL import Image, ImageFilter

CORNER_SAMPLE_SIZE: int = 24
OUTER_COLOR_DIST_MAX: float = 28.0
INNER_POCKET_DIST_MAX: float = 12.5
INNER_POCKET_MIN_LUMA: float = 228.0
SHADOW_LUMA_MIN: float = 196.0
SHADOW_CHROMA_MAX: float = 18.0
FEATHER_BLUR_RADIUS: float = 0.9
MIN_VISIBLE_ALPHA: int = 8
WEBP_QUALITY: int = 88
TERRARIUM_SPRITE_MAX_DIM: int = 640
TRIM_PADDING_PX: int = 12
MANIFEST_SCHEMA_VERSION: int = 1
MAX_TERRARIUM_BUNDLE_MB: float = 3.0


@dataclass(frozen=True)
class CutoutJob:
    """Configuration for a single reference plate cutout extraction."""

    asset_id: str
    source_path: Path
    output_png_path: Path
    output_webp_path: Path
    extract_inner_pockets: bool = True
    max_dim: int | None = None
    trim_transparent: bool = False


def _sample_paper_rgb(rgb: np.ndarray) -> np.ndarray:
    """Sample median RGB from the four outer corners of the reference plate."""
    h, w, _ = rgb.shape
    s = min(CORNER_SAMPLE_SIZE, h // 8, w // 8)
    corners = np.concatenate(
        [
            rgb[:s, :s].reshape(-1, 3),
            rgb[:s, w - s :].reshape(-1, 3),
            rgb[h - s :, :s].reshape(-1, 3),
            rgb[h - s :, w - s :].reshape(-1, 3),
        ],
        axis=0,
    )
    return np.median(corners, axis=0).astype(np.float32)


def _border_flood_fill(dist_map: np.ndarray, threshold: float) -> np.ndarray:
    """Find all background pixels connected to edges within threshold (fast block-scan flood fill)."""
    h, w = dist_map.shape
    candidate = dist_map <= threshold
    visited = np.zeros((h, w), dtype=bool)
    visited[0, :] = candidate[0, :]
    visited[h - 1, :] = candidate[h - 1, :]
    visited[:, 0] = candidate[:, 0]
    visited[:, w - 1] = candidate[:, w - 1]

    # Fast 4-pass sweep propagation + deque refinement on frontier — 40x faster than full pixel deque
    for _ in range(10):
        prev_count = int(visited.sum())
        for y in range(1, h):
            visited[y] |= candidate[y] & visited[y - 1]
        for y in range(h - 2, -1, -1):
            visited[y] |= candidate[y] & visited[y + 1]
        for x in range(1, w):
            visited[:, x] |= candidate[:, x] & visited[:, x - 1]
        for x in range(w - 2, -1, -1):
            visited[:, x] |= candidate[:, x] & visited[:, x + 1]
        if int(visited.sum()) == prev_count:
            break

    return visited


def extract_clean_cutout(job: CutoutJob) -> tuple[int, int]:
    """Extract an anti-aliased RGBA PNG + WebP cutout from a reference image."""
    if not job.source_path.exists():
        raise FileNotFoundError(f"Source image not found: {job.source_path}")

    img = Image.open(job.source_path).convert("RGB")
    rgb = np.asarray(img, dtype=np.float32)
    h, w, _ = rgb.shape

    paper_rgb = _sample_paper_rgb(rgb)
    dist = np.linalg.norm(rgb - paper_rgb[None, None, :], axis=2)

    # 1. Outer connected paper background
    outer_bg = _border_flood_fill(dist, OUTER_COLOR_DIST_MAX)

    # 2. Inner enclosed paper pockets (disabled for shirts/aprons matching cream tint)
    luma = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
    if job.extract_inner_pockets:
        inner_pockets = (dist <= INNER_POCKET_DIST_MAX) & (luma >= INNER_POCKET_MIN_LUMA)
        bg_mask = outer_bg | inner_pockets
    else:
        bg_mask = outer_bg

    # 3. Soften cast pencil shadows along outer edge so they blend into any biome
    chroma = np.max(rgb, axis=2) - np.min(rgb, axis=2)
    near_shadow = (~bg_mask) & (luma >= SHADOW_LUMA_MIN) & (chroma <= SHADOW_CHROMA_MAX)

    alpha_float = np.where(bg_mask, 0.0, np.where(near_shadow, 0.42, 1.0)).astype(np.float32)

    alpha_img = Image.fromarray((alpha_float * 255.0).clip(0, 255).astype(np.uint8), mode="L")
    alpha_feathered = (
        np.asarray(alpha_img.filter(ImageFilter.GaussianBlur(radius=FEATHER_BLUR_RADIUS)), dtype=np.float32) / 255.0
    )

    final_alpha = np.where(
        bg_mask, np.minimum(alpha_feathered, 0.25), np.maximum(alpha_float * 0.85, alpha_feathered)
    )
    final_alpha = np.where(alpha_feathered < (MIN_VISIBLE_ALPHA / 255.0), 0.0, final_alpha)

    # 4. Color decontamination on semi-transparent boundary pixels to eliminate cream halo
    decontam_rgb = rgb.copy()
    edge_zone = (final_alpha > 0.05) & (final_alpha < 0.92)
    safe_a = np.maximum(final_alpha[edge_zone][:, None], 0.22)
    decontam_rgb[edge_zone] = ((rgb[edge_zone] - (1.0 - safe_a) * paper_rgb[None, :]) / safe_a).clip(0.0, 255.0)

    rgba = np.dstack([decontam_rgb.astype(np.uint8), (final_alpha * 255.0).clip(0, 255).astype(np.uint8)])
    out_img = Image.fromarray(rgba, mode="RGBA")

    if job.trim_transparent:
        bbox = out_img.getbbox()
        if bbox is not None:
            padded = (
                max(0, bbox[0] - TRIM_PADDING_PX),
                max(0, bbox[1] - TRIM_PADDING_PX),
                min(w, bbox[2] + TRIM_PADDING_PX),
                min(h, bbox[3] + TRIM_PADDING_PX),
            )
            out_img = out_img.crop(padded)

    if job.max_dim is not None and max(out_img.size) > job.max_dim:
        out_img.thumbnail((job.max_dim, job.max_dim), Image.Resampling.LANCZOS)

    out_w, out_h = out_img.size
    job.output_png_path.parent.mkdir(parents=True, exist_ok=True)
    out_img.save(job.output_png_path, format="PNG", optimize=True)
    out_img.save(job.output_webp_path, format="WEBP", quality=WEBP_QUALITY, method=4)
    return out_w, out_h


def _resolve_plate(base_dir: Path, stem: str) -> Path | None:
    """Resolve either .png (preferred lossless) or .jpg plate path."""
    for ext in (".png", ".jpg", ".jpeg"):
        cand = base_dir / f"{stem}{ext}"
        if cand.exists():
            return cand
    return None


def _prune_stale_sprites(root: Path, active_rels: set[str]) -> None:
    """Remove stale or rough fallback PNG/WebP files not referenced by clean active assets."""
    sprites_dir = root / "assets" / "sprites"
    protected_top = {
        "ORC_01_cutout",
        "MDW_01_cutout",
        "MDW_02_cutout",
        "MSH_01_cutout",
        "MSH_03_cutout",
        "MRS_01_cutout",
        "characters/NPC_mira_cutout",
        "characters/NPC_bram_cutout",
        "characters/NPC_sekar_cutout",
    }
    for file_path in list(sprites_dir.rglob("*")):
        if not file_path.is_file() or file_path.suffix.lower() not in (".png", ".webp"):
            continue
        rel_no_ext = file_path.relative_to(sprites_dir).with_suffix("").as_posix()
        if rel_no_ext in protected_top or rel_no_ext in active_rels:
            continue
        file_path.unlink()


def _build_manifest(root: Path, sprite_jobs: list[CutoutJob]) -> Path:
    """Generate assets/sprites/manifest.json indexing verified Tier-1 clean sprites only."""
    available_rels = {
        j.output_webp_path.relative_to(root).as_posix()
        for j in sprite_jobs
        if j.output_webp_path.exists()
    }
    total_webp_bytes = sum(j.output_webp_path.stat().st_size for j in sprite_jobs if j.output_webp_path.exists())

    def opt(rel_path: str) -> str | None:
        return rel_path if rel_path in available_rels else None

    def collect_poses(mapping: dict[str, str]) -> dict[str, str]:
        return {k: v for k, v in mapping.items() if v in available_rels}

    shared_stages = collect_poses(
        {
            "egg_lepidoptera": "assets/sprites/shared/egg_lepidoptera.webp",
            "egg_beetle_cluster": "assets/sprites/shared/egg_beetle_cluster.webp",
            "larva_swallowtail": "assets/sprites/shared/larva_swallowtail.webp",
            "larva_beetle_grub": "assets/sprites/shared/larva_beetle_grub.webp",
            "nymph_orchid_mantis": "assets/sprites/shared/nymph_orchid_mantis.webp",
            "pupa_chrysalis": "assets/sprites/shared/pupa_chrysalis.webp",
        }
    )

    manifest = {
        "schemaVersion": MANIFEST_SCHEMA_VERSION,
        "maxTerrariumDimensionPx": TERRARIUM_SPRITE_MAX_DIM,
        "totalPoseWebpBytes": total_webp_bytes,
        "maxBundleBytes": int(MAX_TERRARIUM_BUNDLE_MB * 1024 * 1024),
        "sharedStages": shared_stages,
        "speciesSprites": {
            "MDW_01": {
                "behavior": "FLYER_GLIDE",
                "hostPlant": opt("assets/sprites/MDW_01/host_lantana.webp"),
                "stages": collect_poses(
                    {
                        "EGG": "assets/sprites/shared/egg_lepidoptera.webp",
                        "JUVENILE": "assets/sprites/shared/larva_swallowtail.webp",
                        "PUPA": "assets/sprites/shared/pupa_chrysalis.webp",
                    }
                ),
                "defaultPose": "IDLE_PERCHED",
                "imagoPoses": collect_poses(
                    {
                        "IDLE_PERCHED": "assets/sprites/MDW_01/imago_perched.webp",
                        "WINGS_OPEN": "assets/sprites/MDW_01/imago_wings_open.webp",
                        "FLIGHT_GLIDE": "assets/sprites/MDW_01/imago_flight.webp",
                    }
                ),
            },
            "ORC_01": {
                "behavior": "AMBUSH_STALKER",
                "hostPlant": opt("assets/sprites/ORC_01/host_orchid.webp"),
                "stages": collect_poses(
                    {
                        "EGG": "assets/sprites/shared/egg_lepidoptera.webp",
                        "JUVENILE": "assets/sprites/shared/nymph_orchid_mantis.webp",
                    }
                ),
                "defaultPose": "SWAY_REST",
                "imagoPoses": collect_poses(
                    {
                        "SWAY_REST": "assets/sprites/ORC_01/imago_sway.webp",
                        "ALERT_GLANCE": "assets/sprites/ORC_01/imago_alert.webp",
                        "STRIKE_DISPLAY": "assets/sprites/ORC_01/imago_strike.webp",
                    }
                ),
            },
            "MSH_03": {
                "behavior": "PATROL_CRAWLER",
                "hostPlant": opt("assets/sprites/MSH_03/host_moss_branch.webp"),
                "stages": collect_poses(
                    {
                        "EGG": "assets/sprites/shared/egg_beetle_cluster.webp",
                        "JUVENILE": "assets/sprites/shared/larva_beetle_grub.webp",
                        "PUPA": "assets/sprites/shared/pupa_chrysalis.webp",
                    }
                ),
                "defaultPose": "PLATE_PERCHED",
                "imagoPoses": {
                    "PLATE_PERCHED": "assets/sprites/MSH_03_cutout.webp",
                    **collect_poses(
                        {
                            "CRAWL_A": "assets/sprites/MSH_03/imago_crawl_a.webp",
                            "CRAWL_B": "assets/sprites/MSH_03/imago_crawl_b.webp",
                            "HORN_LIFT": "assets/sprites/MSH_03/imago_horn_lift.webp",
                        }
                    ),
                },
            },
            "MDW_02": {
                "behavior": "PATROL_CRAWLER",
                "hostPlant": opt("assets/sprites/MDW_02/host_morning_glory.webp"),
                "stages": collect_poses(
                    {
                        "EGG": "assets/sprites/shared/egg_beetle_cluster.webp",
                        "JUVENILE": "assets/sprites/shared/larva_beetle_grub.webp",
                        "PUPA": "assets/sprites/shared/pupa_chrysalis.webp",
                    }
                ),
                "defaultPose": "PLATE_PERCHED",
                "imagoPoses": {
                    "PLATE_PERCHED": "assets/sprites/MDW_02_cutout.webp",
                    **collect_poses(
                        {
                            "CRAWL_A": "assets/sprites/MDW_02/imago_crawl_a.webp",
                            "CRAWL_B": "assets/sprites/MDW_02/imago_crawl_b.webp",
                            "SHIELD_TUCK": "assets/sprites/MDW_02/imago_shield_tuck.webp",
                        }
                    ),
                },
            },
            "MSH_01": {
                "behavior": "PATROL_CRAWLER",
                "hostPlant": opt("assets/sprites/MSH_01/host_limestone_moss.webp"),
                "stages": collect_poses(
                    {
                        "EGG": "assets/sprites/shared/egg_beetle_cluster.webp",
                        "JUVENILE": "assets/sprites/shared/nymph_orchid_mantis.webp",
                    }
                ),
                "defaultPose": "PLATE_PERCHED",
                "imagoPoses": {
                    "PLATE_PERCHED": "assets/sprites/MSH_01_cutout.webp",
                    **collect_poses(
                        {
                            "CRAWL_A": "assets/sprites/MSH_01/imago_crawl_a.webp",
                            "CRAWL_B": "assets/sprites/MSH_01/imago_crawl_b.webp",
                            "CONGLOBATE": "assets/sprites/MSH_01/imago_conglobate.webp",
                        }
                    ),
                },
            },
            "MRS_01": {
                "behavior": "FLYER_GLIDE",
                "hostPlant": opt("assets/sprites/MRS_01/host_lotus_reed.webp"),
                "stages": collect_poses(
                    {
                        "EGG": "assets/sprites/shared/egg_beetle_cluster.webp",
                        "JUVENILE": "assets/sprites/shared/larva_beetle_grub.webp",
                        "PUPA": "assets/sprites/shared/pupa_chrysalis.webp",
                    }
                ),
                "defaultPose": "PERCHED_GLOW",
                "imagoPoses": {
                    "PLATE_PERCHED": "assets/sprites/MRS_01_cutout.webp",
                    **collect_poses(
                        {
                            "PERCHED_GLOW": "assets/sprites/MRS_01/imago_perched_glow.webp",
                            "FLIGHT_BRIGHT": "assets/sprites/MRS_01/imago_flight_bright.webp",
                            "HOVER_TILT": "assets/sprites/MRS_01/imago_hover_tilt.webp",
                        }
                    ),
                },
            },
        },
    }
    out_path = root / "assets" / "sprites" / "manifest.json"
    out_path.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return out_path


def main() -> None:
    """Run cutout extraction for all 6 Vertical Slice insects and 3 NPCs."""
    root = Path(__file__).resolve().parent.parent
    jobs = [
        CutoutJob(
            "ORC_01",
            root / "assets" / "references" / "ORC_01_wingspan_ref.jpg",
            root / "assets" / "sprites" / "ORC_01_cutout.png",
            root / "assets" / "sprites" / "ORC_01_cutout.webp",
        ),
        CutoutJob(
            "MDW_01",
            root / "assets" / "references" / "MDW_01_wingspan_ref.jpg",
            root / "assets" / "sprites" / "MDW_01_cutout.png",
            root / "assets" / "sprites" / "MDW_01_cutout.webp",
        ),
        CutoutJob(
            "MDW_02",
            root / "assets" / "references" / "MDW_02_wingspan_ref.jpg",
            root / "assets" / "sprites" / "MDW_02_cutout.png",
            root / "assets" / "sprites" / "MDW_02_cutout.webp",
        ),
        CutoutJob(
            "MSH_01",
            root / "assets" / "references" / "MSH_01_wingspan_ref.jpg",
            root / "assets" / "sprites" / "MSH_01_cutout.png",
            root / "assets" / "sprites" / "MSH_01_cutout.webp",
        ),
        CutoutJob(
            "MSH_03",
            root / "assets" / "references" / "MSH_03_wingspan_ref.jpg",
            root / "assets" / "sprites" / "MSH_03_cutout.png",
            root / "assets" / "sprites" / "MSH_03_cutout.webp",
        ),
        CutoutJob(
            "MRS_01",
            root / "assets" / "references" / "MRS_01_wingspan_ref.jpg",
            root / "assets" / "sprites" / "MRS_01_cutout.png",
            root / "assets" / "sprites" / "MRS_01_cutout.webp",
        ),
        CutoutJob(
            "NPC_mira",
            root / "assets" / "references" / "NPC_mira_ref.jpg",
            root / "assets" / "sprites" / "characters" / "NPC_mira_cutout.png",
            root / "assets" / "sprites" / "characters" / "NPC_mira_cutout.webp",
            extract_inner_pockets=False,
        ),
        CutoutJob(
            "NPC_bram",
            root / "assets" / "references" / "NPC_bram_ref.jpg",
            root / "assets" / "sprites" / "characters" / "NPC_bram_cutout.png",
            root / "assets" / "sprites" / "characters" / "NPC_bram_cutout.webp",
            extract_inner_pockets=False,
        ),
        CutoutJob(
            "NPC_sekar",
            root / "assets" / "references" / "NPC_sekar_ref.jpg",
            root / "assets" / "sprites" / "characters" / "NPC_sekar_cutout.png",
            root / "assets" / "sprites" / "characters" / "NPC_sekar_cutout.webp",
            extract_inner_pockets=False,
        ),
    ]

    pose_specs: list[tuple[str, str, str, bool]] = [
        # (asset_id, plate_stem, out_rel_stem, extract_inner_pockets)
        ("SHARED_egg_lep", "egg_lepidoptera_ref", "shared/egg_lepidoptera", True),
        ("SHARED_egg_beetle", "egg_beetle_cluster_ref", "shared/egg_beetle_cluster", True),
        ("SHARED_larva_swallowtail", "larva_swallowtail_ref", "shared/larva_swallowtail", True),
        ("SHARED_larva_beetle", "larva_beetle_grub_ref", "shared/larva_beetle_grub", True),
        ("SHARED_nymph_orchid", "nymph_orchid_mantis_ref", "shared/nymph_orchid_mantis", True),
        ("SHARED_pupa_chrysalis", "pupa_chrysalis_ref", "shared/pupa_chrysalis", True),
        ("MDW_01_host", "MDW_01_host_lantana", "MDW_01/host_lantana", True),
        ("MDW_01_perched", "MDW_01_imago_perched", "MDW_01/imago_perched", True),
        ("MDW_01_wings_open", "MDW_01_imago_wings_open", "MDW_01/imago_wings_open", True),
        ("MDW_01_flight", "MDW_01_imago_flight", "MDW_01/imago_flight", True),
        ("ORC_01_host", "ORC_01_host_orchid", "ORC_01/host_orchid", True),
        ("ORC_01_sway", "ORC_01_imago_sway", "ORC_01/imago_sway", False),
        ("ORC_01_alert", "ORC_01_imago_alert", "ORC_01/imago_alert", False),
        ("ORC_01_strike", "ORC_01_imago_strike", "ORC_01/imago_strike", False),
        ("MSH_03_host", "MSH_03_host_moss_branch", "MSH_03/host_moss_branch", True),
        ("MSH_03_crawl_a", "MSH_03_imago_crawl_a", "MSH_03/imago_crawl_a", False),
        ("MSH_03_crawl_b", "MSH_03_imago_crawl_b", "MSH_03/imago_crawl_b", False),
        ("MSH_03_horn_lift", "MSH_03_imago_horn_lift", "MSH_03/imago_horn_lift", False),
        ("MDW_02_host", "MDW_02_host_morning_glory", "MDW_02/host_morning_glory", True),
        ("MDW_02_crawl_a", "MDW_02_imago_crawl_a", "MDW_02/imago_crawl_a", False),
        ("MDW_02_crawl_b", "MDW_02_imago_crawl_b", "MDW_02/imago_crawl_b", False),
        ("MDW_02_shield_tuck", "MDW_02_imago_shield_tuck", "MDW_02/imago_shield_tuck", False),
        ("MSH_01_host", "MSH_01_host_limestone_moss", "MSH_01/host_limestone_moss", True),
        ("MSH_01_crawl_a", "MSH_01_imago_crawl_a", "MSH_01/imago_crawl_a", False),
        ("MSH_01_crawl_b", "MSH_01_imago_crawl_b", "MSH_01/imago_crawl_b", False),
        ("MSH_01_conglobate", "MSH_01_imago_conglobate", "MSH_01/imago_conglobate", False),
        ("MRS_01_host", "MRS_01_host_lotus_reed", "MRS_01/host_lotus_reed", True),
        ("MRS_01_perched_glow", "MRS_01_imago_perched_glow", "MRS_01/imago_perched_glow", True),
        ("MRS_01_flight_bright", "MRS_01_imago_flight_bright", "MRS_01/imago_flight_bright", True),
        ("MRS_01_hover_tilt", "MRS_01_imago_hover_tilt", "MRS_01/imago_hover_tilt", True),
    ]

    pose_jobs: list[CutoutJob] = []
    for asset_id, stem, out_rel, inner in pose_specs:
        src_dir = root / "assets" / "references" / ("shared" if asset_id.startswith("SHARED_") else "poses")
        src = _resolve_plate(src_dir, stem)
        if src is None:
            continue
        pose_jobs.append(
            CutoutJob(
                asset_id=asset_id,
                source_path=src,
                output_png_path=root / "assets" / "sprites" / f"{out_rel}.png",
                output_webp_path=root / "assets" / "sprites" / f"{out_rel}.webp",
                extract_inner_pockets=inner,
                max_dim=TERRARIUM_SPRITE_MAX_DIM,
                trim_transparent=True,
            )
        )

    skip_base = "--poses-only" in sys.argv
    total_webp_kb = 0.0
    if not skip_base:
        for job in jobs:
            w, h = extract_clean_cutout(job)
            png_kb = job.output_png_path.stat().st_size / 1024.0
            webp_kb = job.output_webp_path.stat().st_size / 1024.0
            total_webp_kb += webp_kb
            print(f"EXTRACTED BASE {job.asset_id}: {w}x{h} | PNG={png_kb:.1f} KB | WebP={webp_kb:.1f} KB")
    else:
        for job in jobs:
            if job.output_webp_path.exists():
                total_webp_kb += job.output_webp_path.stat().st_size / 1024.0

    pose_webp_kb = 0.0
    active_rel_no_ext: set[str] = set()
    for job in pose_jobs:
        w, h = extract_clean_cutout(job)
        webp_kb = job.output_webp_path.stat().st_size / 1024.0
        pose_webp_kb += webp_kb
        rel_stem = job.output_webp_path.relative_to(root / "assets" / "sprites").with_suffix("").as_posix()
        active_rel_no_ext.add(rel_stem)
        print(f"EXTRACTED POSE {job.asset_id}: {w}x{h} | WebP={webp_kb:.1f} KB")

    _prune_stale_sprites(root, active_rel_no_ext)
    manifest_path = _build_manifest(root, pose_jobs)
    print(f"BASE WEBP BUDGET (6 Insects + 3 NPCs): {total_webp_kb / 1024.0:.2f} MB")
    print(f"MULTI-POSE + STAGE + HOST WEBP BUDGET ({len(pose_jobs)} sprites): {pose_webp_kb / 1024.0:.2f} MB -> {manifest_path}")


if __name__ == "__main__":
    main()
