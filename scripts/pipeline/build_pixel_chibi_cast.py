"""Hand-crafted native 32x48 Pixel Chibi character renderer for VALLEY_HUB Overworld.

Draws crisp 1:1 32x48 RPG Chibi sprites (4x pixel density vs old 16x24 boxes) while keeping exact
atlas dimensions validated by test_pixel_assets.gd (128x192 Player, 128x288 NPCs).
Each character matches their Citampi Bold-Ink bust portrait silhouettes, hairstyles, outfits, and props.
"""

from __future__ import annotations

from pathlib import Path
from PIL import Image, ImageDraw

CHAR_W: int = 32
CHAR_H: int = 48
INK: tuple[int, int, int, int] = (43, 33, 24, 255)
INK_WARM: tuple[int, int, int, int] = (68, 48, 36, 255)
WHITE: tuple[int, int, int, int] = (255, 250, 242, 255)
CLEAR: tuple[int, int, int, int] = (0, 0, 0, 0)
SHADOW: tuple[int, int, int, int] = (43, 33, 24, 88)


def _draw_legs(
    d: ImageDraw.ImageDraw,
    direction: int,
    step: int,
    bob_y: int,
    pants: tuple[int, int, int, int],
    shoes: tuple[int, int, int, int],
    is_skirt: bool = False,
) -> None:
    stride_l = -1 if step == 1 else (1 if step == 3 else 0)
    stride_r = -stride_l
    if is_skirt and direction in (0, 1):
        d.rectangle([10, 36 + bob_y, 21, 41 + bob_y], fill=pants, outline=INK)
        d.rectangle([11, 41 + bob_y, 14, 43 + bob_y + max(0, stride_l)], fill=shoes, outline=INK)
        d.rectangle([17, 41 + bob_y, 20, 43 + bob_y + max(0, stride_r)], fill=shoes, outline=INK)
        return

    if direction in (0, 1):
        # Two neat chibi legs + boots
        d.rectangle([11, 36 + bob_y, 15, 41 + bob_y + stride_l], fill=pants, outline=INK)
        d.rectangle([16, 36 + bob_y, 20, 41 + bob_y + stride_r], fill=pants, outline=INK)
        d.rectangle([11, 40 + bob_y + stride_l, 15, 43 + bob_y + stride_l], fill=shoes, outline=INK)
        d.rectangle([16, 40 + bob_y + stride_r, 20, 43 + bob_y + stride_r], fill=shoes, outline=INK)
    else:
        shift = stride_l * 2
        if is_skirt:
            d.rectangle([11, 36 + bob_y, 20, 41 + bob_y], fill=pants, outline=INK)
        d.rectangle([13 - shift, 38 + bob_y, 17 - shift, 43 + bob_y], fill=shoes, outline=INK)
        d.rectangle([13 + shift, 36 + bob_y, 18 + shift, 42 + bob_y], fill=pants, outline=INK)
        d.rectangle([13 + shift, 41 + bob_y, 18 + shift, 44 + bob_y], fill=shoes, outline=INK)


def _draw_chibi_head_base(
    d: ImageDraw.ImageDraw,
    direction: int,
    bob_y: int,
    skin: tuple[int, int, int, int],
    skin_shade: tuple[int, int, int, int],
    blush: tuple[int, int, int, int],
    hair: tuple[int, int, int, int],
    hair_hi: tuple[int, int, int, int],
    eye_col: tuple[int, int, int, int] = (54, 34, 24, 255),
) -> None:
    # Rounded chibi head y=8..25, x=8..23 (16x18 rounded silhouette)
    d.rounded_rectangle([8, 8 + bob_y, 23, 25 + bob_y], radius=5, fill=skin, outline=INK)
    # Soft jawline chin shading
    d.line([(11, 24 + bob_y), (20, 24 + bob_y)], fill=skin_shade)

    if direction == 0:  # DOWN
        # Ears
        d.rectangle([7, 16 + bob_y, 8, 20 + bob_y], fill=skin_shade, outline=INK)
        d.rectangle([23, 16 + bob_y, 24, 20 + bob_y], fill=skin_shade, outline=INK)
        # Crown hair & side framing locks
        d.rounded_rectangle([8, 7 + bob_y, 23, 13 + bob_y], radius=3, fill=hair, outline=INK)
        d.line([(10, 9 + bob_y), (20, 9 + bob_y)], fill=hair_hi)
        d.rectangle([8, 12 + bob_y, 9, 17 + bob_y], fill=hair)
        d.rectangle([22, 12 + bob_y, 23, 17 + bob_y], fill=hair)
        # Big sparkly 2x3 chibi eyes + white catchlight
        for ex in (11, 19):
            d.rectangle([ex, 16 + bob_y, ex + 1, 19 + bob_y], fill=eye_col)
            d.point((ex, 16 + bob_y), fill=WHITE)
        # Cheek blush & cute smile
        d.line([(9, 20 + bob_y), (10, 20 + bob_y)], fill=blush)
        d.line([(21, 20 + bob_y), (22, 20 + bob_y)], fill=blush)
        d.line([(14, 21 + bob_y), (17, 21 + bob_y)], fill=INK_WARM)

    elif direction == 1:  # UP
        d.rounded_rectangle([8, 7 + bob_y, 23, 24 + bob_y], radius=5, fill=hair, outline=INK)
        d.line([(11, 10 + bob_y), (20, 10 + bob_y)], fill=hair_hi)
        d.line([(12, 13 + bob_y), (19, 13 + bob_y)], fill=hair_hi)

    elif direction == 2:  # LEFT
        d.rounded_rectangle([9, 8 + bob_y, 23, 25 + bob_y], radius=4, fill=skin, outline=INK)
        d.rounded_rectangle([9, 7 + bob_y, 23, 13 + bob_y], radius=3, fill=hair, outline=INK)
        d.rectangle([15, 11 + bob_y, 23, 22 + bob_y], fill=hair, outline=INK)
        d.rectangle([11, 16 + bob_y, 12, 19 + bob_y], fill=eye_col)
        d.point((11, 16 + bob_y), fill=WHITE)
        d.line([(12, 20 + bob_y), (13, 20 + bob_y)], fill=blush)
        d.rectangle([16, 16 + bob_y, 18, 19 + bob_y], fill=skin_shade)  # ear

    else:  # RIGHT
        d.rounded_rectangle([8, 8 + bob_y, 22, 25 + bob_y], radius=4, fill=skin, outline=INK)
        d.rounded_rectangle([8, 7 + bob_y, 22, 13 + bob_y], radius=3, fill=hair, outline=INK)
        d.rectangle([8, 11 + bob_y, 16, 22 + bob_y], fill=hair, outline=INK)
        d.rectangle([19, 16 + bob_y, 20, 19 + bob_y], fill=eye_col)
        d.point((19, 16 + bob_y), fill=WHITE)
        d.line([(18, 20 + bob_y), (19, 20 + bob_y)], fill=blush)
        d.rectangle([13, 16 + bob_y, 15, 19 + bob_y], fill=skin_shade)  # ear


def _draw_torso_base(
    d: ImageDraw.ImageDraw,
    direction: int,
    step: int,
    bob_y: int,
    shirt: tuple[int, int, int, int],
    vest: tuple[int, int, int, int],
    skin: tuple[int, int, int, int],
) -> None:
    arm_swing = -1 if step == 1 else (1 if step == 3 else 0)
    if direction in (0, 1):
        d.rounded_rectangle([9, 25 + bob_y, 22, 37 + bob_y], radius=3, fill=vest, outline=INK)
        if direction == 0:
            d.polygon([(13, 25 + bob_y), (18, 25 + bob_y), (15, 31 + bob_y)], fill=shirt)
        # Arms
        d.rectangle([6, 26 + bob_y + arm_swing, 9, 34 + bob_y + arm_swing], fill=shirt, outline=INK)
        d.rectangle([7, 34 + bob_y + arm_swing, 9, 36 + bob_y + arm_swing], fill=skin, outline=INK)
        d.rectangle([22, 26 + bob_y - arm_swing, 25, 34 + bob_y - arm_swing], fill=shirt, outline=INK)
        d.rectangle([22, 34 + bob_y - arm_swing, 24, 36 + bob_y - arm_swing], fill=skin, outline=INK)
    else:
        d.rounded_rectangle([10, 25 + bob_y, 21, 37 + bob_y], radius=3, fill=vest, outline=INK)
        ax = 14 + arm_swing
        d.rectangle([ax, 27 + bob_y, ax + 3, 34 + bob_y], fill=shirt, outline=INK)
        d.rectangle([ax, 34 + bob_y, ax + 3, 36 + bob_y], fill=skin, outline=INK)


def _draw_player_chibi(d: ImageDraw.ImageDraw, direction: int, step: int) -> None:
    bob = 1 if step in (1, 3) else 0
    d.ellipse([8, 42, 23, 46], fill=SHADOW)
    _draw_legs(d, direction, step, bob, (92, 114, 86, 255), (108, 72, 46, 255))
    skin = (232, 184, 142, 255)
    _draw_torso_base(d, direction, step, bob, (246, 240, 222, 255), (126, 158, 108, 255), skin)
    # Brown satchel strap & satchel pouch
    if direction == 0:
        d.line([(11, 25 + bob), (20, 35 + bob)], fill=(138, 86, 48, 255), width=2)
        d.rectangle([19, 32 + bob, 23, 37 + bob], fill=(154, 98, 56, 255), outline=INK)
    elif direction == 1:
        # Insect catching net strapped across back
        d.line([(10, 38 + bob), (22, 18 + bob)], fill=(168, 122, 68, 255), width=2)
        d.ellipse([19, 13 + bob, 25, 19 + bob], fill=(242, 236, 218, 220), outline=INK)
    _draw_chibi_head_base(d, direction, bob, skin, (206, 152, 112, 255), (234, 128, 116, 255), (56, 40, 32, 255), (94, 68, 52, 255))
    # Explorer wide straw hat with pink orchid pin
    straw = (224, 188, 116, 255)
    band = (128, 92, 54, 255)
    d.rounded_rectangle([4, 9 + bob, 27, 13 + bob], radius=2, fill=straw, outline=INK)
    d.rounded_rectangle([8, 3 + bob, 23, 10 + bob], radius=3, fill=straw, outline=INK)
    d.line([(8, 9 + bob), (23, 9 + bob)], fill=band, width=2)
    if direction in (0, 2, 3):
        fx = 19 if direction != 2 else 11
        d.rectangle([fx - 1, 6 + bob, fx + 2, 9 + bob], fill=(242, 146, 178, 255), outline=INK)
        d.point((fx, 7 + bob), fill=(252, 222, 108, 255))


def _draw_sekar_chibi(d: ImageDraw.ImageDraw, direction: int) -> None:
    d.ellipse([8, 42, 23, 46], fill=SHADOW)
    _draw_legs(d, direction, 0, 0, (176, 88, 56, 255), (104, 62, 40, 255), is_skirt=True)
    skin = (232, 184, 148, 255)
    _draw_torso_base(d, direction, 0, 0, (198, 98, 62, 255), (198, 98, 62, 255), skin)
    if direction == 0:
        # Cream floral apron + small flower basket held in front
        d.rectangle([11, 27, 20, 38], fill=(248, 240, 222, 255), outline=INK)
        d.point((15, 30), fill=(92, 142, 74, 255))
        d.point((17, 32), fill=(232, 126, 78, 255))
        d.rounded_rectangle([12, 33, 21, 39], radius=2, fill=(198, 146, 82, 255), outline=INK)
        d.point((14, 33), fill=(248, 194, 62, 255))
        d.point((18, 33), fill=(244, 108, 68, 255))
    _draw_chibi_head_base(d, direction, 0, skin, (206, 152, 118, 255), (236, 118, 108, 255), (62, 44, 36, 255), (96, 72, 58, 255))
    # Wavy shoulder curls + signature daisy hairclip
    if direction in (0, 1):
        d.rectangle([7, 13, 9, 28], fill=(62, 44, 36, 255), outline=INK)
        d.rectangle([22, 13, 24, 28], fill=(62, 44, 36, 255), outline=INK)
    if direction != 3:
        d.rectangle([8, 10, 11, 13], fill=WHITE, outline=INK)
        d.point((9, 11), fill=(246, 204, 68, 255))


def _draw_bram_chibi(d: ImageDraw.ImageDraw, direction: int) -> None:
    d.ellipse([8, 42, 23, 46], fill=SHADOW)
    _draw_legs(d, direction, 0, 0, (78, 68, 58, 255), (86, 56, 36, 255))
    skin = (228, 182, 146, 255)
    _draw_torso_base(d, direction, 0, 0, (204, 156, 76, 255), (146, 98, 58, 255), skin)
    if direction == 0:
        # Leather apron + tiny glowing moss glass jar held cleanly
        d.rectangle([11, 27, 20, 37], fill=(146, 98, 58, 255), outline=INK)
        d.rectangle([12, 31, 18, 36], fill=(186, 224, 214, 255), outline=INK)
        d.rectangle([13, 33, 17, 35], fill=(92, 166, 76, 255))
    _draw_chibi_head_base(d, direction, 0, skin, (202, 154, 118, 255), (224, 142, 128, 255), (208, 206, 200, 255), (238, 236, 230, 255))
    # Fluffy white beard & mustache
    if direction == 0:
        d.rounded_rectangle([9, 20, 22, 27], radius=3, fill=(224, 222, 216, 255), outline=INK)
        d.line([(13, 21), (18, 21)], fill=INK_WARM)
    elif direction == 2:
        d.rectangle([9, 20, 16, 26], fill=(224, 222, 216, 255), outline=INK)
    elif direction == 3:
        d.rectangle([15, 20, 22, 26], fill=(224, 222, 216, 255), outline=INK)


def _draw_mira_chibi(d: ImageDraw.ImageDraw, direction: int) -> None:
    d.ellipse([8, 42, 23, 46], fill=SHADOW)
    _draw_legs(d, direction, 0, 0, (72, 76, 86, 255), (96, 66, 44, 255))
    skin = (224, 176, 134, 255)
    _draw_torso_base(d, direction, 0, 0, (246, 242, 228, 255), (128, 148, 92, 255), skin)
    if direction == 0:
        # Field vest pockets + open brown field journal
        d.rectangle([11, 31, 14, 34], fill=(104, 122, 72, 255))
        d.rectangle([17, 31, 20, 34], fill=(104, 122, 72, 255))
        d.rectangle([5, 29, 10, 35], fill=(138, 94, 56, 255), outline=INK)
    _draw_chibi_head_base(d, direction, 0, skin, (198, 148, 108, 255), (228, 128, 118, 255), (62, 44, 34, 255), (96, 72, 54, 255))
    # Side-bun + crisp green leaf hairpin
    if direction in (0, 1, 3):
        d.ellipse([21, 14, 26, 21], fill=(62, 44, 34, 255), outline=INK)
        d.line([(23, 13), (26, 11)], fill=(96, 166, 78, 255), width=2)
    # Round spectacles on DOWN/side
    if direction == 0:
        d.rectangle([10, 15, 14, 19], outline=(68, 52, 42, 255))
        d.rectangle([17, 15, 21, 19], outline=(68, 52, 42, 255))
        d.line([(14, 17), (17, 17)], fill=(68, 52, 42, 255))


def _draw_darmawan_chibi(d: ImageDraw.ImageDraw, direction: int) -> None:
    d.ellipse([8, 42, 23, 46], fill=SHADOW)
    _draw_legs(d, direction, 0, 0, (46, 52, 68, 255), (54, 40, 34, 255))
    skin = (224, 176, 136, 255)
    _draw_torso_base(d, direction, 0, 0, (46, 52, 68, 255), (46, 52, 68, 255), skin)
    if direction == 0:
        # Cream collar, amber silk tie, gold pin & brass pocket watch
        d.polygon([(13, 25), (18, 25), (15, 30)], fill=WHITE)
        d.line([(15, 27), (15, 33)], fill=(218, 160, 52, 255), width=2)
        d.point((19, 28), fill=(236, 186, 68, 255))
        d.ellipse([6, 30, 10, 34], fill=(228, 178, 62, 255), outline=INK)
    _draw_chibi_head_base(d, direction, 0, skin, (196, 148, 112, 255), (218, 148, 128, 255), (108, 114, 124, 255), (182, 188, 198, 255))
    if direction == 0:
        # Rectangular tortoiseshell spectacles & mustache/goatee
        d.rectangle([10, 15, 14, 19], outline=(108, 66, 34, 255))
        d.rectangle([17, 15, 21, 19], outline=(108, 66, 34, 255))
        d.line([(13, 21), (18, 21)], fill=(96, 102, 112, 255))
        d.line([(14, 23), (17, 23)], fill=(96, 102, 112, 255))


def _draw_laksmi_chibi(d: ImageDraw.ImageDraw, direction: int) -> None:
    d.ellipse([8, 42, 23, 46], fill=SHADOW)
    _draw_legs(d, direction, 0, 0, (38, 86, 102, 255), (72, 52, 40, 255), is_skirt=True)
    skin = (224, 178, 138, 255)
    _draw_torso_base(d, direction, 0, 0, (44, 102, 120, 255), (44, 102, 120, 255), skin)
    if direction == 0:
        # Gold embroidered kebaya lapel + glowing green marsh lantern in hand
        d.line([(14, 26), (14, 37)], fill=(224, 188, 112, 255))
        d.line([(17, 26), (17, 37)], fill=(224, 188, 112, 255))
        d.rectangle([20, 32, 25, 39], fill=(148, 232, 178, 255), outline=INK)
        d.line([(21, 32), (24, 32)], fill=(186, 142, 72, 255))
    _draw_chibi_head_base(d, direction, 0, skin, (196, 150, 112, 255), (232, 122, 114, 255), (210, 212, 216, 255), (244, 246, 248, 255))
    # Back silver bun & pink lotus hair accessory
    if direction in (0, 1, 2):
        d.ellipse([6, 12, 11, 18], fill=(210, 212, 216, 255), outline=INK)
        d.rectangle([7, 10, 10, 12], fill=(246, 196, 186, 255), outline=INK)


def _draw_raka_chibi(d: ImageDraw.ImageDraw, direction: int) -> None:
    d.ellipse([8, 42, 23, 46], fill=SHADOW)
    _draw_legs(d, direction, 0, 0, (92, 78, 60, 255), (76, 54, 38, 255))
    skin = (212, 158, 114, 255)
    _draw_torso_base(d, direction, 0, 0, (242, 236, 218, 255), (124, 146, 94, 255), skin)
    if direction in (0, 2, 3):
        # DSLR Camera with telephoto lens across chest
        d.line([(11, 25), (19, 31)], fill=(144, 92, 52, 255))
        d.rectangle([10, 30, 17, 35], fill=(64, 68, 76, 255), outline=INK)
        d.rectangle([11, 31, 14, 34], fill=(142, 178, 166, 255), outline=INK)
    _draw_chibi_head_base(d, direction, 0, skin, (186, 134, 92, 255), (222, 124, 106, 255), (68, 46, 34, 255), (104, 72, 54, 255))
    # Explorer safari hat
    hat = (158, 166, 128, 255)
    d.rounded_rectangle([5, 9, 26, 12], radius=2, fill=hat, outline=INK)
    d.rounded_rectangle([9, 4, 22, 10], radius=3, fill=hat, outline=INK)
    d.line([(9, 9), (22, 9)], fill=(94, 104, 72, 255), width=2)


def build_chibi_player_sheet(out_path: Path) -> None:
    """Build 128x192 native 32x48 4-direction x 4-frame walk sheet for Player_naturalist."""
    sheet = Image.new("RGBA", (4 * CHAR_W, 4 * CHAR_H), CLEAR)
    for row_dir in range(4):
        for col_step in range(4):
            frame = Image.new("RGBA", (CHAR_W, CHAR_H), CLEAR)
            _draw_player_chibi(ImageDraw.Draw(frame), row_dir, col_step)
            sheet.paste(frame, (col_step * CHAR_W, row_dir * CHAR_H))
    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path, "PNG")


def build_chibi_npc_sheet(out_path: Path) -> None:
    """Build 128x288 native 32x48 4-direction x 6-NPC sheet with custom silhouettes & props."""
    drawers = [
        _draw_sekar_chibi,
        _draw_bram_chibi,
        _draw_mira_chibi,
        _draw_darmawan_chibi,
        _draw_laksmi_chibi,
        _draw_raka_chibi,
    ]
    sheet = Image.new("RGBA", (4 * CHAR_W, len(drawers) * CHAR_H), CLEAR)
    for npc_idx, drawer_fn in enumerate(drawers):
        for col_dir in range(4):
            frame = Image.new("RGBA", (CHAR_W, CHAR_H), CLEAR)
            drawer_fn(ImageDraw.Draw(frame), col_dir)
            sheet.paste(frame, (col_dir * CHAR_W, npc_idx * CHAR_H))
    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path, "PNG")
