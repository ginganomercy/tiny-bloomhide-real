"""Native 32x32 Citampi-inspired pixel tileset builder for VALLEY_HUB Overworld.

Renders crisp 1:1 32x32 botanical terrain, seamless conservatory glasswork, warm
terracotta village shopfronts, flowering biome beds, and ornate props while preserving
the exact 256x96 (8x3) atlas geometry expected by test_pixel_assets.gd and VALLEY_HUB.
"""

from __future__ import annotations

from pathlib import Path
from PIL import Image, ImageDraw

TILE_SIZE_PX: int = 32
ATLAS_COLS: int = 8
ATLAS_ROWS: int = 3

INK: tuple[int, int, int, int] = (43, 33, 24, 255)
INK_SOFT: tuple[int, int, int, int] = (78, 58, 42, 255)
SHADOW_DROP: tuple[int, int, int, int] = (43, 33, 24, 72)
CREAM_WALL: tuple[int, int, int, int] = (242, 232, 208, 255)
CREAM_SHADE: tuple[int, int, int, int] = (224, 210, 182, 255)
CLEAR: tuple[int, int, int, int] = (0, 0, 0, 0)


def _draw_organic_turf(
    d: ImageDraw.ImageDraw,
    base: tuple[int, int, int, int],
    mid_leaf: tuple[int, int, int, int],
    sun_leaf: tuple[int, int, int, int],
    deep_leaf: tuple[int, int, int, int],
) -> None:
    """Fill a 32x32 terrain base with low-contrast organic clover and blade clusters."""
    d.rectangle([0, 0, 31, 31], fill=base)
    for cx, cy in [(4, 5), (19, 3), (11, 15), (27, 14), (6, 26), (22, 25)]:
        d.ellipse([cx - 2, cy - 1, cx + 2, cy + 2], fill=mid_leaf)
        d.point((cx - 1, cy), fill=sun_leaf)
        d.point((cx + 1, cy + 1), fill=deep_leaf)
    for bx, by in [(8, 9), (15, 7), (25, 8), (3, 19), (17, 22), (28, 28), (12, 29)]:
        d.line([(bx, by), (bx, by - 3)], fill=deep_leaf)
        d.line([(bx + 1, by), (bx + 2, by - 2)], fill=sun_leaf)


def _draw_meadow_tile(d: ImageDraw.ImageDraw) -> None:
    _draw_organic_turf(d, (124, 170, 94, 255), (138, 184, 106, 255), (160, 204, 124, 255), (96, 140, 70, 255))


def _draw_moss_turf_tile(d: ImageDraw.ImageDraw) -> None:
    _draw_organic_turf(d, (88, 128, 76, 255), (102, 144, 88, 255), (122, 166, 104, 255), (64, 98, 56, 255))
    d.ellipse([21, 18, 24, 20], fill=(124, 134, 122, 255))
    d.point((22, 18), fill=(154, 164, 152, 255))


def _draw_orchid_turf_tile(d: ImageDraw.ImageDraw) -> None:
    _draw_organic_turf(d, (164, 178, 162, 255), (178, 192, 174, 255), (202, 216, 196, 255), (132, 148, 132, 255))
    d.ellipse([7, 22, 10, 24], fill=(142, 150, 144, 255))


def _draw_marsh_turf_tile(d: ImageDraw.ImageDraw) -> None:
    _draw_organic_turf(d, (90, 120, 92, 255), (104, 136, 106, 255), (122, 158, 124, 255), (62, 88, 68, 255))
    d.line([(13, 10), (19, 10)], fill=(108, 148, 138, 255))


def _draw_cobblestone_tile(d: ImageDraw.ImageDraw) -> None:
    """Cozy bevelled Citampi plaza cobblestones with mortar cracks and subtle moss."""
    d.rectangle([0, 0, 31, 31], fill=(176, 156, 124, 255))
    stones = [
        (1, 1, 13, 9), (15, 1, 30, 8),
        (1, 11, 9, 20), (11, 10, 23, 19), (25, 10, 30, 21),
        (2, 22, 14, 30), (16, 21, 30, 30),
    ]
    for x0, y0, x1, y1 in stones:
        d.rounded_rectangle([x0, y0, x1, y1], radius=2, fill=(224, 206, 172, 255), outline=(146, 126, 98, 255))
        d.line([(x0 + 2, y0 + 1), (x1 - 2, y0 + 1)], fill=(242, 228, 198, 255))
        d.line([(x0 + 2, y1 - 1), (x1 - 2, y1 - 1)], fill=(198, 178, 144, 255))
    d.point((14, 10), fill=(116, 152, 86, 255))
    d.point((15, 20), fill=(116, 152, 86, 255))


def _draw_water_tile(d: ImageDraw.ImageDraw) -> None:
    """Shaded tropical stream water with soft horizontal bands and sunlit sparkles."""
    d.rectangle([0, 0, 31, 31], fill=(74, 144, 166, 255))
    for y in (3, 4, 14, 15, 25, 26):
        d.line([(0, y), (31, y)], fill=(88, 158, 180, 255))
    for x0, y0, w in [(4, 7, 8), (18, 11, 9), (7, 20, 10), (21, 27, 6)]:
        d.line([(x0, y0), (x0 + w, y0)], fill=(158, 220, 234, 255))
        d.line([(x0 + 2, y0 - 1), (x0 + w - 3, y0 - 1)], fill=(214, 246, 250, 255))
    d.point((14, 5), fill=(118, 188, 206, 255))
    d.point((28, 18), fill=(118, 188, 206, 255))


def _draw_bridge_tile(d: ImageDraw.ImageDraw) -> None:
    """Wood-grained arched plank footbridge crossing the valley stream."""
    _draw_water_tile(d)
    d.rectangle([0, 29, 31, 31], fill=(42, 84, 102, 255))
    d.rectangle([0, 3, 31, 28], fill=(168, 118, 70, 255))
    for x in range(1, 31, 5):
        d.rectangle([x, 4, x + 3, 27], fill=(184, 134, 82, 255), outline=(104, 68, 36, 255))
        d.line([(x + 1, 5), (x + 2, 5)], fill=(212, 164, 108, 255))
        d.point((x + 1, 10), fill=(142, 96, 54, 255))
        d.point((x + 2, 20), fill=(142, 96, 54, 255))
    for rail_y in (2, 26):
        d.rectangle([0, rail_y, 31, rail_y + 2], fill=(138, 92, 50, 255), outline=INK)
        d.line([(0, rail_y + 1), (31, rail_y + 1)], fill=(198, 148, 94, 255))


def _draw_deck_tile(d: ImageDraw.ImageDraw) -> None:
    """Warm conservatory porch cedar planking with subtle grain and brass nails."""
    d.rectangle([0, 0, 31, 31], fill=(194, 148, 94, 255))
    for y in range(0, 32, 8):
        d.line([(0, y), (31, y)], fill=(136, 94, 52, 255))
        d.line([(0, y + 1), (31, y + 1)], fill=(216, 172, 116, 255))
        seam_x = 11 if (y // 8) % 2 == 0 else 23
        d.line([(seam_x, y + 1), (seam_x, y + 7)], fill=(146, 104, 60, 255))
        d.point((seam_x - 2, y + 3), fill=(92, 66, 40, 255))
        d.point((seam_x + 2, y + 5), fill=(92, 66, 40, 255))


def _draw_tall_grass_tile(d: ImageDraw.ImageDraw) -> None:
    _draw_meadow_tile(d)
    for bx, h in [(4, 14), (9, 17), (15, 15), (21, 18), (27, 14)]:
        base_y = 26 if bx % 2 == 0 else 29
        d.polygon([(bx - 2, base_y), (bx - 3, base_y - h), (bx + 1, base_y - h + 4), (bx + 1, base_y)], fill=(66, 114, 48, 255))
        d.line([(bx, base_y - 1), (bx + 2, base_y - h + 2)], fill=(156, 204, 112, 255))


def _draw_lantana_tile(d: ImageDraw.ImageDraw) -> None:
    _draw_meadow_tile(d)
    clusters = [
        (8, 10, (238, 128, 62, 255), (252, 218, 108, 255)),
        (23, 9, (244, 198, 66, 255), (255, 244, 172, 255)),
        (14, 22, (226, 84, 96, 255), (252, 196, 118, 255)),
        (25, 24, (238, 128, 62, 255), (255, 232, 146, 255)),
    ]
    for cx, cy, petal, core in clusters:
        d.ellipse([cx - 5, cy - 3, cx + 5, cy + 5], fill=(64, 114, 48, 255))
        d.ellipse([cx - 4, cy - 4, cx + 4, cy + 3], fill=petal, outline=(72, 102, 46, 255))
        d.ellipse([cx - 1, cy - 2, cx + 1, cy], fill=core)


def _draw_fern_clump_tile(d: ImageDraw.ImageDraw) -> None:
    _draw_moss_turf_tile(d)
    for dx in (-1, 1):
        for step in range(5):
            px = 14 + dx * (step * 2 + 2)
            py = 24 - step * 3
            d.ellipse([px - 2, py - 1, px + 2, py + 1], fill=(74, 134, 62, 255))
            d.point((px, py - 1), fill=(116, 176, 92, 255))
    d.rectangle([21, 19, 25, 26], fill=(238, 224, 198, 255), outline=INK_SOFT)
    d.chord([18, 13, 28, 21], 180, 360, fill=(202, 76, 54, 255), outline=INK)
    d.point((21, 16), fill=(252, 244, 230, 255))
    d.point((25, 17), fill=(252, 244, 230, 255))


def _draw_orchid_patch_tile(d: ImageDraw.ImageDraw) -> None:
    _draw_orchid_turf_tile(d)
    for cx, cy in [(9, 10), (22, 18)]:
        d.ellipse([cx - 6, cy + 1, cx + 6, cy + 6], fill=(82, 134, 88, 255))
        d.ellipse([cx - 5, cy - 4, cx, cy + 1], fill=(252, 228, 240, 255), outline=(212, 138, 174, 255))
        d.ellipse([cx, cy - 4, cx + 5, cy + 1], fill=(252, 228, 240, 255), outline=(212, 138, 174, 255))
        d.ellipse([cx - 2, cy - 6, cx + 2, cy - 1], fill=(248, 208, 228, 255))
        d.ellipse([cx - 1, cy - 2, cx + 1, cy], fill=(244, 188, 78, 255))


def _draw_lotus_reed_tile(d: ImageDraw.ImageDraw) -> None:
    _draw_marsh_turf_tile(d)
    for bx, h in [(6, 20), (14, 24), (24, 19)]:
        d.line([(bx, 28), (bx - 2, 28 - h)], fill=(54, 98, 66, 255))
        d.line([(bx + 1, 28), (bx + 2, 28 - h + 4)], fill=(84, 136, 94, 255))
        d.rounded_rectangle([bx - 3, 28 - h - 2, bx, 28 - h + 4], radius=1, fill=(118, 74, 44, 255))
    for fx, fy in [(10, 8), (22, 6)]:
        d.ellipse([fx - 2, fy - 2, fx + 2, fy + 2], fill=(252, 236, 128, 140))
        d.point((fx, fy), fill=(255, 248, 196, 255))


def _draw_door_mat_tile(d: ImageDraw.ImageDraw) -> None:
    """Warm woven entryway doormat with glowing conservatory threshold spill."""
    _draw_deck_tile(d)
    d.rectangle([0, 0, 31, 4], fill=(252, 226, 146, 130))
    d.rounded_rectangle([4, 3, 27, 27], radius=3, fill=(224, 170, 86, 255), outline=INK)
    d.rounded_rectangle([7, 6, 24, 24], radius=2, fill=(248, 228, 168, 255), outline=(176, 92, 54, 255))
    d.polygon([(16, 10), (21, 16), (11, 16)], fill=(176, 92, 54, 255))
    d.rectangle([14, 16, 18, 21], fill=(176, 92, 54, 255))


def _draw_signpost_tile(d: ImageDraw.ImageDraw) -> None:
    """Transparent-backed carved timber signpost with shingled mini-roof and leaf sprig."""
    d.ellipse([8, 25, 23, 30], fill=SHADOW_DROP)
    d.rectangle([14, 15, 17, 28], fill=(122, 80, 46, 255), outline=INK)
    d.rounded_rectangle([5, 7, 26, 18], radius=2, fill=(224, 184, 124, 255), outline=INK)
    d.polygon([(3, 8), (16, 2), (29, 8)], fill=(156, 86, 54, 255), outline=INK)
    d.line([(8, 11), (22, 11)], fill=INK_SOFT)
    d.line([(8, 14), (18, 14)], fill=INK_SOFT)
    d.ellipse([21, 14, 25, 18], fill=(92, 152, 68, 255), outline=INK_SOFT)


def _draw_lantern_tile(d: ImageDraw.ImageDraw) -> None:
    """Transparent-backed ornate wrought-iron streetlamp with glowing honey lantern."""
    d.ellipse([9, 26, 22, 30], fill=SHADOW_DROP)
    d.rectangle([13, 25, 18, 28], fill=(74, 64, 56, 255), outline=INK)
    d.rectangle([14, 13, 17, 26], fill=(86, 74, 66, 255), outline=INK)
    d.line([(12, 14), (19, 14)], fill=INK)
    d.ellipse([8, 3, 23, 15], fill=(255, 236, 144, 70))
    d.rectangle([11, 6, 20, 13], fill=(254, 224, 112, 255), outline=INK)
    d.rectangle([13, 7, 18, 12], fill=(255, 246, 184, 255))
    d.polygon([(9, 6), (16, 2), (22, 6)], fill=(128, 92, 52, 255), outline=INK)


def _draw_oak_tree_tile(d: ImageDraw.ImageDraw) -> None:
    """Transparent-backed multi-cluster tropical oak tree with dappled leaves & soft shadow."""
    d.ellipse([5, 24, 26, 31], fill=SHADOW_DROP)
    d.rectangle([12, 17, 19, 28], fill=(122, 80, 48, 255), outline=INK)
    d.line([(14, 19), (14, 27)], fill=(148, 102, 64, 255))
    for x0, y0, x1, y1 in [(3, 7, 17, 21), (14, 7, 28, 21), (6, 2, 25, 17)]:
        d.ellipse([x0, y0, x1, y1], fill=(54, 108, 54, 255), outline=INK)
    for x0, y0, x1, y1 in [(5, 8, 15, 17), (15, 8, 26, 17), (8, 3, 23, 14)]:
        d.ellipse([x0, y0, x1, y1], fill=(82, 144, 70, 255))
    for x0, y0, x1, y1 in [(10, 4, 21, 10), (7, 9, 13, 13), (18, 9, 24, 13)]:
        d.ellipse([x0, y0, x1, y1], fill=(134, 192, 96, 255))
    d.point((11, 13), fill=(246, 198, 86, 255))
    d.point((21, 12), fill=(246, 198, 86, 255))


def _draw_moss_log_tile(d: ImageDraw.ImageDraw) -> None:
    _draw_moss_turf_tile(d)
    d.rounded_rectangle([2, 11, 29, 23], radius=4, fill=(122, 80, 48, 255), outline=INK)
    d.ellipse([23, 12, 29, 22], fill=(182, 134, 88, 255), outline=INK)
    d.ellipse([25, 15, 27, 19], fill=(142, 98, 60, 255))
    d.rounded_rectangle([5, 10, 22, 16], radius=3, fill=(88, 152, 68, 255), outline=INK_SOFT)
    d.ellipse([8, 18, 13, 21], fill=(238, 222, 192, 255), outline=INK_SOFT)


def _draw_cliff_tile(d: ImageDraw.ImageDraw) -> None:
    d.rectangle([0, 0, 31, 31], fill=(128, 122, 112, 255))
    d.rectangle([0, 0, 31, 9], fill=(108, 154, 88, 255))
    d.line([(0, 9), (31, 9)], fill=INK_SOFT)
    for vx in (5, 15, 25):
        d.polygon([(vx, 9), (vx + 4, 9), (vx + 2, 15)], fill=(86, 134, 68, 255))
    d.line([(4, 17), (15, 17)], fill=(88, 82, 74, 255))
    d.line([(16, 24), (28, 24)], fill=(88, 82, 74, 255))
    d.line([(2, 28), (30, 28)], fill=INK_SOFT)


def _draw_fence_tile(d: ImageDraw.ImageDraw) -> None:
    """Transparent-backed rustic timber fence with beveled posts and ivy sprig."""
    for bar_y in (12, 20):
        d.rectangle([0, bar_y, 31, bar_y + 4], fill=(176, 136, 86, 255), outline=INK)
        d.line([(0, bar_y + 1), (31, bar_y + 1)], fill=(208, 168, 114, 255))
    for px in (4, 21):
        d.rectangle([px, 6, px + 6, 29], fill=(198, 156, 104, 255), outline=INK)
        d.line([(px + 1, 7), (px + 5, 7)], fill=(228, 190, 134, 255))
    d.ellipse([13, 13, 18, 17], fill=(84, 146, 68, 255), outline=INK_SOFT)


def _draw_glass_roof_tile(d: ImageDraw.ImageDraw, is_right: bool) -> None:
    """Seamless Victorian skylight pane without outer black tile-grid prison bars."""
    d.rectangle([0, 0, 31, 31], fill=(162, 214, 206, 255))
    # Subtle botanical leaf silhouette behind translucent greenhouse glass
    d.ellipse([6, 8, 24, 24], fill=(138, 194, 178, 255))
    for y in (0, 15):
        d.line([(0, y), (31, y)], fill=(116, 156, 144, 255))
    # Arched teak rafter & specular glint
    pts = [(0, 31), (31, 0)] if not is_right else [(0, 0), (31, 31)]
    d.line(pts, fill=(142, 98, 52, 255), width=2)
    d.line([(6, 20), (20, 6)], fill=(224, 248, 244, 255), width=2)
    d.rectangle([0, 27, 31, 31], fill=(166, 122, 60, 255))
    d.line([(0, 27), (31, 27)], fill=INK_SOFT)
    d.line([(0, 31), (31, 31)], fill=INK)


def _draw_glass_wall_tile(d: ImageDraw.ImageDraw) -> None:
    """Seamless conservatory French glasshouse facade with stone plinth & indoor greenery."""
    d.rectangle([0, 0, 31, 31], fill=CREAM_WALL)
    d.rounded_rectangle([3, 3, 28, 22], radius=3, fill=(164, 216, 208, 255), outline=(146, 102, 52, 255))
    d.ellipse([7, 9, 17, 20], fill=(114, 174, 124, 255))
    d.ellipse([16, 12, 25, 20], fill=(92, 152, 106, 255))
    d.line([(15, 3), (15, 22)], fill=(146, 102, 52, 255), width=2)
    d.line([(3, 12), (28, 12)], fill=(146, 102, 52, 255))
    d.line([(6, 10), (12, 5)], fill=(228, 250, 246, 255))
    d.rectangle([0, 23, 31, 31], fill=(164, 148, 128, 255))
    d.line([(0, 23), (31, 23)], fill=INK_SOFT)
    d.line([(0, 31), (31, 31)], fill=INK)


def _draw_shop_wall_tile(d: ImageDraw.ImageDraw) -> None:
    """Cozy Citampi village cottage/shopfront with scalloped awning, warm window & flowerbox."""
    d.rectangle([0, 0, 31, 31], fill=CREAM_WALL)
    # Terracotta & cream striped market awning along top
    for sx in range(0, 32, 4):
        stripe = (168, 86, 54, 255) if (sx // 4) % 2 == 0 else (238, 218, 184, 255)
        d.rectangle([sx, 0, sx + 3, 8], fill=stripe)
        d.chord([sx, 5, sx + 4, 10], 0, 180, fill=stripe)
    d.line([(0, 0), (31, 0)], fill=INK_SOFT)
    # Warm sunlit shop window
    d.rounded_rectangle([6, 11, 25, 23], radius=2, fill=(252, 212, 120, 255), outline=(128, 82, 46, 255))
    d.rectangle([8, 13, 23, 21], fill=(255, 236, 168, 255))
    d.line([(15, 11), (15, 23)], fill=(128, 82, 46, 255))
    # Blooming windowsill flowerbox & wood plinth
    d.rectangle([5, 23, 26, 27], fill=(138, 88, 52, 255), outline=INK_SOFT)
    for fx, fcol in [(8, (236, 104, 92, 255)), (15, (248, 206, 82, 255)), (22, (236, 104, 92, 255))]:
        d.ellipse([fx - 2, 20, fx + 2, 23], fill=(74, 136, 62, 255))
        d.ellipse([fx - 1, 19, fx + 1, 22], fill=fcol)
    d.rectangle([0, 28, 31, 31], fill=(142, 98, 60, 255))
    d.line([(0, 31), (31, 31)], fill=INK)


def build_native_tileset(out_path: Path) -> None:
    """Build native 32x32 8x3 pixel atlas (256x96 px) cleanly without upscaled blocks."""
    sheet = Image.new("RGBA", (ATLAS_COLS * TILE_SIZE_PX, ATLAS_ROWS * TILE_SIZE_PX), CLEAR)
    painters = [
        _draw_meadow_tile,
        _draw_cobblestone_tile,
        _draw_water_tile,
        _draw_bridge_tile,
        _draw_moss_turf_tile,
        _draw_orchid_turf_tile,
        _draw_marsh_turf_tile,
        _draw_deck_tile,
        _draw_tall_grass_tile,
        _draw_lantana_tile,
        _draw_fern_clump_tile,
        _draw_orchid_patch_tile,
        _draw_lotus_reed_tile,
        _draw_door_mat_tile,
        _draw_signpost_tile,
        _draw_lantern_tile,
        _draw_oak_tree_tile,
        _draw_moss_log_tile,
        _draw_cliff_tile,
        _draw_fence_tile,
        lambda d: _draw_glass_roof_tile(d, False),
        lambda d: _draw_glass_roof_tile(d, True),
        _draw_glass_wall_tile,
        _draw_shop_wall_tile,
    ]
    for idx, draw_fn in enumerate(painters):
        tile = Image.new("RGBA", (TILE_SIZE_PX, TILE_SIZE_PX), CLEAR)
        draw_fn(ImageDraw.Draw(tile))
        tx = (idx % ATLAS_COLS) * TILE_SIZE_PX
        ty = (idx // ATLAS_COLS) * TILE_SIZE_PX
        sheet.paste(tile, (tx, ty))

    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path, "PNG")
