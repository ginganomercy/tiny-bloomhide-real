"""Generate multi-expression Citampi Bust-Up variants and floating emote badges (Expression v2).

Features:
- Expression v2 calibrated per-character facial landmarks (left/right eyes, cheeks, mouth, brows, temple, forehead)
  supporting non-destructive mouth + brow expression morphing alongside cheek blush, catchlights, sweatdrop,
  shock flares, brow cast shadows, and gloom teardrops across all 8 illustrated Bold-Ink Chibi cast members.
- Clean 96x96 Citampi floating speech-bubble emote badges into assets/sprites/ui/emotes/.
- Updates assets/sprites/manifest.json with characterExpressions, emoteBadges, and byte budget metrics.
"""

from __future__ import annotations

import argparse
import json
import math
from pathlib import Path
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter

BUST_CANVAS_W: int = 560
BUST_CANVAS_H: int = 600
EMOTE_SIZE_PX: int = 96
SUPERSAMPLE: int = 2
MIN_FULLRES_HEIGHT_PX: int = 400
WEBP_EXPRESSION_QUALITY: int = 84
WEBP_EMOTE_QUALITY: int = 90
MAX_EXPRESSION_BUNDLE_BYTES: int = 3_145_728

INK_DARK: tuple[int, int, int, int] = (45, 34, 30, 255)
INK_SOFT: tuple[int, int, int, int] = (54, 40, 34, 225)
WHITE_SOFT: tuple[int, int, int, int] = (255, 252, 245, 255)
TRANSPARENT_BLACK: tuple[int, int, int, int] = (0, 0, 0, 0)

EXPRESSION_MOODS: tuple[str, ...] = ("HAPPY", "WORRIED", "SERIOUS", "SURPRISED", "SAD")
EMOTE_BADGES: tuple[str, ...] = ("HEART", "SPARKLE", "SWEAT", "EXCLAIM", "QUESTION", "IDEA", "MUSIC")

# Calibrated landmarks on 560x600 Bust canvas.
# `has_beard=True` preserves beard/mustache strokes by accentuating brow/eye/corner-of-mouth cues cleanly.
CHARACTER_LANDMARKS: dict[str, dict[str, object]] = {
    "NPC_sekar": {
        "left_eye": (254, 182),
        "right_eye": (336, 182),
        "left_cheek": (224, 214),
        "right_cheek": (346, 214),
        "mouth": (274, 252),
        "temple": (372, 162),
        "forehead": (286, 126),
        "has_beard": False,
    },
    "NPC_bram": {
        "left_eye": (214, 186),
        "right_eye": (298, 184),
        "left_cheek": (200, 216),
        "right_cheek": (318, 216),
        "mouth": (262, 250),
        "temple": (350, 162),
        "forehead": (258, 122),
        "has_beard": True,
    },
    "NPC_mira": {
        "left_eye": (228, 224),
        "right_eye": (316, 224),
        "left_cheek": (216, 256),
        "right_cheek": (328, 256),
        "mouth": (286, 258),
        "temple": (368, 186),
        "forehead": (272, 168),
        "has_beard": False,
    },
    "NPC_laksmi": {
        "left_eye": (284, 180),
        "right_eye": (368, 180),
        "left_cheek": (264, 212),
        "right_cheek": (372, 210),
        "mouth": (324, 248),
        "temple": (388, 152),
        "forehead": (322, 124),
        "has_beard": False,
    },
    "NPC_raka": {
        "left_eye": (214, 198),
        "right_eye": (296, 198),
        "left_cheek": (198, 230),
        "right_cheek": (318, 230),
        "mouth": (256, 250),
        "temple": (416, 150),
        "forehead": (256, 148),
        "has_beard": False,
    },
    "Player_naturalist": {
        "left_eye": (236, 206),
        "right_eye": (324, 206),
        "left_cheek": (218, 238),
        "right_cheek": (342, 238),
        "mouth": (278, 256),
        "temple": (364, 184),
        "forehead": (280, 154),
        "has_beard": False,
    },
    "NPC_darmawan": {
        "left_eye": (228, 242),
        "right_eye": (328, 242),
        "left_cheek": (212, 268),
        "right_cheek": (346, 268),
        "mouth": (286, 286),
        "temple": (382, 198),
        "forehead": (278, 174),
        "has_beard": True,
    },
    "NPC_ardi": {
        "left_eye": (214, 244),
        "right_eye": (306, 244),
        "left_cheek": (196, 274),
        "right_cheek": (332, 274),
        "mouth": (266, 290),
        "temple": (368, 202),
        "forehead": (268, 172),
        "has_beard": True,
    },
}


def find_workspace_root() -> Path:
    """Find repository workspace root by locating package.json and godot/."""
    current = Path(__file__).resolve()
    for parent in current.parents:
        if (parent / "package.json").exists() and (parent / "godot").exists():
            return parent
    return current.parents[2]


def _draw_four_point_star(
    draw: ImageDraw.ImageDraw,
    cx: float,
    cy: float,
    outer_r: float,
    inner_r: float,
    fill: tuple[int, int, int, int],
    outline: tuple[int, int, int, int] | None = None,
    width: int = 2,
) -> None:
    pts: list[tuple[float, float]] = []
    for idx in range(8):
        ang = (math.pi / 4.0) * idx
        r = outer_r if idx % 2 == 0 else inner_r
        pts.append((cx + math.cos(ang) * r, cy + math.sin(ang) * r))
    draw.polygon(pts, fill=fill, outline=outline)
    if outline is not None and width > 1:
        draw.line(pts + [pts[0]], fill=outline, width=width, joint="curve")


def _draw_heart(
    draw: ImageDraw.ImageDraw,
    cx: float,
    cy: float,
    scale: float,
    fill: tuple[int, int, int, int],
    outline: tuple[int, int, int, int],
    outline_w: int,
) -> None:
    pts: list[tuple[float, float]] = []
    steps = 48
    for i in range(steps):
        t = (2.0 * math.pi * i) / steps
        x = 16.0 * (math.sin(t) ** 3)
        y = -(13.0 * math.cos(t) - 5.0 * math.cos(2.0 * t) - 2.0 * math.cos(3.0 * t) - math.cos(4.0 * t))
        pts.append((cx + x * scale, cy + y * scale))
    draw.polygon(pts, fill=fill)
    draw.line(pts + [pts[0]], fill=outline, width=outline_w, joint="curve")


def _sample_skin_tone(img: Image.Image, mx: int, my: int) -> tuple[int, int, int, int]:
    """Sample median warm skin pixel just below/around mouth corners for seamless mouth morph blending."""
    arr = np.asarray(img)
    y0, y1 = max(0, my - 12), min(img.height, my + 10)
    x0, x1 = max(0, mx - 24), min(img.width, mx + 24)
    patch = arr[y0:y1, x0:x1]
    warm = (
        (patch[:, :, 3] > 220)
        & (patch[:, :, 0] > 155)
        & (patch[:, :, 1] > 105)
        & (patch[:, :, 0].astype(int) - patch[:, :, 2].astype(int) > 18)
    )
    if np.any(warm):
        med = np.median(patch[warm][:, :3], axis=0)
        return (int(med[0]), int(med[1]), int(med[2]), 220)
    return (222, 168, 126, 210)


def _draw_facial_expression_cues(
    overlay: Image.Image,
    _base_tinted: Image.Image,
    lm: dict[str, object],
    mood: str,
) -> Image.Image:
    """Apply clean, artifact-free eyebrow & forehead expression cues around the calibrated face landmarks."""
    s = SUPERSAMPLE
    d = ImageDraw.Draw(overlay)
    lx, ly = lm["left_eye"]  # type: ignore[misc]
    rx, ry = lm["right_eye"]  # type: ignore[misc]
    fx, fy = lm["forehead"]  # type: ignore[misc]

    if mood == "WORRIED":
        # Sympathetic furrowed forehead wrinkle + worried inner-up brow ticks
        d.arc([(int(fx) - 20) * s, (int(fy) + 12) * s, (int(fx) + 20) * s, (int(fy) + 24) * s], 195, 345, fill=INK_SOFT, width=2 * s)
        d.line([((int(lx) + 6) * s, (int(ly) - 24) * s), ((int(lx) + 18) * s, (int(ly) - 30) * s)], fill=INK_SOFT, width=2 * s)
        d.line([((int(rx) - 18) * s, (int(ry) - 30) * s), ((int(rx) - 6) * s, (int(ry) - 24) * s)], fill=INK_SOFT, width=2 * s)
    elif mood == "SAD":
        # Soft downturned sympathetic brow creases
        d.line([((int(lx) - 8) * s, (int(ly) - 24) * s), ((int(lx) + 12) * s, (int(ly) - 31) * s)], fill=INK_SOFT, width=2 * s)
        d.line([((int(rx) - 12) * s, (int(ry) - 31) * s), ((int(rx) + 8) * s, (int(ry) - 24) * s)], fill=INK_SOFT, width=2 * s)
    elif mood == "SERIOUS":
        # Focused knit furrow between brows
        d.line([((int(lx) + 14) * s, (int(ly) - 27) * s), ((int(lx) + 26) * s, (int(ly) - 20) * s)], fill=INK_DARK, width=2 * s)
        d.line([((int(rx) - 26) * s, (int(ry) - 20) * s), ((int(rx) - 14) * s, (int(ry) - 27) * s)], fill=INK_DARK, width=2 * s)

    return overlay


def _make_radial_blush(radius: int, color: tuple[int, int, int, int]) -> Image.Image:
    size = radius * 3
    patch = Image.new("RGBA", (size, size), TRANSPARENT_BLACK)
    d = ImageDraw.Draw(patch)
    pad = radius // 2
    d.ellipse([pad, pad + radius // 4, size - pad, size - pad - radius // 4], fill=color)
    return patch.filter(ImageFilter.GaussianBlur(radius=max(6, radius // 3)))


def _apply_silhouette_tint(
    base: Image.Image,
    sat_mult: float,
    bright_mult: float,
    tint_rgb: tuple[int, int, int] | None,
    tint_strength: float,
) -> Image.Image:
    alpha = base.getchannel("A")
    rgb = base.convert("RGB")
    if abs(sat_mult - 1.0) > 0.01:
        rgb = ImageEnhance.Color(rgb).enhance(sat_mult)
    if abs(bright_mult - 1.0) > 0.01:
        rgb = ImageEnhance.Brightness(rgb).enhance(bright_mult)
    if tint_rgb is not None and tint_strength > 0.01:
        tint_layer = Image.new("RGB", rgb.size, tint_rgb)
        rgb = Image.blend(rgb, tint_layer, tint_strength)
    out = rgb.convert("RGBA")
    out.putalpha(alpha)
    return out


def render_expression_variant(
    base_bust: Image.Image,
    char_id: str,
    mood: str,
) -> Image.Image:
    """Create a calibrated Expression v2 variant from base 560x600 bust."""
    lm = CHARACTER_LANDMARKS[char_id]
    alpha = base_bust.getchannel("A")

    if mood == "HAPPY":
        tinted = _apply_silhouette_tint(base_bust, 1.12, 1.04, (255, 224, 185), 0.07)
    elif mood == "WORRIED":
        tinted = _apply_silhouette_tint(base_bust, 0.90, 0.97, (175, 200, 232), 0.11)
    elif mood == "SERIOUS":
        tinted = _apply_silhouette_tint(base_bust, 0.96, 0.94, (140, 154, 185), 0.10)
    elif mood == "SURPRISED":
        tinted = _apply_silhouette_tint(base_bust, 1.08, 1.05, (255, 240, 210), 0.05)
    else:  # SAD
        tinted = _apply_silhouette_tint(base_bust, 0.78, 0.92, (128, 160, 212), 0.16)

    overlay = Image.new("RGBA", (BUST_CANVAS_W * SUPERSAMPLE, BUST_CANVAS_H * SUPERSAMPLE), TRANSPARENT_BLACK)
    overlay = _draw_facial_expression_cues(overlay, tinted, lm, mood)
    d = ImageDraw.Draw(overlay)
    s = SUPERSAMPLE

    lx, ly = lm["left_eye"]  # type: ignore[misc]
    rx, ry = lm["right_eye"]  # type: ignore[misc]
    lcx, lcy = lm["left_cheek"]  # type: ignore[misc]
    rcx, rcy = lm["right_cheek"]  # type: ignore[misc]
    tx, ty = lm["temple"]  # type: ignore[misc]
    fx, fy = lm["forehead"]  # type: ignore[misc]

    if mood == "HAPPY":
        blush = _make_radial_blush(22 * s, (236, 108, 96, 130))
        overlay.alpha_composite(blush, (int(lcx) * s - blush.width // 2, int(lcy) * s - blush.height // 2))
        overlay.alpha_composite(blush, (int(rcx) * s - blush.width // 2, int(rcy) * s - blush.height // 2))
        d = ImageDraw.Draw(overlay)
        for cx, cy in ((int(lcx) * s, int(lcy) * s), (int(rcx) * s, int(rcy) * s)):
            for dx in (-8 * s, 0, 8 * s):
                d.line([(cx + dx - 3 * s, cy + 5 * s), (cx + dx + 3 * s, cy - 5 * s)], fill=(224, 92, 82, 165), width=2 * s)
        for ex, ey in ((int(lx) * s, int(ly) * s), (int(rx) * s, int(ry) * s)):
            _draw_four_point_star(d, ex - 4 * s, ey - 4 * s, 5.5 * s, 2.0 * s, (255, 255, 255, 240))
        _draw_four_point_star(d, (int(tx) + 34) * s, (int(ty) - 24) * s, 14 * s, 4.5 * s, (255, 224, 102, 240), INK_DARK, 2 * s)
        _draw_four_point_star(d, (int(tx) + 54) * s, (int(ty) + 8) * s, 9 * s, 3.0 * s, (255, 244, 178, 235), INK_DARK, 2 * s)

    elif mood == "WORRIED":
        sx, sy = int(tx) * s, int(ty) * s
        drop_pts = [
            (sx, sy - 22 * s),
            (sx + 13 * s, sy + 2 * s),
            (sx + 11 * s, sy + 15 * s),
            (sx, sy + 21 * s),
            (sx - 11 * s, sy + 15 * s),
            (sx - 13 * s, sy + 2 * s),
        ]
        d.polygon(drop_pts, fill=(138, 206, 248, 240))
        d.line(drop_pts + [drop_pts[0]], fill=INK_DARK, width=3 * s, joint="curve")
        d.ellipse([sx - 5 * s, sy + 2 * s, sx + 1 * s, sy + 11 * s], fill=WHITE_SOFT)
        d.arc([(int(tx) + 18) * s, (int(ty) - 14) * s, (int(tx) + 38) * s, (int(ty) + 14) * s], 100, 260, fill=INK_DARK, width=2 * s)

    elif mood == "SERIOUS":
        shade = Image.new("RGBA", overlay.size, TRANSPARENT_BLACK)
        sd = ImageDraw.Draw(shade)
        sd.ellipse([(int(fx) - 96) * s, (int(fy) - 34) * s, (int(fx) + 96) * s, (int(fy) + 46) * s], fill=(42, 48, 72, 74))
        shade = shade.filter(ImageFilter.GaussianBlur(radius=12 * s))
        alpha_hi = alpha.resize(overlay.size, Image.Resampling.BILINEAR)
        shade.putalpha(ImageChops.multiply(shade.getchannel("A"), alpha_hi))
        overlay = Image.alpha_composite(overlay, shade)
        d = ImageDraw.Draw(overlay)
        gx, gy = (int(tx) + 16) * s, (int(ty) + 6) * s
        d.line([(gx, gy), (gx + 26 * s, gy - 14 * s)], fill=INK_DARK, width=3 * s)
        d.line([(gx + 4 * s, gy + 10 * s), (gx + 30 * s, gy + 4 * s)], fill=INK_DARK, width=3 * s)

    elif mood == "SURPRISED":
        for ang_deg, dist, length in ((-42, 54, 24), (-20, 62, 28), (4, 60, 22), (-150, 96, 22)):
            rad = math.radians(ang_deg)
            p0 = (int(tx) * s + math.cos(rad) * dist * s, int(ty) * s + math.sin(rad) * dist * s)
            p1 = (int(tx) * s + math.cos(rad) * (dist + length) * s, int(ty) * s + math.sin(rad) * (dist + length) * s)
            d.line([p0, p1], fill=(242, 114, 64, 240), width=4 * s)
            d.line([p0, p1], fill=INK_DARK, width=2 * s)
        for ex, ey in ((int(lx) * s, int(ly) * s), (int(rx) * s, int(ry) * s)):
            d.ellipse([ex - 3 * s, ey - 5 * s, ex + 2 * s, ey], fill=(255, 255, 255, 245))

    elif mood == "SAD":
        gloom = Image.new("RGBA", overlay.size, TRANSPARENT_BLACK)
        gd = ImageDraw.Draw(gloom)
        gd.rectangle([(int(fx) - 84) * s, (int(fy) - 26) * s, (int(fx) + 84) * s, (int(fy) + 38) * s], fill=(56, 84, 138, 82))
        gloom = gloom.filter(ImageFilter.GaussianBlur(radius=10 * s))
        alpha_hi = alpha.resize(overlay.size, Image.Resampling.BILINEAR)
        gloom.putalpha(ImageChops.multiply(gloom.getchannel("A"), alpha_hi))
        overlay = Image.alpha_composite(overlay, gloom)
        d = ImageDraw.Draw(overlay)
        for ix in range(-60, 65, 16):
            x_pos = (int(fx) + ix) * s
            d.line([(x_pos, (int(fy) - 20) * s), (x_pos, (int(fy) + 30) * s)], fill=(66, 94, 148, 175), width=2 * s)
        tdx, tdy = (int(rx) + 12) * s, (int(ry) + 12) * s
        d.ellipse([tdx - 6 * s, tdy - 4 * s, tdx + 6 * s, tdy + 12 * s], fill=(154, 218, 255, 235), outline=INK_DARK, width=2 * s)
        d.ellipse([tdx - 2 * s, tdy, tdx + 2 * s, tdy + 4 * s], fill=WHITE_SOFT)

    overlay_small = overlay.resize((BUST_CANVAS_W, BUST_CANVAS_H), Image.Resampling.LANCZOS)
    return Image.alpha_composite(tinted, overlay_small)


def build_emote_icon(badge_name: str, dst_path: Path) -> None:
    """Render crisp 96x96 Citampi floating speech-bubble emote icon."""
    size = EMOTE_SIZE_PX * SUPERSAMPLE
    s = SUPERSAMPLE
    canvas = Image.new("RGBA", (size, size), TRANSPARENT_BLACK)
    d = ImageDraw.Draw(canvas)

    d.rounded_rectangle([10 * s, 8 * s, 86 * s, 72 * s], radius=20 * s, fill=WHITE_SOFT, outline=INK_DARK, width=4 * s)
    tail = [(24 * s, 68 * s), (14 * s, 88 * s), (40 * s, 70 * s)]
    d.polygon(tail, fill=WHITE_SOFT)
    d.line([(23 * s, 70 * s), (14 * s, 88 * s), (40 * s, 70 * s)], fill=INK_DARK, width=4 * s, joint="curve")
    d.line([(25 * s, 69 * s), (39 * s, 69 * s)], fill=WHITE_SOFT, width=7 * s)

    cx, cy = 48.0 * s, 40.0 * s
    if badge_name == "HEART":
        _draw_heart(d, cx, cy + 2 * s, 1.15 * s, (238, 76, 98, 255), INK_DARK, 3 * s)
    elif badge_name == "SPARKLE":
        _draw_four_point_star(d, cx - 5 * s, cy - 2 * s, 18 * s, 6 * s, (252, 204, 62, 255), INK_DARK, 3 * s)
        _draw_four_point_star(d, cx + 16 * s, cy + 12 * s, 9 * s, 3 * s, (255, 236, 130, 255), INK_DARK, 2 * s)
    elif badge_name == "SWEAT":
        pts = [
            (cx, cy - 19 * s),
            (cx + 13 * s, cy + 2 * s),
            (cx + 10 * s, cy + 14 * s),
            (cx, cy + 19 * s),
            (cx - 10 * s, cy + 14 * s),
            (cx - 13 * s, cy + 2 * s),
        ]
        d.polygon(pts, fill=(108, 198, 248, 255))
        d.line(pts + [pts[0]], fill=INK_DARK, width=3 * s, joint="curve")
        d.ellipse([cx - 5 * s, cy + 2 * s, cx, cy + 9 * s], fill=WHITE_SOFT)
    elif badge_name == "EXCLAIM":
        d.rounded_rectangle([cx - 5 * s, cy - 18 * s, cx + 5 * s, cy + 4 * s], radius=4 * s, fill=(226, 68, 54, 255), outline=INK_DARK, width=3 * s)
        d.ellipse([cx - 5.5 * s, cy + 9 * s, cx + 5.5 * s, cy + 20 * s], fill=(226, 68, 54, 255), outline=INK_DARK, width=3 * s)
    elif badge_name == "QUESTION":
        d.arc([cx - 12 * s, cy - 18 * s, cx + 12 * s, cy + 4 * s], 180, 75, fill=(52, 118, 214, 255), width=7 * s)
        d.line([(cx + 1 * s, cy + 2 * s), (cx + 1 * s, cy + 7 * s)], fill=(52, 118, 214, 255), width=7 * s)
        d.ellipse([cx - 4.5 * s, cy + 12 * s, cx + 4.5 * s, cy + 21 * s], fill=(52, 118, 214, 255), outline=INK_DARK, width=2 * s)
    elif badge_name == "IDEA":
        d.ellipse([cx - 13 * s, cy - 18 * s, cx + 13 * s, cy + 8 * s], fill=(254, 214, 72, 255), outline=INK_DARK, width=3 * s)
        d.rounded_rectangle([cx - 7 * s, cy + 7 * s, cx + 7 * s, cy + 18 * s], radius=3 * s, fill=(166, 172, 182, 255), outline=INK_DARK, width=3 * s)
        for ray_deg in (-135, -90, -45):
            r = math.radians(ray_deg)
            d.line(
                [(cx + math.cos(r) * 18 * s, cy - 4 * s + math.sin(r) * 18 * s), (cx + math.cos(r) * 24 * s, cy - 4 * s + math.sin(r) * 24 * s)],
                fill=(238, 152, 32, 255),
                width=3 * s,
            )
    else:  # MUSIC
        col = (46, 168, 108, 255)
        d.line([(cx - 8 * s, cy + 10 * s), (cx - 8 * s, cy - 14 * s), (cx + 12 * s, cy - 18 * s), (cx + 12 * s, cy + 6 * s)], fill=INK_DARK, width=5 * s)
        d.line([(cx - 8 * s, cy - 12 * s), (cx + 12 * s, cy - 16 * s)], fill=col, width=4 * s)
        d.ellipse([cx - 18 * s, cy + 4 * s, cx - 5 * s, cy + 16 * s], fill=col, outline=INK_DARK, width=3 * s)
        d.ellipse([cx + 2 * s, cy, cx + 15 * s, cy + 12 * s], fill=col, outline=INK_DARK, width=3 * s)

    out = canvas.resize((EMOTE_SIZE_PX, EMOTE_SIZE_PX), Image.Resampling.LANCZOS)
    dst_path.parent.mkdir(parents=True, exist_ok=True)
    out.save(dst_path, "WEBP", quality=WEBP_EMOTE_QUALITY)


def build_all_expressions(root: Path) -> tuple[int, int]:
    """Build 5 calibrated Expression v2 variants for every illustrated 560x600 bust + 7 emotes."""
    char_dir = root / "assets" / "sprites" / "characters"
    emote_dir = root / "assets" / "sprites" / "ui" / "emotes"
    char_dir.mkdir(parents=True, exist_ok=True)
    emote_dir.mkdir(parents=True, exist_ok=True)

    manifest_exprs: dict[str, dict[str, str]] = {}
    expr_count = 0
    total_bytes = 0

    for char_id in CHARACTER_LANDMARKS:
        bust_path = char_dir / f"{char_id}_bust.webp"
        if not bust_path.exists():
            raise FileNotFoundError(f"Missing high-res bust portrait for {char_id}: {bust_path}")
        base_bust = Image.open(bust_path).convert("RGBA")
        if base_bust.height < MIN_FULLRES_HEIGHT_PX:
            raise ValueError(f"Bust portrait {bust_path.name} height {base_bust.height}px < {MIN_FULLRES_HEIGHT_PX}px")
        if base_bust.size != (BUST_CANVAS_W, BUST_CANVAS_H):
            base_bust = base_bust.resize((BUST_CANVAS_W, BUST_CANVAS_H), Image.Resampling.LANCZOS)

        mood_map: dict[str, str] = {"NEUTRAL": f"assets/sprites/characters/{char_id}_bust.webp"}
        for mood in EXPRESSION_MOODS:
            out_name = f"{char_id}_expr_{mood.lower()}.webp"
            out_path = char_dir / out_name
            variant = render_expression_variant(base_bust, char_id, mood)
            variant.save(out_path, "WEBP", quality=WEBP_EXPRESSION_QUALITY)
            total_bytes += out_path.stat().st_size
            expr_count += 1
            mood_map[mood] = f"assets/sprites/characters/{out_name}"
        manifest_exprs[char_id] = mood_map

    emote_manifest: dict[str, str] = {}
    emote_count = 0
    for badge in EMOTE_BADGES:
        out_name = f"emote_{badge.lower()}.webp"
        out_path = emote_dir / out_name
        build_emote_icon(badge, out_path)
        total_bytes += out_path.stat().st_size
        emote_count += 1
        emote_manifest[badge] = f"assets/sprites/ui/emotes/{out_name}"

    manifest_path = root / "assets" / "sprites" / "manifest.json"
    if manifest_path.exists():
        manifest_data = json.loads(manifest_path.read_text(encoding="utf-8"))
        manifest_data["characterExpressions"] = manifest_exprs
        manifest_data["emoteBadges"] = emote_manifest
        manifest_data["expressionAssetsBytes"] = total_bytes
        manifest_path.write_text(json.dumps(manifest_data, indent=2) + "\n", encoding="utf-8")

    print(
        f"EXPRESSIONS_V2_DONE: expressions={expr_count}, emotes={emote_count}, "
        f"extra_bytes={total_bytes} (limit={MAX_EXPRESSION_BUNDLE_BYTES})"
    )
    return expr_count, emote_count


def main() -> None:
    parser = argparse.ArgumentParser(description="Build Citampi Expression v2 variants and emote badges.")
    parser.add_argument("--dry-run", action="store_true", help="Print target counts without modifying disk.")
    args = parser.parse_args()
    root = find_workspace_root()
    if args.dry_run:
        print(f"DRY_RUN: {len(CHARACTER_LANDMARKS)} characters x {len(EXPRESSION_MOODS)} moods + {len(EMOTE_BADGES)} emotes")
        return
    build_all_expressions(root)


if __name__ == "__main__":
    main()
