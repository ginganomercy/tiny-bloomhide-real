"""Deterministic pixel-art asset & map seed builder for Sprint 7 Overworld.

Generates crisp nearest-neighbor 32x32 tileset tiles, 32x48 4-direction player/NPC
sprite sheets, 32x32 wild encounter indicator icons, and the VALLEY_HUB 40x26 map JSON
using The Amber Terrarium's cohesive parchment-and-ink botanical palette.
"""

from __future__ import annotations

import json
from pathlib import Path
from PIL import Image, ImageDraw

TILE_SIZE_PX = 32
ART_PX = 16
SCALE_2X = 2

CHAR_W = 32
CHAR_H = 48
CHAR_ART_W = 16
CHAR_ART_H = 24

INK = (43, 33, 24, 255)          # #2B2118 Bold sepia ink outline
PARCHMENT = (241, 233, 210, 255)
CLEAR = (0, 0, 0, 0)


def _scale_nearest(img: Image.Image, target_w: int, target_h: int) -> Image.Image:
    return img.resize((target_w, target_h), resample=Image.Resampling.NEAREST)


def _draw_checker_grass(d: ImageDraw.ImageDraw, base: tuple[int, int, int, int], light: tuple[int, int, int, int], blade: tuple[int, int, int, int]) -> None:
    d.rectangle([0, 0, ART_PX - 1, ART_PX - 1], fill=base)
    for y in range(0, ART_PX, 4):
        for x in range(0, ART_PX, 4):
            if (x + y) % 8 == 0:
                d.point((x + 1, y + 1), fill=light)
    for bx, by in [(3, 4), (11, 6), (6, 12), (13, 13)]:
        d.line([(bx, by), (bx, by - 2)], fill=blade)
        d.point((bx + 1, by - 1), fill=light)


def _build_tileset(out_path: Path) -> None:
    """Build 8x3 tile atlas (256x96 px, each tile 32x32 scaled 2x from 16x16 pixel art)."""
    cols, rows = 8, 3
    sheet = Image.new("RGBA", (cols * TILE_SIZE_PX, rows * TILE_SIZE_PX), CLEAR)

    def place_tile(idx: int, draw_fn) -> None:
        tile = Image.new("RGBA", (ART_PX, ART_PX), CLEAR)
        d = ImageDraw.Draw(tile)
        draw_fn(d)
        tx = (idx % cols) * TILE_SIZE_PX
        ty = (idx // cols) * TILE_SIZE_PX
        sheet.paste(_scale_nearest(tile, TILE_SIZE_PX, TILE_SIZE_PX), (tx, ty))

    # Row 0: Ground Tiles (0..7)
    place_tile(0, lambda d: _draw_checker_grass(d, (124, 168, 96, 255), (144, 186, 112, 255), (92, 136, 68, 255)))

    def draw_stone_path(d: ImageDraw.ImageDraw) -> None:
        d.rectangle([0, 0, 15, 15], fill=(222, 204, 168, 255))
        for rx, ry, rw, rh in [(1, 1, 6, 5), (8, 1, 6, 4), (2, 7, 5, 6), (8, 6, 7, 6)]:
            d.rectangle([rx, ry, rx + rw - 1, ry + rh - 1], fill=(234, 218, 184, 255), outline=(188, 166, 132, 255))

    place_tile(1, draw_stone_path)

    def draw_water(d: ImageDraw.ImageDraw) -> None:
        d.rectangle([0, 0, 15, 15], fill=(78, 146, 168, 255))
        d.line([(2, 4), (6, 4)], fill=(158, 218, 232, 255))
        d.line([(9, 10), (13, 10)], fill=(158, 218, 232, 255))
        d.point((4, 12), fill=(116, 184, 202, 255))

    place_tile(2, draw_water)

    def draw_bridge(d: ImageDraw.ImageDraw) -> None:
        d.rectangle([0, 0, 15, 15], fill=(78, 146, 168, 255))
        for x in range(1, 15, 3):
            d.rectangle([x, 1, x + 2, 14], fill=(166, 118, 72, 255), outline=INK)
        d.line([(0, 2), (15, 2)], fill=(122, 80, 44, 255))
        d.line([(0, 13), (15, 13)], fill=(122, 80, 44, 255))

    place_tile(3, draw_bridge)
    place_tile(4, lambda d: _draw_checker_grass(d, (88, 126, 76, 255), (108, 148, 92, 255), (64, 96, 54, 255)))
    place_tile(5, lambda d: _draw_checker_grass(d, (168, 178, 164, 255), (192, 202, 188, 255), (132, 146, 134, 255)))
    place_tile(6, lambda d: _draw_checker_grass(d, (96, 122, 92, 255), (118, 144, 110, 255), (68, 92, 72, 255)))

    def draw_deck(d: ImageDraw.ImageDraw) -> None:
        d.rectangle([0, 0, 15, 15], fill=(196, 152, 98, 255))
        for y in (0, 5, 10, 15):
            d.line([(0, y), (15, y)], fill=(142, 102, 58, 255))

    place_tile(7, draw_deck)

    # Row 1: Walkable Biome Encounter & Decor Overlays (8..15)
    def draw_tall_grass(d: ImageDraw.ImageDraw) -> None:
        _draw_checker_grass(d, (112, 158, 86, 255), (136, 182, 106, 255), (76, 120, 56, 255))
        for bx in (2, 5, 9, 12):
            d.line([(bx, 13), (bx - 1, 5)], fill=(64, 112, 46, 255))
            d.line([(bx + 1, 13), (bx + 2, 4)], fill=(156, 202, 114, 255))

    place_tile(8, draw_tall_grass)

    def draw_lantana(d: ImageDraw.ImageDraw) -> None:
        _draw_checker_grass(d, (124, 168, 96, 255), (144, 186, 112, 255), (84, 128, 60, 255))
        for cx, cy, col in [(4, 5, (242, 148, 56, 255)), (11, 5, (246, 204, 68, 255)), (7, 11, (228, 88, 96, 255))]:
            d.ellipse([cx - 2, cy - 2, cx + 2, cy + 2], fill=col, outline=(86, 120, 52, 255))
            d.point((cx, cy), fill=(255, 244, 180, 255))

    place_tile(9, draw_lantana)

    def draw_fern_clump(d: ImageDraw.ImageDraw) -> None:
        _draw_checker_grass(d, (88, 126, 76, 255), (108, 148, 92, 255), (56, 86, 48, 255))
        d.line([(3, 12), (7, 5)], fill=(62, 118, 54, 255))
        d.line([(12, 12), (8, 5)], fill=(86, 146, 72, 255))
        d.rectangle([10, 9, 12, 12], fill=(238, 224, 198, 255))
        d.rectangle([9, 7, 13, 9], fill=(198, 78, 56, 255))

    place_tile(10, draw_fern_clump)

    def draw_orchid_patch(d: ImageDraw.ImageDraw) -> None:
        _draw_checker_grass(d, (168, 178, 164, 255), (192, 202, 188, 255), (124, 144, 124, 255))
        for cx, cy in [(5, 5), (11, 9)]:
            d.rectangle([cx - 2, cy - 2, cx + 2, cy + 2], fill=(252, 232, 240, 255), outline=(218, 146, 178, 255))
            d.point((cx, cy), fill=(242, 188, 88, 255))

    place_tile(11, draw_orchid_patch)

    def draw_lotus_reed(d: ImageDraw.ImageDraw) -> None:
        _draw_checker_grass(d, (96, 122, 92, 255), (118, 144, 110, 255), (54, 82, 66, 255))
        for bx in (3, 7, 12):
            d.line([(bx, 14), (bx, 4)], fill=(54, 96, 68, 255))
            d.point((bx, 3), fill=(248, 236, 124, 255))

    place_tile(12, draw_lotus_reed)

    def draw_door_mat(d: ImageDraw.ImageDraw) -> None:
        d.rectangle([0, 0, 15, 15], fill=(196, 152, 98, 255))
        d.rectangle([2, 1, 13, 13], fill=(244, 198, 92, 255), outline=INK)
        d.rectangle([4, 3, 11, 11], fill=(255, 240, 178, 255))

    place_tile(13, draw_door_mat)

    def draw_signpost(d: ImageDraw.ImageDraw) -> None:
        d.rectangle([7, 8, 8, 14], fill=(116, 76, 44, 255), outline=INK)
        d.rectangle([2, 2, 13, 8], fill=(214, 172, 112, 255), outline=INK)
        d.line([(4, 4), (11, 4)], fill=INK)
        d.line([(4, 6), (9, 6)], fill=INK)

    place_tile(14, draw_signpost)

    def draw_lantern(d: ImageDraw.ImageDraw) -> None:
        d.rectangle([7, 7, 8, 14], fill=(78, 66, 56, 255))
        d.rectangle([5, 2, 10, 7], fill=(252, 224, 112, 255), outline=INK)
        d.line([(4, 2), (11, 2)], fill=INK)

    place_tile(15, draw_lantern)

    # Row 2: Solid Collidable Tiles (16..23)
    def draw_oak_tree(d: ImageDraw.ImageDraw) -> None:
        d.rectangle([0, 0, 15, 15], fill=(124, 168, 96, 255))
        d.rectangle([6, 10, 9, 15], fill=(118, 76, 46, 255), outline=INK)
        d.ellipse([1, 1, 14, 12], fill=(64, 122, 62, 255), outline=INK)
        d.ellipse([3, 2, 12, 9], fill=(96, 158, 82, 255))

    place_tile(16, draw_oak_tree)

    def draw_moss_log(d: ImageDraw.ImageDraw) -> None:
        _draw_checker_grass(d, (88, 126, 76, 255), (108, 148, 92, 255), (64, 96, 54, 255))
        d.rectangle([1, 5, 14, 11], fill=(124, 82, 52, 255), outline=INK)
        d.rectangle([3, 5, 11, 7], fill=(104, 158, 76, 255))

    place_tile(17, draw_moss_log)

    def draw_cliff(d: ImageDraw.ImageDraw) -> None:
        d.rectangle([0, 0, 15, 15], fill=(128, 122, 112, 255), outline=INK)
        d.rectangle([0, 0, 15, 4], fill=(144, 174, 128, 255))
        d.line([(3, 7), (12, 7)], fill=(92, 86, 78, 255))
        d.line([(2, 11), (9, 11)], fill=(92, 86, 78, 255))

    place_tile(18, draw_cliff)

    def draw_fence(d: ImageDraw.ImageDraw) -> None:
        d.rectangle([2, 3, 4, 14], fill=(198, 162, 112, 255), outline=INK)
        d.rectangle([11, 3, 13, 14], fill=(198, 162, 112, 255), outline=INK)
        d.rectangle([0, 6, 15, 8], fill=(176, 138, 88, 255), outline=INK)
        d.rectangle([0, 10, 15, 12], fill=(176, 138, 88, 255), outline=INK)

    place_tile(19, draw_fence)

    def draw_glass_roof(d: ImageDraw.ImageDraw, is_right: bool) -> None:
        d.rectangle([0, 0, 15, 15], fill=(182, 224, 218, 255), outline=INK)
        d.line([(0, 7), (15, 7)], fill=(116, 152, 142, 255))
        diag = [(0, 15), (15, 0)] if not is_right else [(0, 0), (15, 15)]
        d.line(diag, fill=(138, 98, 48, 255))
        d.rectangle([0, 13, 15, 15], fill=(166, 122, 58, 255))

    place_tile(20, lambda d: draw_glass_roof(d, False))
    place_tile(21, lambda d: draw_glass_roof(d, True))

    def draw_glass_wall(d: ImageDraw.ImageDraw) -> None:
        d.rectangle([0, 0, 15, 15], fill=(241, 233, 210, 255), outline=INK)
        d.rectangle([2, 2, 13, 10], fill=(176, 222, 216, 255), outline=(146, 104, 52, 255))
        d.line([(7, 2), (7, 10)], fill=(146, 104, 52, 255))
        d.rectangle([0, 11, 15, 15], fill=(158, 142, 122, 255), outline=INK)

    place_tile(22, draw_glass_wall)

    def draw_shop_wall(d: ImageDraw.ImageDraw) -> None:
        d.rectangle([0, 0, 15, 15], fill=(228, 210, 178, 255), outline=INK)
        d.rectangle([0, 0, 15, 5], fill=(156, 86, 56, 255), outline=INK)
        d.rectangle([3, 7, 12, 12], fill=(246, 206, 118, 255), outline=INK)
        d.rectangle([0, 13, 15, 15], fill=(134, 92, 58, 255))

    place_tile(23, draw_shop_wall)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path, "PNG")


def _draw_chibi_frame(
    d: ImageDraw.ImageDraw,
    direction: int,
    step: int,
    hat_color: tuple[int, int, int, int] | None,
    hair_color: tuple[int, int, int, int],
    coat_color: tuple[int, int, int, int],
    trim_color: tuple[int, int, int, int],
    pants_color: tuple[int, int, int, int],
    has_net_bag: bool = False,
) -> None:
    """Draw a 16x24 clean Bold-Ink pixel humanoid sprite for direction 0=D,1=U,2=L,3=R."""
    bob_y = 1 if step in (1, 3) else 0
    stride = -1 if step == 1 else (1 if step == 3 else 0)

    # Soft ground shadow
    d.ellipse([3, 20, 12, 22], fill=(43, 33, 24, 90))

    # Legs / boots
    left_y = 18 + (1 if stride == -1 else 0)
    right_y = 18 + (1 if stride == 1 else 0)
    if direction in (0, 1):
        d.rectangle([5, 16 + bob_y, 7, left_y + 2], fill=pants_color, outline=INK)
        d.rectangle([8, 16 + bob_y, 10, right_y + 2], fill=pants_color, outline=INK)
        d.rectangle([5, left_y + 1, 7, left_y + 2], fill=(82, 54, 34, 255))
        d.rectangle([8, right_y + 1, 10, right_y + 2], fill=(82, 54, 34, 255))
    else:
        shift = stride
        d.rectangle([6 + shift, 16 + bob_y, 9 + shift, 20], fill=pants_color, outline=INK)
        d.rectangle([6 - shift, 16 + bob_y, 9 - shift, 21], fill=(82, 54, 34, 255), outline=INK)

    # Torso / Coat
    d.rectangle([4, 11 + bob_y, 11, 17 + bob_y], fill=coat_color, outline=INK)
    d.line([(7, 12 + bob_y), (8, 12 + bob_y)], fill=trim_color)
    d.line([(7, 14 + bob_y), (8, 14 + bob_y)], fill=trim_color)
    if has_net_bag and direction in (1, 2, 3):
        bx = 4 if direction == 3 else 11
        d.line([(bx, 9 + bob_y), (bx, 16 + bob_y)], fill=(198, 152, 86, 255))
        d.ellipse([bx - 1, 7 + bob_y, bx + 1, 9 + bob_y], outline=(235, 226, 200, 255))

    # Arms
    if direction in (0, 1):
        d.rectangle([2, 12 + bob_y + stride, 4, 15 + bob_y + stride], fill=coat_color, outline=INK)
        d.rectangle([11, 12 + bob_y - stride, 13, 15 + bob_y - stride], fill=coat_color, outline=INK)

    # Head
    skin = (242, 208, 176, 255)
    d.rectangle([4, 3 + bob_y, 11, 10 + bob_y], fill=skin, outline=INK)
    if direction == 0:
        d.rectangle([4, 3 + bob_y, 11, 5 + bob_y], fill=hair_color, outline=INK)
        d.point((6, 8 + bob_y), fill=INK)
        d.point((9, 8 + bob_y), fill=INK)
    elif direction == 1:
        d.rectangle([4, 3 + bob_y, 11, 10 + bob_y], fill=hair_color, outline=INK)
    elif direction == 2:
        d.rectangle([7, 3 + bob_y, 11, 9 + bob_y], fill=hair_color, outline=INK)
        d.point((5, 8 + bob_y), fill=INK)
    else:
        d.rectangle([4, 3 + bob_y, 8, 9 + bob_y], fill=hair_color, outline=INK)
        d.point((10, 8 + bob_y), fill=INK)

    # Explorer hat if present
    if hat_color is not None:
        d.rectangle([2, 4 + bob_y, 13, 5 + bob_y], fill=hat_color, outline=INK)
        d.rectangle([4, 1 + bob_y, 11, 4 + bob_y], fill=hat_color, outline=INK)
        d.line([(4, 4 + bob_y), (11, 4 + bob_y)], fill=trim_color)


def _build_player_sheet(out_path: Path) -> None:
    """Build 4x4 walk cycle sheet (128x192 px, frames 32x48): DOWN, UP, LEFT, RIGHT."""
    sheet = Image.new("RGBA", (4 * CHAR_W, 4 * CHAR_H), CLEAR)
    for row_dir in range(4):
        for col_step in range(4):
            frame = Image.new("RGBA", (CHAR_ART_W, CHAR_ART_H), CLEAR)
            _draw_chibi_frame(
                ImageDraw.Draw(frame),
                direction=row_dir,
                step=col_step,
                hat_color=(214, 182, 114, 255),
                hair_color=(62, 42, 30, 255),
                coat_color=(76, 128, 86, 255),
                trim_color=(224, 174, 68, 255),
                pants_color=(84, 72, 58, 255),
                has_net_bag=True,
            )
            sheet.paste(_scale_nearest(frame, CHAR_W, CHAR_H), (col_step * CHAR_W, row_dir * CHAR_H))
    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path, "PNG")


def _build_npc_sheet(out_path: Path) -> None:
    """Build 4x6 NPC sheet (128x288 px): Row 0=Sekar, 1=Bram, 2=Mira, 3=Darmawan, 4=Laksmi, 5=Raka."""
    specs = [
        # hat_color, hair_color, coat_color, trim_color, pants_color
        (None, (48, 34, 28, 255), (176, 88, 62, 255), (242, 206, 112, 255), (112, 74, 48, 255)),         # 0: Bu Sekar
        (None, (216, 214, 208, 255), (144, 102, 62, 255), (232, 216, 178, 255), (72, 62, 54, 255)),      # 1: Pak Bram
        (None, (38, 32, 34, 255), (238, 232, 216, 255), (72, 138, 122, 255), (64, 72, 86, 255)),         # 2: Dr. Mira
        (None, (164, 166, 174, 255), (54, 56, 68, 255), (222, 162, 54, 255), (42, 42, 50, 255)),         # 3: Tuan Darmawan
        (None, (226, 224, 230, 255), (52, 86, 112, 255), (218, 186, 126, 255), (46, 56, 72, 255)),       # 4: Nenek Laksmi
        ((96, 116, 72, 255), (58, 42, 30, 255), (84, 118, 76, 255), (235, 178, 64, 255), (74, 62, 48, 255)),  # 5: Raka Pratama
    ]
    sheet = Image.new("RGBA", (4 * CHAR_W, len(specs) * CHAR_H), CLEAR)
    for npc_idx, spec in enumerate(specs):
        for col_dir in range(4):
            frame = Image.new("RGBA", (CHAR_ART_W, CHAR_ART_H), CLEAR)
            _draw_chibi_frame(
                ImageDraw.Draw(frame),
                direction=col_dir,
                step=0,
                hat_color=spec[0],
                hair_color=spec[1],
                coat_color=spec[2],
                trim_color=spec[3],
                pants_color=spec[4],
                has_net_bag=False,
            )
            sheet.paste(_scale_nearest(frame, CHAR_W, CHAR_H), (col_dir * CHAR_W, npc_idx * CHAR_H))
    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path, "PNG")


def _build_bubbles_sheet(out_path: Path) -> None:
    """Build 4x2 icon/critter sheet (128x64 px, each tile 32x32)."""
    sheet = Image.new("RGBA", (4 * TILE_SIZE_PX, 2 * TILE_SIZE_PX), CLEAR)

    def place_icon(idx: int, fn) -> None:
        img = Image.new("RGBA", (ART_PX, ART_PX), CLEAR)
        fn(ImageDraw.Draw(img))
        tx = (idx % 4) * TILE_SIZE_PX
        ty = (idx // 4) * TILE_SIZE_PX
        sheet.paste(_scale_nearest(img, TILE_SIZE_PX, TILE_SIZE_PX), (tx, ty))

    # 0: Exclamation Bubble `!`
    def draw_alert(d: ImageDraw.ImageDraw) -> None:
        d.rectangle([2, 1, 13, 12], fill=(255, 250, 236, 255), outline=INK)
        d.rectangle([6, 12, 9, 14], fill=(255, 250, 236, 255), outline=INK)
        d.rectangle([7, 3, 8, 8], fill=(208, 56, 44, 255))
        d.rectangle([7, 10, 8, 11], fill=(208, 56, 44, 255))

    place_icon(0, draw_alert)

    # 1: Grass rustle puff
    def draw_rustle(d: ImageDraw.ImageDraw) -> None:
        for lx, ly in [(3, 10), (7, 7), (12, 10)]:
            d.line([(lx, ly), (lx - 1, ly - 4)], fill=(186, 230, 124, 255))
            d.line([(lx, ly), (lx + 2, ly - 3)], fill=(120, 182, 86, 255))

    place_icon(1, draw_rustle)

    # 2: Micro Butterfly
    def draw_bf(d: ImageDraw.ImageDraw) -> None:
        d.ellipse([2, 4, 7, 10], fill=(74, 54, 46, 255), outline=INK)
        d.ellipse([8, 4, 13, 10], fill=(74, 54, 46, 255), outline=INK)
        d.point((4, 8), fill=(224, 78, 72, 255))
        d.point((11, 8), fill=(224, 78, 72, 255))
        d.line([(7, 4), (7, 11)], fill=INK)

    place_icon(2, draw_bf)

    # 3: Micro Beetle
    def draw_beetle(d: ImageDraw.ImageDraw) -> None:
        d.ellipse([4, 5, 11, 12], fill=(124, 56, 36, 255), outline=INK)
        d.line([(7, 2), (8, 5)], fill=INK)
        d.line([(6, 2), (9, 2)], fill=INK)

    place_icon(3, draw_beetle)

    # 4: Micro Orchid Mantis
    def draw_mantis(d: ImageDraw.ImageDraw) -> None:
        d.ellipse([4, 5, 11, 11], fill=(248, 212, 224, 255), outline=INK)
        d.line([(7, 3), (7, 12)], fill=(236, 162, 188, 255))

    place_icon(4, draw_mantis)

    # 5: Micro Firefly
    def draw_firefly(d: ImageDraw.ImageDraw) -> None:
        d.ellipse([3, 3, 12, 12], fill=(252, 236, 124, 110))
        d.rectangle([6, 5, 9, 9], fill=(86, 56, 42, 255), outline=INK)
        d.rectangle([6, 9, 9, 11], fill=(255, 240, 96, 255))

    place_icon(5, draw_firefly)

    # 6: Enter Portal Arrow
    def draw_arrow(d: ImageDraw.ImageDraw) -> None:
        d.polygon([(7, 3), (12, 9), (3, 9)], fill=(244, 198, 92, 255), outline=INK)
        d.rectangle([6, 9, 9, 13], fill=(244, 198, 92, 255), outline=INK)

    place_icon(6, draw_arrow)

    # 7: Inspect Badge `?`
    def draw_question(d: ImageDraw.ImageDraw) -> None:
        d.rectangle([2, 1, 13, 12], fill=(246, 242, 226, 255), outline=INK)
        d.line([(6, 4), (9, 4), (9, 7), (7, 8)], fill=(44, 108, 72, 255))
        d.point((7, 10), fill=(44, 108, 72, 255))

    place_icon(7, draw_question)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path, "PNG")


def _build_valley_hub_map(out_json: Path) -> None:
    """Create the 40x26 tile VALLEY_HUB map connecting Conservatory & 4 biomes."""
    w, h = 40, 26
    ground = [[0 for _ in range(w)] for _ in range(h)]
    decor = [[-1 for _ in range(w)] for _ in range(h)]
    coll = [[0 for _ in range(w)] for _ in range(h)]

    def fill_rect(layer: list[list[int]], x0: int, y0: int, x1: int, y1: int, val: int) -> None:
        for yy in range(max(0, y0), min(h, y1 + 1)):
            for xx in range(max(0, x0), min(w, x1 + 1)):
                layer[yy][xx] = val

    # 1. Outer perimeter oak trees (solid wall)
    for xx in range(w):
        decor[0][xx] = 16
        coll[0][xx] = 1
        decor[h - 1][xx] = 16
        coll[h - 1][xx] = 1
    for yy in range(h):
        decor[yy][0] = 16
        coll[yy][0] = 1
        decor[yy][w - 1] = 16
        coll[yy][w - 1] = 1

    # 2. Region grounds
    # Mossy Hollow (West x=1..11, y=7..18)
    fill_rect(ground, 1, 7, 11, 18, 4)
    # Orchid Mist Ridge (North x=13..26, y=1..6)
    fill_rect(ground, 13, 1, 26, 6, 5)
    # Lantern Marsh (South x=12..27, y=19..24) + Water stream (y=20)
    fill_rect(ground, 12, 19, 27, 24, 6)
    fill_rect(ground, 13, 20, 26, 20, 2)
    fill_rect(coll, 13, 20, 26, 20, 1)
    # Bridge crossing marsh stream at x=18..20
    fill_rect(ground, 18, 20, 20, 20, 3)
    fill_rect(coll, 18, 20, 20, 20, 0)

    # 3. Conservatory Courtyard & Stone Paths
    fill_rect(ground, 15, 11, 25, 15, 7)       # Wooden porch deck
    fill_rect(ground, 18, 6, 20, 19, 1)        # North-South stone Spine
    fill_rect(ground, 11, 12, 29, 13, 1)       # West-East stone Spine

    # Conservatory Glasshouse building (x=17..21, y=7..10)
    fill_rect(decor, 17, 7, 21, 8, 20)
    decor[7][20] = 21
    decor[7][21] = 21
    decor[8][20] = 21
    decor[8][21] = 21
    fill_rect(decor, 17, 9, 21, 10, 22)
    fill_rect(coll, 17, 7, 21, 10, 1)
    decor[10][19] = 13   # Glowing portal doorway
    coll[10][19] = 0

    # Lab & NPC Story Shop cottage (x=22..26, y=8..10)
    fill_rect(decor, 22, 8, 26, 10, 23)
    fill_rect(coll, 22, 8, 26, 10, 1)
    decor[10][24] = 13   # Shop doorway
    coll[10][24] = 0

    # 4. Biome Encounter Patches (walkable)
    # Sunlit Meadow (East x=28..37, y=7..16)
    fill_rect(decor, 29, 8, 36, 10, 8)
    fill_rect(decor, 30, 13, 36, 15, 9)
    decor[9][28] = 16
    coll[9][28] = 1
    decor[15][28] = 16
    coll[15][28] = 1

    # Mossy Hollow (West x=2..10, y=8..17)
    fill_rect(decor, 2, 9, 9, 11, 10)
    fill_rect(decor, 3, 14, 8, 16, 10)
    decor[8][4] = 17
    coll[8][4] = 1
    decor[17][6] = 17
    coll[17][6] = 1

    # Orchid Mist Ridge (North x=14..25, y=1..5)
    fill_rect(decor, 14, 2, 17, 5, 11)
    fill_rect(decor, 21, 2, 25, 5, 11)
    fill_rect(decor, 13, 1, 26, 1, 18)
    fill_rect(coll, 13, 1, 26, 1, 1)

    # Lantern Marsh (South x=14..25, y=21..24)
    fill_rect(decor, 14, 21, 17, 23, 12)
    fill_rect(decor, 21, 21, 25, 23, 12)
    decor[19][17] = 15
    coll[19][17] = 1
    decor[19][21] = 15
    coll[19][21] = 1

    # Amber Canopy (North-East x=28..37, y=1..6) — Bioma ke-5 Kanopi Damar Tua
    fill_rect(ground, 28, 1, 37, 6, 7)
    fill_rect(ground, 26, 4, 28, 5, 1)
    fill_rect(decor, 29, 2, 32, 5, 9)
    fill_rect(decor, 34, 2, 37, 5, 11)
    decor[3][33] = 15
    coll[3][33] = 1

    # Route Signposts (solid props players interact with from front/side)
    sign_spots = [
        ("SIGN_MEADOW", [27, 11], "Padang Semanggi (Timur) — Habitat Penyerbuk Diurnal (Papilio polytes, Charidotella & Xylocopa)"),
        ("SIGN_HOLLOW", [11, 14], "Relung Lumut (Barat) — Habitat Pengurai Kayu Lapuk (Trypoxylus, Dorcus & Cubaris sp.)"),
        ("SIGN_RIDGE", [17, 6], "Punggung Anggrek (Utara) — Lereng Kabut Belalang Anggrek & Kupu Sayap Daun"),
        ("SIGN_MARSH", [17, 18], "Rawa Lentera (Selatan) — Habitat Kunang-kunang Sinkron & Capung Jarum Safir"),
        ("SIGN_CANOPY", [27, 5], "Kanopi Damar Tua (Timur Laut) — Tajuk Hangat Kumbang Permata & Belalang Ranting"),
    ]
    signposts = []
    for sid, (sx, sy), msg in sign_spots:
        decor[sy][sx] = 14
        coll[sy][sx] = 1
        signposts.append({"id": sid, "tile": [sx, sy], "text": msg})

    # Ensure spawn & all portal tiles stay clear & walkable
    coll[13][19] = 0
    coll[10][19] = 0
    coll[10][24] = 0

    payload = {
        "schemaVersion": 1,
        "tileSizePx": TILE_SIZE_PX,
        "maps": {
            "VALLEY_HUB": {
                "displayName": "Lembah Kabut · Konservatori & 5 Bioma",
                "widthTiles": w,
                "heightTiles": h,
                "spawnTile": [19, 13],
                "groundLayer": ground,
                "decorLayer": decor,
                "collisionGrid": coll,
                "portals": [
                    {
                        "id": "DOOR_TERRARIUM",
                        "tile": [19, 10],
                        "targetScene": "res://scenes/screens/TerrariumMain.tscn",
                        "label": "Masuk Rumah Kaca Terarium",
                    },
                    {
                        "id": "DOOR_LAB_SHOP",
                        "tile": [24, 10],
                        "targetScene": "res://scenes/screens/BreedingShop.tscn",
                        "label": "Konter Cerita & Lab Genetika",
                    },
                ],
                "encounterZones": [
                    {
                        "zoneId": "ZONE_MEADOW",
                        "biomeId": "SUNLIT_MEADOW",
                        "rectTiles": [28, 7, 10, 10],
                        "defaultBaitTag": "POLLINATOR",
                    },
                    {
                        "zoneId": "ZONE_HOLLOW",
                        "biomeId": "MOSSY_HOLLOW",
                        "rectTiles": [2, 8, 9, 10],
                        "defaultBaitTag": "DECOMPOSER",
                    },
                    {
                        "zoneId": "ZONE_ORCHID",
                        "biomeId": "ORCHID_MIST_RIDGE",
                        "rectTiles": [14, 2, 12, 4],
                        "defaultBaitTag": "CAMOUFLAGE",
                    },
                    {
                        "zoneId": "ZONE_MARSH",
                        "biomeId": "LANTERN_MARSH",
                        "rectTiles": [14, 21, 12, 4],
                        "defaultBaitTag": "BIOLUMINESCENT",
                    },
                    {
                        "zoneId": "ZONE_CANOPY",
                        "biomeId": "AMBER_CANOPY",
                        "rectTiles": [28, 1, 10, 5],
                        "defaultBaitTag": "CAMOUFLAGE",
                    },
                ],
                "npcSpawns": [
                    {"npcId": "NPC_sekar", "rowIdx": 0, "tile": [27, 13], "facing": "LEFT", "biomeRef": "SUNLIT_MEADOW"},
                    {"npcId": "NPC_bram", "rowIdx": 1, "tile": [12, 11], "facing": "DOWN", "biomeRef": "MOSSY_HOLLOW"},
                    {"npcId": "NPC_mira", "rowIdx": 2, "tile": [16, 7], "facing": "DOWN", "biomeRef": "ORCHID_MIST_RIDGE"},
                    {"npcId": "NPC_darmawan", "rowIdx": 3, "tile": [22, 16], "facing": "UP", "requiresUnlock": True},
                    {"npcId": "NPC_laksmi", "rowIdx": 4, "tile": [20, 19], "facing": "UP", "biomeRef": "LANTERN_MARSH"},
                    {"npcId": "NPC_raka", "rowIdx": 5, "tile": [27, 4], "facing": "LEFT", "biomeRef": "AMBER_CANOPY"},
                ],
                "signposts": signposts,
            }
        },
    }
    out_json.parent.mkdir(parents=True, exist_ok=True)
    out_json.write_text(json.dumps(payload, indent=2, ensure_ascii=False), encoding="utf-8")


def find_workspace_root() -> Path:
    """Find repository workspace root by locating package.json and godot/."""
    current = Path(__file__).resolve()
    for parent in current.parents:
        if (parent / "package.json").exists() and (parent / "godot").exists():
            return parent
    return current.parents[2]


def _build_npc_portraits(char_dir: Path) -> None:
    """Generate clean Bold-Ink parchment cameo WebP portraits for Laksmi, Raka, and Darmawan."""
    char_dir.mkdir(parents=True, exist_ok=True)
    specs = [
        ("NPC_darmawan_cutout.webp", (244, 232, 206, 255), (168, 170, 178, 255), (56, 58, 74, 255), (222, 162, 54, 255), None),
        ("NPC_laksmi_cutout.webp", (226, 238, 236, 255), (226, 224, 232, 255), (52, 86, 112, 255), (218, 186, 126, 255), None),
        ("NPC_raka_cutout.webp", (236, 242, 222, 255), (58, 42, 30, 255), (84, 118, 76, 255), (235, 178, 64, 255), (96, 116, 72, 255)),
    ]
    for fname, bg_col, hair_col, coat_col, trim_col, hat_col in specs:
        canvas = Image.new("RGBA", (320, 320), CLEAR)
        d = ImageDraw.Draw(canvas)
        d.ellipse([16, 16, 304, 304], fill=bg_col, outline=INK, width=8)
        d.chord([44, 178, 276, 332], 180, 360, fill=coat_col, outline=INK, width=7)
        d.polygon([(128, 198), (160, 246), (192, 198)], fill=trim_col, outline=INK)
        d.ellipse([104, 76, 216, 196], fill=(238, 206, 176, 255), outline=INK, width=7)
        d.chord([98, 60, 222, 146], 180, 360, fill=hair_col, outline=INK, width=6)
        if hat_col:
            d.ellipse([78, 78, 242, 110], fill=hat_col, outline=INK, width=6)
            d.chord([106, 46, 214, 108], 180, 360, fill=hat_col, outline=INK, width=6)
        d.ellipse([130, 124, 144, 140], fill=INK)
        d.ellipse([176, 124, 190, 140], fill=INK)
        d.arc([142, 146, 178, 168], 15, 165, fill=INK, width=4)
        canvas.resize((160, 160), Image.Resampling.LANCZOS).save(char_dir / fname, "WEBP", quality=88)


def main() -> None:
    """Build deterministic 32x32 pixel overworld textures and VALLEY_HUB map."""
    root = find_workspace_root()
    pixel_dir = root / "godot" / "assets" / "pixel"
    _build_tileset(pixel_dir / "overworld_tileset.png")
    _build_player_sheet(pixel_dir / "player_naturalist_sheet.png")
    _build_npc_sheet(pixel_dir / "npc_overworld_sheet.png")
    _build_bubbles_sheet(pixel_dir / "wild_critter_bubbles.png")
    _build_npc_portraits(root / "assets" / "sprites" / "characters")
    _build_valley_hub_map(root / "data" / "overworld_maps.json")
    _build_valley_hub_map(root / "godot" / "data" / "overworld_maps.json")
    print("PIXEL_OVERWORLD_ASSETS_BUILT_OK")


if __name__ == "__main__":
    main()
