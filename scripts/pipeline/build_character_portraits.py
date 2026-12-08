"""Generate crisp Citampi-style Bust-Up portraits (*_bust.webp) from full-body character cutouts.

Scans `assets/sprites/characters/*_cutout.webp`, validates that the source artwork is a
genuine high-resolution RGBA illustration (>= MIN_FULLRES_HEIGHT_PX), crops the upper body
(top of hat/hair down to waist/signature props), and renders a uniform 560x600 bottom-aligned
RGBA WebP ready for InkDialogueBox PortraitStage, Lab Counter, Journal cards, and Prologue/Epilogue.
"""

from __future__ import annotations

from pathlib import Path
from PIL import Image

MIN_FULLRES_HEIGHT_PX: int = 400
BUST_CANVAS_W: int = 560
BUST_CANVAS_H: int = 600
BUST_HEIGHT_FRACTION: float = 0.62
TOP_PADDING_PX: int = 16
MAX_CONTENT_W_RATIO: float = 0.94
WEBP_QUALITY: int = 90
TRANSPARENT_BLACK: tuple[int, int, int, int] = (0, 0, 0, 0)


def find_workspace_root() -> Path:
    """Find repository workspace root by locating package.json and godot/."""
    current = Path(__file__).resolve()
    for parent in current.parents:
        if (parent / "package.json").exists() and (parent / "godot").exists():
            return parent
    return current.parents[2]


def generate_bust_portrait(src_path: Path, dst_path: Path) -> bool:
    """Crop upper torso and head from a full-body cutout into a 560x600 RGBA Bust-Up WebP."""
    img = Image.open(src_path).convert("RGBA")
    if img.height < MIN_FULLRES_HEIGHT_PX:
        print(f"SKIP {src_path.name}: height {img.height}px < {MIN_FULLRES_HEIGHT_PX}px (placeholder)")
        return False

    bbox = img.getbbox()
    if bbox is None:
        print(f"SKIP {src_path.name}: empty alpha bounding box")
        return False

    x0, y0, x1, y1 = bbox
    char_h = y1 - y0
    crop_bottom = min(y1, y0 + int(round(char_h * BUST_HEIGHT_FRACTION)))
    upper = img.crop((x0, y0, x1, crop_bottom))

    # Trim horizontal excess transparency cleanly inside upper crop before scaling
    upper_bbox = upper.getbbox()
    if upper_bbox is not None:
        upper = upper.crop(upper_bbox)

    avail_w = BUST_CANVAS_W * MAX_CONTENT_W_RATIO
    avail_h = BUST_CANVAS_H - TOP_PADDING_PX
    scale = min(avail_w / max(1, upper.width), avail_h / max(1, upper.height))
    new_w = max(1, int(round(upper.width * scale)))
    new_h = max(1, int(round(upper.height * scale)))
    resized = upper.resize((new_w, new_h), Image.Resampling.LANCZOS)

    canvas = Image.new("RGBA", (BUST_CANVAS_W, BUST_CANVAS_H), TRANSPARENT_BLACK)
    paste_x = (BUST_CANVAS_W - new_w) // 2
    # Bottom-align so the waist rests flush against dialogue card borders in Citampi stage mode
    paste_y = BUST_CANVAS_H - new_h
    canvas.paste(resized, (paste_x, paste_y), resized)
    canvas.save(dst_path, "WEBP", quality=WEBP_QUALITY)
    print(f"BUILT {dst_path.name}: {dst_path.stat().st_size} bytes ({BUST_CANVAS_W}x{BUST_CANVAS_H})")
    return True


def build_all_bust_portraits(char_dir: Path) -> tuple[int, int]:
    """Build *_bust.webp portraits for every full-resolution *_cutout.webp in char_dir."""
    built = 0
    skipped = 0
    for src in sorted(char_dir.glob("*_cutout.webp")):
        bust_name = src.name.replace("_cutout.webp", "_bust.webp")
        if generate_bust_portrait(src, char_dir / bust_name):
            built += 1
        else:
            skipped += 1
    return built, skipped


def main() -> None:
    """Entry point for CLI bust-up portrait generation."""
    root = find_workspace_root()
    char_dir = root / "assets" / "sprites" / "characters"
    built, skipped = build_all_bust_portraits(char_dir)
    print(f"CHARACTER_BUST_PORTRAITS_DONE: built={built}, skipped={skipped}")


if __name__ == "__main__":
    main()
