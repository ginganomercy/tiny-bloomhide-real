"""Convert clean isolated Wingspan illustrations into transparent WebP sprites + step poses.

Uses scipy.ndimage.label on border-connected background pixels against the uniform
cream #FAF4E4 paper backdrop so interior bright highlights stay 100% opaque, then
synthesizes alternating leg-stride variants (`imago_step_b.webp`) for crawlers.
"""

from __future__ import annotations

import json
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage as ndi

from synthesize_stage_and_pose_assets import WarpBone, _warp_skeleton_numpy

ARTIFACT_DIR = Path(r"C:\Users\RAFLY A.R\.gemini\antigravity\brain\c656e293-e24d-472e-b1d3-1d4147530044")
MAX_DIM_PX = 640
PAD_PX = 10


def _cutout_scipy_floodfill(src_path: Path, scrub_baseline: bool = False, dist_thresh: float = 34.0) -> Image.Image:
    """Remove exterior cream paper connected to borders while preserving opaque body."""
    rgb = np.asarray(Image.open(src_path).convert("RGB"), dtype=np.float32).copy()
    h, w, _ = rgb.shape

    corners = np.concatenate(
        [rgb[:12, :12], rgb[:12, -12:], rgb[-12:, :12], rgb[-12:, -12:]],
        axis=0,
    ).reshape(-1, 3)
    paper = np.median(corners, axis=0)

    if scrub_baseline:
        # Erase 1-6px thin horizontal baseline ink BEFORE floodfill so gaps between legs open cleanly
        dist0 = np.linalg.norm(rgb - paper[None, None, :], axis=2)
        luma0 = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
        non_paper = ~((dist0 < dist_thresh) & (luma0 > 190.0))
        y_lo = int(h * 0.56)
        for x in range(w):
            for y in range(y_lo, h - 5):
                if non_paper[y, x] and (not non_paper[max(0, y - 5), x]) and (not non_paper[min(h - 1, y + 5), x]):
                    yt, yb = y, y
                    while yt > 0 and non_paper[yt - 1, x]:
                        yt -= 1
                    while yb < h - 1 and non_paper[yb + 1, x]:
                        yb += 1
                    if (yb - yt + 1) <= 6:
                        rgb[yt : yb + 1, x] = paper

    dist = np.linalg.norm(rgb - paper[None, None, :], axis=2)
    luma = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]

    # Candidate paper pixels connected to image borders
    cand = (dist < dist_thresh) & (luma > 190.0)
    labeled, _ = ndi.label(cand)
    corner_ids = {
        int(labeled[0, 0]),
        int(labeled[0, w - 1]),
        int(labeled[h - 1, 0]),
        int(labeled[h - 1, w - 1]),
    } - {0}
    if not corner_ids:
        raise RuntimeError(f"Background flood-fill found no corner region on {src_path}")

    exterior = np.isin(labeled, list(corner_ids))
    # Anti-aliased alpha matte + slight de-cream fringe cleanup
    alpha = np.where(exterior, 0, 255).astype(np.uint8)
    alpha_soft = np.asarray(
        Image.fromarray(alpha, mode="L").filter(ImageFilter.GaussianBlur(0.55)),
        dtype=np.uint8,
    ).copy()
    alpha_soft[exterior] = 0

    rgba = np.dstack([rgb.astype(np.uint8), alpha_soft])
    return Image.fromarray(rgba, mode="RGBA")


def _crop_and_fit(rgba: Image.Image, max_dim: int = MAX_DIM_PX, pad: int = PAD_PX) -> Image.Image:
    """Trim transparent margins cleanly and scale so longest edge <= max_dim."""
    arr = np.asarray(rgba)
    ys, xs = np.where(arr[:, :, 3] > 16)
    if len(xs) == 0:
        return rgba
    x0, x1 = int(xs.min()), int(xs.max()) + 1
    y0, y1 = int(ys.min()), int(ys.max()) + 1
    cropped = rgba.crop((x0, y0, x1, y1))

    cw, ch = cropped.size
    inner_max = max(1, max_dim - pad * 2)
    scale = min(1.0, inner_max / float(max(cw, ch)))
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))
    resized = cropped.resize((nw, nh), Image.Resampling.LANCZOS)

    out = Image.new("RGBA", (nw + pad * 2, nh + pad * 2), (0, 0, 0, 0))
    out.alpha_composite(resized, (pad, pad))
    return out


def _scrub_horizontal_baseline(rgba: Image.Image) -> Image.Image:
    """Remove thin 1-5px isolated horizontal baseline strokes near the bottom edge without touching legs."""
    arr = np.asarray(rgba, dtype=np.uint8).copy()
    h, w, _ = arr.shape
    y_start = int(h * 0.52)
    alpha = arr[:, :, 3]
    for x in range(w):
        for y in range(y_start, h - 3):
            if alpha[y, x] > 16 and alpha[max(0, y - 4), x] <= 16 and alpha[min(h - 1, y + 4), x] <= 16:
                # Check thickness of vertical opaque streak at x around y
                y_top = y
                while y_top > 0 and alpha[y_top - 1, x] > 16:
                    y_top -= 1
                y_bot = y
                while y_bot < h - 1 and alpha[y_bot + 1, x] > 16:
                    y_bot += 1
                if (y_bot - y_top + 1) <= 5:
                    arr[y_top : y_bot + 1, x, 3] = 0
    return Image.fromarray(arr, mode="RGBA")


def _save_webp(rgba: Image.Image, out_path: Path) -> None:
    out_path.parent.mkdir(parents=True, exist_ok=True)
    rgba.save(out_path, format="WEBP", quality=92, method=6)


def main() -> None:
    root = Path(__file__).resolve().parent.parent
    sprites_dir = root / "assets" / "sprites"

    sources = {
        "MSH_03": ARTIFACT_DIR / "trypoxylus_dichotomus_raw_clean_final_1795851314014.jpg",
        "MDW_02": ARTIFACT_DIR / "charidotella_sexpunctata_raw_clean_v2_1795851283554.jpg",
        "MSH_01": ARTIFACT_DIR / "msh_01_raw_clean_1795851275714.jpg",
        "MRS_01_FLIGHT": ARTIFACT_DIR / "pteroptyx_malaccae_flight_clean_v2_1795851292718.jpg",
    }

    crawler_bones: dict[str, list[WarpBone]] = {
        "MSH_03": [
            WarpBone(pivot_x=0.28, pivot_y=0.66, target_x=0.18, target_y=0.80, radius=0.14, angle_deg=11.0, shift_x=-0.015),
            WarpBone(pivot_x=0.56, pivot_y=0.65, target_x=0.65, target_y=0.86, radius=0.15, angle_deg=-10.0, shift_x=0.014),
            WarpBone(pivot_x=0.80, pivot_y=0.64, target_x=0.90, target_y=0.82, radius=0.14, angle_deg=9.0, shift_x=-0.012),
        ],
        "MDW_02": [
            WarpBone(pivot_x=0.30, pivot_y=0.72, target_x=0.25, target_y=0.88, radius=0.12, angle_deg=12.0, shift_x=-0.014),
            WarpBone(pivot_x=0.52, pivot_y=0.72, target_x=0.52, target_y=0.90, radius=0.12, angle_deg=-11.0, shift_x=0.014),
            WarpBone(pivot_x=0.73, pivot_y=0.72, target_x=0.76, target_y=0.88, radius=0.12, angle_deg=10.0, shift_x=-0.012),
        ],
        "MSH_01": [
            WarpBone(pivot_x=0.34, pivot_y=0.74, target_x=0.31, target_y=0.88, radius=0.11, angle_deg=10.0, shift_x=-0.012),
            WarpBone(pivot_x=0.54, pivot_y=0.74, target_x=0.52, target_y=0.88, radius=0.11, angle_deg=-10.0, shift_x=0.012),
            WarpBone(pivot_x=0.74, pivot_y=0.72, target_x=0.78, target_y=0.86, radius=0.11, angle_deg=9.0, shift_x=-0.010),
        ],
    }

    for sp_id in ("MSH_03", "MDW_02", "MSH_01"):
        base_rgba = _crop_and_fit(_cutout_scipy_floodfill(sources[sp_id]))
        arr = np.asarray(base_rgba)
        opaque_pct = float((arr[:, :, 3] > 20).mean())
        assert opaque_pct < 0.72, f"{sp_id} still has opaque box ({opaque_pct:.2f})"
        _save_webp(base_rgba, sprites_dir / f"{sp_id}_cutout.webp")
        _save_webp(base_rgba, sprites_dir / sp_id / "imago_step_a.webp")
        step_b = _crop_and_fit(_warp_skeleton_numpy(base_rgba, bones=crawler_bones[sp_id]))
        _save_webp(step_b, sprites_dir / sp_id / "imago_step_b.webp")
        print(f"{sp_id}: {base_rgba.size}, opaque={opaque_pct:.2f}")

    mrs_flight = _crop_and_fit(_cutout_scipy_floodfill(sources["MRS_01_FLIGHT"]))
    mrs_pct = float((np.asarray(mrs_flight)[:, :, 3] > 20).mean())
    assert mrs_pct < 0.65, f"MRS_01 flight still has opaque box ({mrs_pct:.2f})"
    _save_webp(mrs_flight, sprites_dir / "MRS_01" / "imago_flight_glow.webp")
    mrs_perched_path = sprites_dir / "MRS_01" / "imago_perched_glow.webp"
    if mrs_perched_path.exists():
        mrs_perched = Image.open(mrs_perched_path).convert("RGBA")
        _save_webp(mrs_perched, sprites_dir / "MRS_01_cutout.webp")
    print(f"MRS_01 flight: {mrs_flight.size}, opaque={mrs_pct:.2f}")

    manifest_path = sprites_dir / "manifest.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    sp = manifest["speciesSprites"]

    for sp_id in ("MSH_03", "MDW_02", "MSH_01"):
        sp[sp_id]["defaultPose"] = "STEP_A"
        sp[sp_id]["imagoPoses"] = {
            "STEP_A": f"assets/sprites/{sp_id}/imago_step_a.webp",
            "STEP_B": f"assets/sprites/{sp_id}/imago_step_b.webp",
        }

    sp["MRS_01"]["defaultPose"] = "PERCHED_GLOW"
    sp["MRS_01"]["imagoPoses"] = {
        "PERCHED_GLOW": "assets/sprites/MRS_01/imago_perched_glow.webp",
        "FLIGHT_GLOW": "assets/sprites/MRS_01/imago_flight_glow.webp",
    }

    # Cut out shared Wingspan juvenile & pupa lifecycle stage illustrations
    stage_sources = {
        "stage_caterpillar": (ARTIFACT_DIR / "papilio_polytes_caterpillar_1795862654819.jpg", True),
        "stage_mantis_nymph": (ARTIFACT_DIR / "orchid_mantis_young_nymph_v2_1795862692667.jpg", False),
        "stage_beetle_grub": (ARTIFACT_DIR / "scarab_grub_botanical_1795862656753.jpg", False),
        "stage_isopod_baby": (ARTIFACT_DIR / "juvenile_rubber_ducky_isopod_1795862658956.jpg", True),
        "stage_chrysalis": (ARTIFACT_DIR / "swallowtail_chrysalis_1795862662267.jpg", False),
    }
    for stage_key, (src_file, scrub_line) in stage_sources.items():
        thresh = 18.0 if stage_key == "stage_isopod_baby" else 34.0
        st_rgba = _cutout_scipy_floodfill(src_file, scrub_baseline=scrub_line, dist_thresh=thresh)
        st_fitted = _crop_and_fit(st_rgba)
        out_rel = f"assets/sprites/shared/{stage_key}.webp"
        _save_webp(st_fitted, root / out_rel)
        manifest["sharedStages"][stage_key] = out_rel
        print(f"{stage_key}: {st_fitted.size}, opaque={float((np.asarray(st_fitted)[:,:,3]>20).mean()):.2f}")

    sp["MDW_01"]["stages"] = {
        "EGG": "assets/sprites/shared/egg_lepidoptera.webp",
        "JUVENILE": "assets/sprites/shared/stage_caterpillar.webp",
        "PUPA": "assets/sprites/shared/stage_chrysalis.webp",
    }
    sp["ORC_01"]["stages"] = {
        "EGG": "assets/sprites/shared/egg_lepidoptera.webp",
        "JUVENILE": "assets/sprites/shared/stage_mantis_nymph.webp",
    }
    sp["MSH_01"]["stages"] = {
        "EGG": "assets/sprites/shared/egg_beetle_cluster.webp",
        "JUVENILE": "assets/sprites/shared/stage_isopod_baby.webp",
    }
    for beetle_id in ("MSH_03", "MDW_02", "MRS_01"):
        sp[beetle_id]["stages"] = {
            "EGG": "assets/sprites/shared/egg_beetle_cluster.webp",
            "JUVENILE": "assets/sprites/shared/stage_beetle_grub.webp",
            "PUPA": "assets/sprites/shared/stage_chrysalis.webp",
        }

    unique_rels: set[str] = set(manifest["sharedStages"].values())
    for entry in sp.values():
        if entry.get("hostPlant"):
            unique_rels.add(entry["hostPlant"])
        for pose_rel in entry["imagoPoses"].values():
            unique_rels.add(pose_rel)
        for st_rel in entry.get("stages", {}).values():
            unique_rels.add(st_rel)

    total_bytes = sum((root / rel).stat().st_size for rel in unique_rels if (root / rel).exists())
    manifest["totalPoseWebpBytes"] = total_bytes
    manifest_path.write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    print(f"Updated manifest.json (totalPoseWebpBytes={total_bytes})")


if __name__ == "__main__":
    main()
