#!/usr/bin/env python3
"""Backward-compatibility wrapper delegating to scripts/pipeline/build_pixel_overworld_assets.py."""

from __future__ import annotations

from pathlib import Path
import runpy

if __name__ == "__main__":
    runpy.run_path(
        str(Path(__file__).resolve().parent / "pipeline" / "build_pixel_overworld_assets.py"),
        run_name="__main__",
    )
