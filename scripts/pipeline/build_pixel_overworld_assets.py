"""Deterministic pixel-art asset & map seed builder for Sprint 7 Overworld.

Generates crisp nearest-neighbor 32x32 tileset tiles, 32x48 4-direction player/NPC
sprite sheets, 32x32 wild encounter indicator icons, and the VALLEY_HUB 40x26 map JSON
using The Amber Terrarium's cohesive parchment-and-ink botanical palette.
"""

from __future__ import annotations

import json
from pathlib import Path
from PIL import Image, ImageDraw
from build_pixel_chibi_cast import build_chibi_npc_sheet, build_chibi_player_sheet
from build_pixel_world_tileset import build_native_tileset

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


def _build_tileset(out_path: Path) -> None:
    """Build native 32x32 8x3 Citampi-style botanical tile atlas (256x96 px)."""
    build_native_tileset(out_path)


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
    """Build 4x4 native 32x48 Chibi walk cycle sheet (128x192 px): DOWN, UP, LEFT, RIGHT."""
    build_chibi_player_sheet(out_path)


def _build_npc_sheet(out_path: Path) -> None:
    """Build 4x6 native 32x48 Chibi NPC sheet (128x288 px): Sekar, Bram, Mira, Darmawan, Laksmi, Raka."""
    build_chibi_npc_sheet(out_path)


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

    # 7: Heart Event Badge `♥`
    def draw_heart_bubble(d: ImageDraw.ImageDraw) -> None:
        d.rectangle([2, 1, 13, 12], fill=(255, 248, 246, 255), outline=INK)
        d.rectangle([6, 12, 9, 14], fill=(255, 248, 246, 255), outline=INK)
        heart = (232, 74, 102, 255)
        shine = (255, 196, 210, 255)
        for px, py in [
            (5, 4), (6, 4), (9, 4), (10, 4),
            (4, 5), (5, 5), (6, 5), (7, 5), (8, 5), (9, 5), (10, 5), (11, 5),
            (4, 6), (5, 6), (6, 6), (7, 6), (8, 6), (9, 6), (10, 6), (11, 6),
            (5, 7), (6, 7), (7, 7), (8, 7), (9, 7), (10, 7),
            (6, 8), (7, 8), (8, 8), (9, 8),
            (7, 9), (8, 9),
        ]:
            d.point((px, py), fill=heart)
        d.point((5, 5), fill=shine)

    place_icon(7, draw_heart_bubble)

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


def main() -> None:
    """Build deterministic 32x32 pixel overworld textures and VALLEY_HUB map.

    High-detail Bold-Ink Chibi character cutouts in assets/sprites/characters/
    are authored illustrations and intentionally preserved without overwriting.
    """
    root = find_workspace_root()
    pixel_dir = root / "godot" / "assets" / "pixel"
    _build_tileset(pixel_dir / "overworld_tileset.png")
    _build_player_sheet(pixel_dir / "player_naturalist_sheet.png")
    _build_npc_sheet(pixel_dir / "npc_overworld_sheet.png")
    _build_bubbles_sheet(pixel_dir / "wild_critter_bubbles.png")
    _build_valley_hub_map(root / "data" / "overworld_maps.json")
    _build_valley_hub_map(root / "godot" / "data" / "overworld_maps.json")
    print("PIXEL_OVERWORLD_ASSETS_BUILT_OK")


if __name__ == "__main__":
    main()
