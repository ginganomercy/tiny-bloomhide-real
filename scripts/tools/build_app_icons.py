"""Generate high-resolution botanical app icons and splash artwork for The Amber Terrarium.

Produces:
- godot/assets/icons/app_icon_1024.png (Google Play Store high-res icon)
- godot/assets/icons/app_icon_512.png (Boot splash & medium asset)
- godot/assets/icons/app_icon_192.png (Launcher high-DPI asset)
"""

from __future__ import annotations

import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter


def find_workspace_root() -> Path:
    current = Path(__file__).resolve()
    for parent in current.parents:
        if (parent / "package.json").exists() and (parent / "godot").exists():
            return parent
    return current.parents[2]


def create_botanical_app_icon(size: int = 1024) -> Image.Image:
    # 1. Base canvas: warm parchment
    canvas = Image.new("RGBA", (size, size), (246, 241, 225, 255)) # #F6F1E1
    draw = ImageDraw.Draw(canvas)

    center = size / 2.0
    radius = (size * 0.44)

    # 2. Outer golden amber vignette ring
    for ring_offset in range(12):
        r = radius + (ring_offset * 1.5)
        alpha = int(255 * (1.0 - ring_offset / 12.0) * 0.4)
        draw.ellipse(
            [center - r, center - r, center + r, center + r],
            outline=(180, 83, 9, alpha), # #B45309 Amber-700
            width=2,
        )

    # 3. Main medallion: deep warm amber gradient fill
    medallion = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    m_draw = ImageDraw.Draw(medallion)
    m_draw.ellipse(
        [center - radius, center - radius, center + radius, center + radius],
        fill=(254, 243, 199, 255), # #FEF3C7 Amber-100
        outline=(217, 119, 6, 255), # #D97706 Amber-600
        width=int(size * 0.016),
    )

    # Inner decorative dashed ring
    inner_r = radius * 0.92
    m_draw.ellipse(
        [center - inner_r, center - inner_r, center + inner_r, center + inner_r],
        outline=(146, 64, 14, 180), # #92400E Amber-800
        width=int(size * 0.006),
    )

    # Composite medallion onto base canvas
    canvas = Image.alpha_composite(canvas, medallion)

    # 4. Load center insect motif (Jewel Beetle / Chrysochroa fulgens)
    root = find_workspace_root()
    beetle_path = root / "godot" / "assets" / "sprites" / "AMB_01_cutout.webp"
    if not beetle_path.exists():
        beetle_path = root / "godot" / "assets" / "sprites" / "MDW_01_cutout.webp"

    if beetle_path.exists():
        raw_sprite = Image.open(beetle_path).convert("RGBA")
        target_sprite_size = int(size * 0.62)
        # Preserve aspect ratio
        w, h = raw_sprite.size
        scale = target_sprite_size / max(w, h)
        new_w, new_h = int(w * scale), int(h * scale)
        sprite_resized = raw_sprite.resize((new_w, new_h), Image.Resampling.LANCZOS)

        # Soft natural drop shadow under insect
        shadow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        s_draw = ImageDraw.Draw(shadow)
        shadow_box = [
            int(center - new_w / 2 + size * 0.015),
            int(center - new_h / 2 + size * 0.025),
            int(center + new_w / 2 + size * 0.015),
            int(center + new_h / 2 + size * 0.025),
        ]
        s_draw.ellipse(shadow_box, fill=(74, 55, 40, 110))
        shadow = shadow.filter(ImageFilter.GaussianBlur(radius=int(size * 0.02)))
        canvas = Image.alpha_composite(canvas, shadow)

        # Paste insect centered
        paste_x = int(center - new_w / 2)
        paste_y = int(center - new_h / 2)
        canvas.paste(sprite_resized, (paste_x, paste_y), sprite_resized)

    # 5. Botanical foliage corners (watercolor green laurel leaves)
    leaf_canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    l_draw = ImageDraw.Draw(leaf_canvas)

    num_leaves = 16
    for i in range(num_leaves):
        angle = (i / float(num_leaves)) * 2 * math.pi
        lx = center + (radius * 0.96) * math.cos(angle)
        ly = center + (radius * 0.96) * math.sin(angle)
        l_draw.ellipse(
            [lx - size * 0.012, ly - size * 0.012, lx + size * 0.012, ly + size * 0.012],
            fill=(47, 94, 62, 190), # #2F5E3E Sage green
        )

    canvas = Image.alpha_composite(canvas, leaf_canvas)
    return canvas


def main() -> None:
    root = find_workspace_root()
    icon_dir = root / "godot" / "assets" / "icons"
    icon_dir.mkdir(parents=True, exist_ok=True)

    src_icon_dir = root / "assets" / "icons"
    src_icon_dir.mkdir(parents=True, exist_ok=True)

    print("Generating 1024x1024 botanical app icon...")
    icon_1024 = create_botanical_app_icon(1024)
    icon_1024.save(icon_dir / "app_icon_1024.png", format="PNG")
    icon_1024.save(src_icon_dir / "app_icon_1024.png", format="PNG")

    print("Generating 512x512 splash and medium icon...")
    icon_512 = icon_1024.resize((512, 512), Image.Resampling.LANCZOS)
    icon_512.save(icon_dir / "app_icon_512.png", format="PNG")
    icon_512.save(src_icon_dir / "app_icon_512.png", format="PNG")

    print("Generating 192x192 high-DPI launcher icon...")
    icon_192 = icon_1024.resize((192, 192), Image.Resampling.LANCZOS)
    icon_192.save(icon_dir / "app_icon_192.png", format="PNG")
    icon_192.save(src_icon_dir / "app_icon_192.png", format="PNG")

    print("APP_ICONS_GENERATED_OK")


if __name__ == "__main__":
    main()
