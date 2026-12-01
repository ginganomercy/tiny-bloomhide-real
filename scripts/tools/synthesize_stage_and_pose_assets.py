"""Synthesize clean skeleton-warped multi-pose plates strictly from already-isolated plates.

Never attempts destructive inpainting over overlapping backgrounds or procedural
stick-figure drawings. Only processes clean isolated Wingspan reference plates on
uniform #FAF4E4 cream parchment paper:
- MDW_01_imago_flight (from isolated MDW_01_imago_perched.jpg)
- ORC_01_imago_alert & ORC_01_imago_strike (from isolated ORC_01_imago_sway.jpg)
- MRS_01_imago_perched_glow (hairline cleanup on isolated MRS_01_imago_perched_glow.jpg)
"""

from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

PARCHMENT_RGB: tuple[int, int, int] = (250, 244, 228)
PLATE_SIZE_PX: int = 1024


@dataclass(frozen=True)
class WarpBone:
    """Continuous 2D inverse-mapping bone deformation descriptor in normalized [0..1] space."""

    pivot_x: float
    pivot_y: float
    target_x: float
    target_y: float
    radius: float
    angle_deg: float
    shift_x: float = 0.0
    shift_y: float = 0.0
    scale: float = 1.0
    rigid_socket: bool = False


def _paste_rgba_centered(rgba: Image.Image, target_size: int = PLATE_SIZE_PX, fill_ratio: float = 0.80) -> Image.Image:
    """Trim transparent margins cleanly and center onto uniform #FAF4E4 parchment."""
    bbox = rgba.getbbox()
    if bbox is None:
        return Image.new("RGB", (target_size, target_size), PARCHMENT_RGB)
    cropped = rgba.crop(bbox)
    cw, ch = cropped.size
    scale = (target_size * fill_ratio) / max(1, cw, ch)
    nw, nh = max(1, int(round(cw * scale))), max(1, int(round(ch * scale)))
    resized = cropped.resize((nw, nh), Image.Resampling.LANCZOS)

    canvas = Image.new("RGBA", (target_size, target_size), (*PARCHMENT_RGB, 255))
    ox = (target_size - nw) // 2
    oy = (target_size - nh) // 2
    canvas.alpha_composite(resized, (ox, oy))
    return canvas.convert("RGB")


def _smoothstep(e0: float, e1: float, x: np.ndarray) -> np.ndarray:
    """Standard GLSL smoothstep curve for weighted mesh skinning."""
    t = np.clip((x - e0) / max(1e-6, e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def _warp_skeleton_numpy(rgba: Image.Image, bones: list[WarpBone], whole_rotate_deg: float = 0.0) -> Image.Image:
    """Continuously warp an isolated RGBA image using seamless inverse-mapped bone capsules."""
    arr = np.asarray(rgba, dtype=np.float32)
    h, w, _ = arr.shape
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = xx / float(w)
    v = yy / float(h)

    src_u = u.copy()
    src_v = v.copy()

    for bone in bones:
        sx = bone.target_x - bone.pivot_x
        sy = bone.target_y - bone.pivot_y
        seg_sq = max(sx * sx + sy * sy, 1e-5)

        du = u - bone.pivot_x
        dv = v - bone.pivot_y
        proj = np.clip((du * sx + dv * sy) / seg_sq, 0.0, 1.0)
        cu = bone.pivot_x + sx * proj
        cv = bone.pivot_y + sy * proj
        dist_axis = np.hypot(u - cu, v - cv)

        w_rad = 1.0 - _smoothstep(bone.radius * 0.12 if bone.rigid_socket else 0.0, bone.radius, dist_axis)
        w_sock = np.ones_like(proj) if bone.rigid_socket else _smoothstep(0.0, 0.22, proj)
        weight = w_rad * w_sock

        if np.any(weight > 1e-4):
            rad = -np.deg2rad(bone.angle_deg) * weight
            cs = np.cos(rad)
            sn = np.sin(rad)

            su_rel = src_u - bone.pivot_x - bone.shift_x * weight
            sv_rel = src_v - bone.pivot_y - bone.shift_y * weight
            inv_scale = 1.0 / np.clip(1.0 + (bone.scale - 1.0) * weight, 0.5, 1.8)
            su_rel *= inv_scale
            sv_rel *= inv_scale

            src_u = bone.pivot_x + su_rel * cs - sv_rel * sn
            src_v = bone.pivot_y + su_rel * sn + sv_rel * cs

    fx = np.clip(src_u * w, 0.0, w - 1.001)
    fy = np.clip(src_v * h, 0.0, h - 1.001)
    x0 = np.floor(fx).astype(np.int32)
    y0 = np.floor(fy).astype(np.int32)
    x1 = np.minimum(x0 + 1, w - 1)
    y1 = np.minimum(y0 + 1, h - 1)
    wx = (fx - x0)[:, :, None]
    wy = (fy - y0)[:, :, None]

    out = (
        arr[y0, x0] * (1.0 - wx) * (1.0 - wy)
        + arr[y0, x1] * wx * (1.0 - wy)
        + arr[y1, x0] * (1.0 - wx) * wy
        + arr[y1, x1] * wx * wy
    )
    out_img = Image.fromarray(out.clip(0, 255).astype(np.uint8), mode="RGBA")
    if abs(whole_rotate_deg) > 1e-2:
        out_img = out_img.rotate(whole_rotate_deg, resample=Image.Resampling.BICUBIC, expand=True)
    return out_img


def _quick_cut_parchment(src_path: Path) -> Image.Image:
    """Key out uniform #FAF4E4 cream background from an isolated plate."""
    rgb = np.asarray(Image.open(src_path).convert("RGB"), dtype=np.float32)
    paper = np.median(rgb[:24, :24].reshape(-1, 3), axis=0)
    dist = np.linalg.norm(rgb - paper[None, None, :], axis=2)
    luma = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
    is_bg = (dist < 24.0) & (luma > 218.0)
    alpha = np.where(is_bg, 0.0, 255.0).astype(np.uint8)
    alpha_img = Image.fromarray(alpha, mode="L").filter(ImageFilter.GaussianBlur(0.8))
    return Image.fromarray(np.dstack([rgb.astype(np.uint8), np.asarray(alpha_img, dtype=np.uint8)]), mode="RGBA")


def _clean_firefly_hairline(src_path: Path, out_path: Path) -> None:
    """Remove faint diagonal pencil hairline below firefly legs cleanly."""
    rgb = np.asarray(Image.open(src_path).convert("RGB"), dtype=np.float32)
    h, w, _ = rgb.shape
    luma = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
    chroma = np.max(rgb, axis=2) - np.min(rgb, axis=2)
    yy, xx = np.mgrid[0:h, 0:w]
    hairline = (yy > int(0.53 * h)) & (yy < int(0.79 * h)) & (luma > 172.0) & (chroma < 18.0)
    rgb[hairline] = np.array(PARCHMENT_RGB, dtype=np.float32)
    Image.fromarray(rgb.clip(0, 255).astype(np.uint8), mode="RGB").save(out_path)


def _generate_swallowtail_poses(perched_plate: Path, poses_dir: Path) -> None:
    """Clean perched swallowtail and warp an ascending dynamic mid-flight pose."""
    rgba = _quick_cut_parchment(perched_plate)
    arr = np.asarray(rgba, dtype=np.uint8).copy()
    h, w, _ = arr.shape
    arr[: int(0.32 * h), : int(0.26 * w), 3] = 0
    clean_perched = Image.fromarray(arr, mode="RGBA")
    _paste_rgba_centered(clean_perched, fill_ratio=0.80).save(poses_dir / "MDW_01_imago_perched.png")

    flight = _warp_skeleton_numpy(
        clean_perched,
        bones=[
            WarpBone(pivot_x=0.42, pivot_y=0.49, target_x=0.35, target_y=0.66, radius=0.19, angle_deg=38.0, scale=0.90),
            WarpBone(pivot_x=0.45, pivot_y=0.43, target_x=0.58, target_y=0.18, radius=0.34, angle_deg=-10.0, scale=1.05),
            WarpBone(pivot_x=0.50, pivot_y=0.52, target_x=0.76, target_y=0.58, radius=0.28, angle_deg=-7.0),
        ],
        whole_rotate_deg=-22.0,
    )
    _paste_rgba_centered(flight, fill_ratio=0.78).save(poses_dir / "MDW_01_imago_flight.png")


def _generate_orchid_mantis_poses(sway_plate: Path, poses_dir: Path) -> None:
    """Create continuous bone-warped Orchid Mantis alert & strike poses from isolated sway plate."""
    rgba = _quick_cut_parchment(sway_plate)

    alert = _warp_skeleton_numpy(
        rgba,
        bones=[
            WarpBone(pivot_x=0.50, pivot_y=0.28, target_x=0.48, target_y=0.15, radius=0.17, angle_deg=-12.0),
            WarpBone(pivot_x=0.47, pivot_y=0.35, target_x=0.30, target_y=0.35, radius=0.20, angle_deg=15.0, shift_x=-0.015),
        ],
        whole_rotate_deg=-4.0,
    )
    _paste_rgba_centered(alert, fill_ratio=0.80).save(poses_dir / "ORC_01_imago_alert.png")

    strike = _warp_skeleton_numpy(
        rgba,
        bones=[
            WarpBone(pivot_x=0.53, pivot_y=0.50, target_x=0.49, target_y=0.26, radius=0.26, angle_deg=-7.0),
            WarpBone(pivot_x=0.48, pivot_y=0.35, target_x=0.28, target_y=0.36, radius=0.21, angle_deg=26.0, shift_x=-0.02, scale=1.06, rigid_socket=True),
            WarpBone(pivot_x=0.56, pivot_y=0.48, target_x=0.75, target_y=0.72, radius=0.25, angle_deg=-9.0),
        ],
        whole_rotate_deg=5.0,
    )
    _paste_rgba_centered(strike, fill_ratio=0.80).save(poses_dir / "ORC_01_imago_strike.png")


def main() -> None:
    """Synthesize only clean, artifact-free poses derived from isolated plates."""
    root = Path(__file__).resolve().parent.parent
    poses_dir = root / "assets" / "references" / "poses"
    poses_dir.mkdir(parents=True, exist_ok=True)

    # Purge any old rough/chopped reference files from overlapped syntheses
    stale_poses = [
        "ORC_01_host_orchid.png",
        "MSH_03_host_moss_branch.png",
        "MSH_03_imago_crawl_a.png",
        "MSH_03_imago_crawl_b.png",
        "MSH_03_imago_horn_lift.png",
        "MDW_02_host_morning_glory.png",
        "MDW_02_imago_crawl_a.png",
        "MDW_02_imago_crawl_b.png",
        "MDW_02_imago_shield_tuck.png",
        "MSH_01_host_limestone_moss.png",
        "MSH_01_imago_crawl_a.png",
        "MSH_01_imago_crawl_b.png",
        "MSH_01_imago_conglobate.png",
        "MRS_01_host_lotus_reed.png",
        "MRS_01_imago_flight_bright.png",
        "MRS_01_imago_hover_tilt.png",
    ]
    for name in stale_poses:
        p = poses_dir / name
        if p.exists():
            p.unlink()

    shared_dir = root / "assets" / "references" / "shared"
    for sdf_name in [
        "larva_swallowtail_ref.png",
        "larva_beetle_grub_ref.png",
        "nymph_orchid_mantis_ref.png",
        "pupa_chrysalis_ref.png",
    ]:
        sp = shared_dir / sdf_name
        if sp.exists():
            sp.unlink()

    ff_perched = poses_dir / "MRS_01_imago_perched_glow.jpg"
    if ff_perched.exists():
        _clean_firefly_hairline(ff_perched, poses_dir / "MRS_01_imago_perched_glow.png")

    mdw01_perched = poses_dir / "MDW_01_imago_perched.jpg"
    if mdw01_perched.exists():
        _generate_swallowtail_poses(mdw01_perched, poses_dir)

    orc_sway = poses_dir / "ORC_01_imago_sway.jpg"
    if orc_sway.exists():
        _generate_orchid_mantis_poses(orc_sway, poses_dir)

    print(f"Clean isolated poses built in: {poses_dir}")


if __name__ == "__main__":
    main()
