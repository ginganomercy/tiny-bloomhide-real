"""Convert Sprint 11 generated Wingspan JPGs in artifact dir into clean transparent WebPs (<640px max)."""

from __future__ import annotations

from collections import deque
from pathlib import Path
from PIL import Image

ARTIFACT_DIR = Path(r"C:\Users\RAFLY A.R\.gemini\antigravity\brain\c656e293-e24d-472e-b1d3-1d4147530044")
REPO_ROOT = Path(__file__).resolve().parents[1]

SPECIES_PATTERNS = {
    "MDW_03": ("mdw03_carpenter_bee_raw_*.jpg", "imago_perched.webp"),
    "MSH_02": ("msh02_stag_beetle_raw_*.jpg", "imago_step_a.webp"),
    "ORC_02": ("orc02_oakleaf_butterfly_raw_*.jpg", "imago_perched.webp"),
    "MRS_02": ("mrs02_damselfly_raw_*.jpg", "imago_perched.webp"),
    "AMB_01": ("amb01_jewel_beetle_raw_*.jpg", "imago_step_a.webp"),
    "AMB_02": ("amb02_stick_insect_raw_*.jpg", "imago_sway.webp"),
}


def remove_white_bg_floodfill(img: Image.Image, luma_thresh: int = 238, sat_thresh: int = 26) -> Image.Image:
    rgba = img.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()

    def is_bg(r: int, g: int, b: int) -> bool:
        hi = max(r, g, b)
        lo = min(r, g, b)
        luma = (r * 299 + g * 587 + b * 114) // 1000
        return luma >= luma_thresh and (hi - lo) <= sat_thresh

    visited = bytearray(w * h)
    q: deque[tuple[int, int]] = deque()

    for x in range(w):
        for y in (0, h - 1):
            r, g, b, _ = px[x, y]
            if is_bg(r, g, b):
                visited[y * w + x] = 1
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if not visited[y * w + x]:
                r, g, b, _ = px[x, y]
                if is_bg(r, g, b):
                    visited[y * w + x] = 1
                    q.append((x, y))

    while q:
        cx, cy = q.popleft()
        px[cx, cy] = (255, 255, 255, 0)
        for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
            if 0 <= nx < w and 0 <= ny < h:
                idx = ny * w + nx
                if not visited[idx]:
                    r, g, b, _ = px[nx, ny]
                    if is_bg(r, g, b):
                        visited[idx] = 1
                        q.append((nx, ny))

    # Feather immediate alpha border slightly to avoid white halo
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            adj_clear = any(px[x + dx, y + dy][3] == 0 for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)))
            luma = (r * 299 + g * 587 + b * 114) // 1000
            if adj_clear and luma > 210:
                px[x, y] = (r, g, b, max(35, int((255 - luma) * 3.5)))

    bbox = rgba.getbbox()
    if bbox:
        pad = 12
        x0 = max(0, bbox[0] - pad)
        y0 = max(0, bbox[1] - pad)
        x1 = min(w, bbox[2] + pad)
        y1 = min(h, bbox[3] + pad)
        rgba = rgba.crop((x0, y0, x1, y1))

    cw, ch = rgba.size
    max_dim = max(cw, ch)
    if max_dim > 640:
        scale = 640.0 / float(max_dim)
        rgba = rgba.resize((max(1, int(cw * scale)), max(1, int(ch * scale))), Image.Resampling.LANCZOS)
    return rgba


def main() -> None:
    total_bytes = 0
    for sp_id, (pat, pose_name) in SPECIES_PATTERNS.items():
        matches = sorted(ARTIFACT_DIR.glob(pat))
        if not matches:
            raise FileNotFoundError(f"Missing generated illustration for {sp_id} matching {pat}")
        src_img = Image.open(matches[-1])
        clean = remove_white_bg_floodfill(src_img)

        sp_dir = REPO_ROOT / "assets" / "sprites" / sp_id
        sp_dir.mkdir(parents=True, exist_ok=True)
        pose_out = sp_dir / pose_name
        cutout_out = REPO_ROOT / "assets" / "sprites" / f"{sp_id}_cutout.webp"
        clean.save(pose_out, "WEBP", quality=86, method=6)
        clean.save(cutout_out, "WEBP", quality=86, method=6)
        sz = pose_out.stat().st_size
        total_bytes += sz
        print(f"CUTOUT_OK {sp_id}: {clean.size[0]}x{clean.size[1]} -> {pose_name} ({sz} bytes)")

    print(f"ALL_6_SPRINT11_CUTOUTS_OK total_new_pose_bytes={total_bytes}")


if __name__ == "__main__":
    main()
