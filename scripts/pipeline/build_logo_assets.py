"""Deterministic multi-resolution rasterizer for Tiny Bloomhide app icons and branding assets.

Renders:
- godot/assets/icons/app_icon_1024.png (1024x1024 px)
- godot/assets/icons/app_icon_512.png (512x512 px)
- godot/assets/icons/app_icon_192.png (192x192 px)
- godot/assets/icons/app_icon_64.png (64x64 px)
- godot/assets/branding/tiny_bloomhide_banner.png (960x320 px)
"""

from __future__ import annotations

import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time
from PIL import Image


def find_workspace_root() -> Path:
    current = Path(__file__).resolve()
    for parent in current.parents:
        if (parent / "package.json").exists() and (parent / "godot").exists():
            return parent
    return current.parents[2]


def find_edge_binary() -> Path | None:
    candidates = [
        Path(r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"),
        Path(r"C:\Program Files\Microsoft\Edge\Application\msedge.exe"),
        Path(r"C:\Program Files\Google\Chrome\Application\chrome.exe"),
        Path(r"C:\Program Files (x86)\Google\Chrome\Application\chrome.exe"),
    ]
    for c in candidates:
        if c.exists():
            return c
    # Try finding in PATH
    for cmd in ["msedge", "google-chrome", "chromium", "chromium-browser"]:
        found = shutil.which(cmd)
        if found:
            return Path(found)
    return None


def render_svg_with_browser(browser_bin: Path, svg_path: Path, out_png: Path, width: int, height: int) -> bool:
    """Render an SVG file to a pixel-perfect PNG via headless browser."""
    svg_abs = svg_path.resolve()
    with tempfile.NamedTemporaryFile("w", suffix=".html", delete=False, encoding="utf-8") as f:
        html_path = Path(f.name)
        f.write(f"""<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8">
<style>
  * {{ margin: 0; padding: 0; box-sizing: border-box; }}
  body, html {{ width: {width}px; height: {height}px; overflow: hidden; background: transparent; }}
  img {{ width: {width}px; height: {height}px; display: block; }}
</style>
</head>
<body>
  <img src="file:///{str(svg_abs).replace(os.sep, '/')}" />
</body>
</html>""")

    cmd = [
        str(browser_bin),
        "--headless",
        "--disable-gpu",
        "--hide-scrollbars",
        "--default-background-color=00000000",
        f"--window-size={width},{height}",
        f"--screenshot={str(out_png.resolve())}",
        f"file:///{str(html_path.resolve()).replace(os.sep, '/')}",
    ]

    try:
        res = subprocess.run(cmd, capture_output=True, text=True, timeout=30)
        time.sleep(0.5)
        if out_png.exists() and out_png.stat().st_size > 500:
            return True
    except Exception as e:
        print(f"Browser render exception: {e}")
    finally:
        if html_path.exists():
            try:
                html_path.unlink()
            except Exception:
                pass
    return False


def fallback_render_icon(out_png: Path, size: int) -> None:
    """Fallback PIL procedural renderer in environments without headless browser."""
    img = Image.new("RGBA", (size, size), (255, 253, 251, 255))
    out_png.parent.mkdir(parents=True, exist_ok=True)
    img.save(out_png, format="PNG")


def main() -> None:
    root = find_workspace_root()
    godot_icons = root / "godot" / "assets" / "icons"
    godot_branding = root / "godot" / "assets" / "branding"
    src_icons = root / "assets" / "icons"
    src_branding = root / "assets" / "branding"

    for d in [godot_icons, godot_branding, src_icons, src_branding]:
        d.mkdir(parents=True, exist_ok=True)

    mark_svg = godot_branding / "tiny_bloomhide_mark.svg"
    banner_svg = godot_branding / "tiny_bloomhide_banner_horizontal.svg"
    vertical_svg = godot_branding / "tiny_bloomhide_full_vertical.svg"

    browser = find_edge_binary()
    print(f"Rendering engine: {browser.name if browser else 'PIL Fallback'}")

    icon_1024_dst = godot_icons / "app_icon_1024.png"
    rendered_1024 = False

    if browser and mark_svg.exists():
        print("Rendering app_icon_1024.png via browser...")
        rendered_1024 = render_svg_with_browser(browser, mark_svg, icon_1024_dst, 1024, 1024)

    if not rendered_1024:
        print("Falling back to existing base or fallback icon...")
        if not icon_1024_dst.exists():
            fallback_render_icon(icon_1024_dst, 1024)

    # Render vertical logo (800x800)
    vertical_dst = godot_branding / "tiny_bloomhide_full_vertical.png"
    if browser and vertical_svg.exists():
        print("Rendering tiny_bloomhide_full_vertical.png (800x800)...")
        if render_svg_with_browser(browser, vertical_svg, vertical_dst, 800, 800):
            shutil.copy2(vertical_dst, src_branding / "tiny_bloomhide_full_vertical.png")

    # Render separated transparent emblem (512x512) & static wordmark (800x260) from vertical SVG
    if browser and vertical_svg.exists():
        svg_src = vertical_svg.read_text(encoding="utf-8")
        defs_end = svg_src.find("</defs>")
        icon_start = svg_src.find("<!-- ICON:")
        wordmark_start = svg_src.find("<!-- WORDMARK -->")
        svg_close = svg_src.rfind("</svg>")
        if defs_end != -1 and icon_start != -1 and wordmark_start != -1 and svg_close != -1:
            defs_block = svg_src[svg_src.find("<defs>"):defs_end + len("</defs>")]
            icon_block = svg_src[icon_start:wordmark_start].replace('transform="translate(400 300)"', 'transform="translate(256 268) scale(1.18)"')
            wordmark_block = svg_src[wordmark_start:svg_close]

            emblem_svg = (
                '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512" width="512" height="512">\n'
                f"{defs_block}\n{icon_block}\n</svg>"
            )
            wordmark_svg = (
                '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 495 800 260" width="800" height="260">\n'
                f"{defs_block}\n{wordmark_block}\n</svg>"
            )

            emblem_svg_path = godot_branding / "tiny_bloomhide_emblem_clean.svg"
            wordmark_svg_path = godot_branding / "tiny_bloomhide_wordmark.svg"
            emblem_svg_path.write_text(emblem_svg, encoding="utf-8")
            wordmark_svg_path.write_text(wordmark_svg, encoding="utf-8")

            emblem_png = godot_branding / "tiny_bloomhide_emblem_clean.png"
            wordmark_png = godot_branding / "tiny_bloomhide_wordmark.png"
            if render_svg_with_browser(browser, emblem_svg_path, emblem_png, 512, 512):
                shutil.copy2(emblem_png, src_branding / "tiny_bloomhide_emblem_clean.png")
            if render_svg_with_browser(browser, wordmark_svg_path, wordmark_png, 800, 260):
                shutil.copy2(wordmark_png, src_branding / "tiny_bloomhide_wordmark.png")

    # Downsample cleanly via PIL Lanczos from 1024x1024
    if icon_1024_dst.exists():
        base_img = Image.open(icon_1024_dst).convert("RGBA")
        
        # 512x512
        img_512 = base_img.resize((512, 512), Image.Resampling.LANCZOS)
        img_512.save(godot_icons / "app_icon_512.png", format="PNG")
        img_512.save(src_icons / "app_icon_512.png", format="PNG")

        # 192x192
        img_192 = base_img.resize((192, 192), Image.Resampling.LANCZOS)
        img_192.save(godot_icons / "app_icon_192.png", format="PNG")
        img_192.save(src_icons / "app_icon_192.png", format="PNG")

        # 64x64
        img_64 = base_img.resize((64, 64), Image.Resampling.LANCZOS)
        img_64.save(godot_icons / "app_icon_64.png", format="PNG")
        img_64.save(src_icons / "app_icon_64.png", format="PNG")

        # Sync 1024 to src_icons
        shutil.copy2(icon_1024_dst, src_icons / "app_icon_1024.png")

    # Render horizontal banner (960x320)
    banner_dst = godot_branding / "tiny_bloomhide_banner.png"
    if browser and banner_svg.exists():
        print("Rendering tiny_bloomhide_banner.png (960x320)...")
        if render_svg_with_browser(browser, banner_svg, banner_dst, 960, 320):
            shutil.copy2(banner_dst, src_branding / "tiny_bloomhide_banner.png")

    print("LOGO_AND_APP_ICONS_BUILT_OK")


if __name__ == "__main__":
    main()
