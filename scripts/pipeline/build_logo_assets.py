"""Deterministic SVG modularizer and multi-resolution rasterizer for Tiny Bloomhide branding assets.

Consumes canonical SVGs from ``assets/branding/``:
- ``tiny_bloomhide_mark.svg`` (512x512 app icon)
- ``tiny_bloomhide_full_vertical.svg`` (1000x990 master logo with grouped elements)

Outputs clean metadata-free SVGs, transparent modular PNG layers, Android Adaptive
launcher icons (432x432 FG/BG), Windows multi-resolution ``.ico``, and 1024/512/192/64/32 PNGs
into both ``assets/`` and ``godot/assets/``.
"""

from __future__ import annotations

import copy
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time
import xml.etree.ElementTree as ET
from PIL import Image

SVG_NS = "http://www.w3.org/2000/svg"
ET.register_namespace("", SVG_NS)

ICON_RASTER_SIZES: tuple[int, ...] = (512, 192, 64, 32)
ICO_EMBEDDED_SIZES: list[tuple[int, int]] = [(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)]
ADAPTIVE_CANVAS_PX: int = 432


def find_workspace_root() -> Path:
    """Locate repository root containing both package.json and godot/."""
    current = Path(__file__).resolve()
    for parent in current.parents:
        if (parent / "package.json").exists() and (parent / "godot").exists():
            return parent
    return current.parents[2]


def find_edge_binary() -> Path | None:
    """Locate headless-capable Chromium/Edge binary for crisp SVG-to-PNG rasterization."""
    candidates = [
        Path(r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"),
        Path(r"C:\Program Files\Microsoft\Edge\Application\msedge.exe"),
        Path(r"C:\Program Files\Google\Chrome\Application\chrome.exe"),
        Path(r"C:\Program Files (x86)\Google\Chrome\Application\chrome.exe"),
    ]
    for c in candidates:
        if c.exists():
            return c
    for cmd in ["msedge", "google-chrome", "chromium", "chromium-browser"]:
        found = shutil.which(cmd)
        if found:
            return Path(found)
    return None


def _q(tag: str) -> str:
    return f"{{{SVG_NS}}}{tag}"


def strip_metadata(root: ET.Element) -> ET.Element:
    """Return a deep copy of an SVG XML tree stripped of all <metadata> blocks (such as C2PA manifests)."""
    cleaned = copy.deepcopy(root)
    for parent in cleaned.iter():
        for child in list(parent):
            local_name = child.tag.split("}")[-1].lower()
            if local_name == "metadata":
                parent.remove(child)
    return cleaned


def find_element_by_id(root: ET.Element, target_id: str) -> ET.Element | None:
    """Find an XML element inside the SVG tree by its ``id`` attribute."""
    for elem in root.iter():
        if elem.attrib.get("id") == target_id:
            return elem
    return None


def serialize_svg(svg_root: ET.Element, out_paths: list[Path]) -> None:
    """Serialize an ElementTree SVG document cleanly to one or more target paths."""
    ET.indent(svg_root, space="  ")
    raw = ET.tostring(svg_root, encoding="unicode")
    for out_path in out_paths:
        out_path.parent.mkdir(parents=True, exist_ok=True)
        out_path.write_text(raw + "\n", encoding="utf-8")


def make_svg_shell(view_box: str, width: int, height: int, title_text: str, defs_el: ET.Element) -> ET.Element:
    """Construct a standalone root <svg> element preserving canonical gradient/shape <defs>."""
    svg = ET.Element(_q("svg"), {
        "viewBox": view_box,
        "width": str(width),
        "height": str(height),
    })
    title = ET.SubElement(svg, _q("title"))
    title.text = title_text
    svg.append(copy.deepcopy(defs_el))
    return svg


def build_modular_svgs(root: Path) -> dict[str, Path]:
    """Generate clean modular SVG variants from canonical mark and full-vertical logo SVGs."""
    src_branding = root / "assets" / "branding"
    godot_branding = root / "godot" / "assets" / "branding"
    svg_archive = root / "assets" / "svg"

    mark_src_path = src_branding / "tiny_bloomhide_mark.svg"
    vertical_src_path = src_branding / "tiny_bloomhide_full_vertical.svg"
    if not mark_src_path.exists() or not vertical_src_path.exists():
        raise FileNotFoundError("Canonical mark or full_vertical SVG missing under assets/branding/")

    mark_root = strip_metadata(ET.fromstring(mark_src_path.read_text(encoding="utf-8")))
    vertical_root = strip_metadata(ET.fromstring(vertical_src_path.read_text(encoding="utf-8")))

    # Re-write sanitized canonical SVGs to both assets/ and godot/assets/
    serialize_svg(mark_root, [mark_src_path, godot_branding / "tiny_bloomhide_mark.svg"])
    serialize_svg(
        vertical_root,
        [vertical_src_path, godot_branding / "tiny_bloomhide_full_vertical.svg", svg_archive / "tiny-bloomhide-logo.svg"],
    )

    defs_logo = vertical_root.find(_q("defs"))
    defs_icon = mark_root.find(_q("defs"))
    if defs_logo is None or defs_icon is None:
        raise ValueError("Missing <defs> in canonical Tiny Bloomhide SVGs")

    mascot_el = find_element_by_id(vertical_root, "brand-mascot")
    sparkles_el = find_element_by_id(vertical_root, "brand-sparkles")
    wordmark_el = find_element_by_id(vertical_root, "brand-wordmark")
    icon_mascot_el = find_element_by_id(mark_root, "icon-mascot")
    if mascot_el is None or sparkles_el is None or wordmark_el is None or icon_mascot_el is None:
        raise ValueError("Missing required #brand-* or #icon-mascot group IDs in canonical SVGs")

    outputs: dict[str, Path] = {
        "mark": godot_branding / "tiny_bloomhide_mark.svg",
        "vertical": godot_branding / "tiny_bloomhide_full_vertical.svg",
    }

    # 1. Clean transparent Orchid Mantis emblem (512x512) for floating TitleScreen animation & HUD seals
    emblem_svg = make_svg_shell("0 0 512 512", 512, 512, "Tiny Bloomhide - Clean Emblem", defs_logo)
    emblem_copy = copy.deepcopy(mascot_el)
    emblem_copy.attrib["transform"] = "translate(256 268) scale(1.06)"
    emblem_svg.append(emblem_copy)
    emblem_path = godot_branding / "tiny_bloomhide_emblem_clean.svg"
    serialize_svg(emblem_svg, [src_branding / "tiny_bloomhide_emblem_clean.svg", emblem_path])
    outputs["emblem"] = emblem_path

    # 2. Radial medallion backdrop (512x512)
    medallion_svg = make_svg_shell("0 0 512 512", 512, 512, "Tiny Bloomhide - Medallion Backdrop", defs_logo)
    ET.SubElement(medallion_svg, _q("circle"), {"cx": "256", "cy": "256", "r": "244", "fill": "url(#gBack)"})
    medallion_path = godot_branding / "tiny_bloomhide_medallion_bg.svg"
    serialize_svg(medallion_svg, [src_branding / "tiny_bloomhide_medallion_bg.svg", medallion_path])
    outputs["medallion"] = medallion_path

    # 3. Four golden 4-point sparkles mapped proportionally onto a 512x512 TitleScreen stage
    sparkles_svg = make_svg_shell("0 0 512 512", 512, 512, "Tiny Bloomhide - Golden Sparkles", defs_logo)
    sparkles_wrap = ET.SubElement(sparkles_svg, _q("g"), {"transform": "translate(256 256) scale(0.84) translate(-500 -345)"})
    sparkles_wrap.append(copy.deepcopy(sparkles_el))
    sparkles_path = godot_branding / "tiny_bloomhide_sparkles.svg"
    serialize_svg(sparkles_svg, [src_branding / "tiny_bloomhide_sparkles.svg", sparkles_path])
    outputs["sparkles"] = sparkles_path

    # 4. Crisp vector-path wordmark lockup (TINY + Bloomhide + KECIL · MEKAR · TAK TERLIHAT)
    wordmark_svg = make_svg_shell("70 640 860 330", 860, 330, "Tiny Bloomhide - Wordmark Lockup", defs_logo)
    wordmark_svg.append(copy.deepcopy(wordmark_el))
    wordmark_path = godot_branding / "tiny_bloomhide_wordmark.svg"
    serialize_svg(wordmark_svg, [src_branding / "tiny_bloomhide_wordmark.svg", wordmark_path])
    outputs["wordmark"] = wordmark_path

    # 5. Horizontal banner (960x320) combining medallion + sparkles + mascot on left and wordmark on right
    banner_svg = make_svg_shell("0 0 960 320", 960, 320, "Tiny Bloomhide - Horizontal Banner", defs_logo)
    ET.SubElement(banner_svg, _q("rect"), {
        "width": "960", "height": "320", "rx": "24", "fill": "#FFFCFA",
        "stroke": "#E8348A", "stroke-opacity": "0.22", "stroke-width": "3",
    })
    left_stage = ET.SubElement(banner_svg, _q("g"), {"transform": "translate(172 162) scale(0.45) translate(-500 -345)"})
    left_med = find_element_by_id(vertical_root, "brand-medallion")
    if left_med is not None:
        left_stage.append(copy.deepcopy(left_med))
    left_stage.append(copy.deepcopy(sparkles_el))
    left_stage.append(copy.deepcopy(mascot_el))
    right_stage = ET.SubElement(banner_svg, _q("g"), {"transform": "translate(625 164) scale(0.68) translate(-500 -805)"})
    right_stage.append(copy.deepcopy(wordmark_el))
    banner_path = godot_branding / "tiny_bloomhide_banner_horizontal.svg"
    serialize_svg(banner_svg, [src_branding / "tiny_bloomhide_banner_horizontal.svg", banner_path])
    outputs["banner"] = banner_path

    # 6. Android Adaptive Launcher Foreground & Background (432x432 safe zone)
    adapt_fg_svg = make_svg_shell("0 0 432 432", ADAPTIVE_CANVAS_PX, ADAPTIVE_CANVAS_PX, "Tiny Bloomhide - Adaptive Foreground", defs_icon)
    fg_mascot = copy.deepcopy(icon_mascot_el)
    fg_mascot.attrib["transform"] = "translate(216 222) scale(0.70)"
    adapt_fg_svg.append(fg_mascot)
    adapt_fg_path = godot_branding / "app_icon_adaptive_fg.svg"
    serialize_svg(adapt_fg_svg, [src_branding / "app_icon_adaptive_fg.svg", adapt_fg_path])
    outputs["adaptive_fg"] = adapt_fg_path

    adapt_bg_svg = make_svg_shell("0 0 432 432", ADAPTIVE_CANVAS_PX, ADAPTIVE_CANVAS_PX, "Tiny Bloomhide - Adaptive Background", defs_icon)
    ET.SubElement(adapt_bg_svg, _q("rect"), {"width": "432", "height": "432", "fill": "url(#gBack)"})
    adapt_bg_path = godot_branding / "app_icon_adaptive_bg.svg"
    serialize_svg(adapt_bg_svg, [src_branding / "app_icon_adaptive_bg.svg", adapt_bg_path])
    outputs["adaptive_bg"] = adapt_bg_path

    return outputs


def render_svg_with_browser(browser_bin: Path, svg_path: Path, out_png: Path, width: int, height: int) -> bool:
    """Render an SVG file to a pixel-perfect transparent PNG via headless browser."""
    svg_abs = svg_path.resolve()
    out_png.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile("w", suffix=".html", delete=False, encoding="utf-8") as f:
        html_path = Path(f.name)
        f.write(
            f"""<!DOCTYPE html>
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
</html>"""
        )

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
        subprocess.run(cmd, capture_output=True, text=True, timeout=30)
        time.sleep(0.35)
        if out_png.exists() and out_png.stat().st_size > 400:
            return True
    except Exception as exc:
        print(f"Browser render exception for {svg_path.name}: {exc}")
    finally:
        if html_path.exists():
            try:
                html_path.unlink()
            except OSError:
                pass
    return False


def main() -> None:
    """Build all modular SVGs, multi-resolution PNGs, adaptive layers, and Windows .ico files."""
    root = find_workspace_root()
    godot_icons = root / "godot" / "assets" / "icons"
    godot_branding = root / "godot" / "assets" / "branding"
    src_icons = root / "assets" / "icons"
    src_branding = root / "assets" / "branding"

    for d in (godot_icons, godot_branding, src_icons, src_branding):
        d.mkdir(parents=True, exist_ok=True)

    svgs = build_modular_svgs(root)
    browser = find_edge_binary()
    print(f"Rendering engine: {browser.name if browser else 'Existing raster fallback'}")

    icon_1024_dst = godot_icons / "app_icon_1024.png"
    if browser:
        render_targets: list[tuple[Path, Path, Path, int, int]] = [
            (svgs["mark"], icon_1024_dst, src_icons / "app_icon_1024.png", 1024, 1024),
            (svgs["vertical"], godot_branding / "tiny_bloomhide_full_vertical.png", src_branding / "tiny_bloomhide_full_vertical.png", 800, 792),
            (svgs["emblem"], godot_branding / "tiny_bloomhide_emblem_clean.png", src_branding / "tiny_bloomhide_emblem_clean.png", 512, 512),
            (svgs["medallion"], godot_branding / "tiny_bloomhide_medallion_bg.png", src_branding / "tiny_bloomhide_medallion_bg.png", 512, 512),
            (svgs["sparkles"], godot_branding / "tiny_bloomhide_sparkles.png", src_branding / "tiny_bloomhide_sparkles.png", 512, 512),
            (svgs["wordmark"], godot_branding / "tiny_bloomhide_wordmark.png", src_branding / "tiny_bloomhide_wordmark.png", 860, 330),
            (svgs["banner"], godot_branding / "tiny_bloomhide_banner.png", src_branding / "tiny_bloomhide_banner.png", 960, 320),
            (svgs["adaptive_fg"], godot_icons / "app_icon_adaptive_fg.png", src_icons / "app_icon_adaptive_fg.png", ADAPTIVE_CANVAS_PX, ADAPTIVE_CANVAS_PX),
            (svgs["adaptive_bg"], godot_icons / "app_icon_adaptive_bg.png", src_icons / "app_icon_adaptive_bg.png", ADAPTIVE_CANVAS_PX, ADAPTIVE_CANVAS_PX),
        ]
        for svg_in, godot_out, src_out, w, h in render_targets:
            print(f"Rendering {godot_out.name} ({w}x{h})...")
            if render_svg_with_browser(browser, svg_in, godot_out, w, h):
                shutil.copy2(godot_out, src_out)

    # Downsample crisp raster icon PNGs & multi-size Windows .ico from 1024x1024 master
    if icon_1024_dst.exists():
        base_img = Image.open(icon_1024_dst).convert("RGBA")
        for px in ICON_RASTER_SIZES:
            resized = base_img.resize((px, px), Image.Resampling.LANCZOS)
            resized.save(godot_icons / f"app_icon_{px}.png", format="PNG")
            resized.save(src_icons / f"app_icon_{px}.png", format="PNG")

        ico_godot = godot_icons / "app_icon.ico"
        ico_src = src_icons / "app_icon.ico"
        base_img.save(ico_godot, format="ICO", sizes=ICO_EMBEDDED_SIZES)
        shutil.copy2(ico_godot, ico_src)
        shutil.copy2(icon_1024_dst, src_icons / "app_icon_1024.png")

    print("LOGO_AND_APP_ICONS_BUILT_OK")


if __name__ == "__main__":
    main()
