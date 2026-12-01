"""Run all Godot headless verification suites sequentially with clean reporting."""

from __future__ import annotations

import os
import subprocess
import sys
from pathlib import Path

GODOT_BIN = os.environ.get("GODOT_BIN", r"C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe")
SUITES = [
    "verify_sprint1_state.gd",
    "verify_sprint3_catalog.gd",
    "verify_sprint4_expedition.gd",
    "verify_sprint5_lab_shop.gd",
    "verify_sprint6_clean_ui.gd",
    "verify_sprint7_pixel_assets.gd",
    "verify_sprint8_movement.gd",
    "verify_sprint9_overworld_encounters.gd",
    "verify_sprint10_npc_world.gd",
    "verify_sprint11_biomes_roster.gd",
    "verify_sprint12_e2e_journey.gd",
    "verify_sprint13_mobile_ux.gd",
    "verify_sprint14_overworld_controls.gd",
    "verify_sprint15_lifecycle.gd",
    "verify_sprint16_performance.gd",
    "verify_sprint17_repo_hygiene.gd",
    "verify_sprint18_store_readiness.gd",
    "verify_cicd_pipeline.gd",
    "verify_sprint19_branding_assets.gd",
    "verify_sprint20_title_screen.gd",
    "verify_sprint21_rebrand_e2e.gd",
    "verify_sprint22_motion_polish.gd",
    "verify_layout_bounds.gd",
]


def main() -> int:
    workspace = Path(__file__).resolve().parent.parent
    godot_path = workspace / "godot"

    if not Path(GODOT_BIN).exists():
        print(f"ERROR: Godot binary not found at: {GODOT_BIN}")
        return 1

    total = len(SUITES)
    print(f"--- Running {total} Godot Headless Verification Suites ---")

    for idx, script_name in enumerate(SUITES, 1):
        script_res = f"res://scripts/tests/{script_name}"
        print(f"[{idx}/{total}] Running {script_name}...", flush=True)
        cmd = [GODOT_BIN, "--headless", "--path", str(godot_path), "--script", script_res]
        try:
            res = subprocess.run(cmd, capture_output=True, text=True, timeout=45)
        except subprocess.TimeoutExpired:
            print(f"FAIL: {script_name} timed out after 45 seconds!", flush=True)
            return 1

        if res.returncode != 0:
            print(f"FAIL: {script_name} exited with code {res.returncode}", flush=True)
            print("STDOUT:\n" + res.stdout, flush=True)
            print("STDERR:\n" + res.stderr, flush=True)
            return res.returncode
        # Filter and print passing badge line
        lines = [line.strip() for line in res.stdout.splitlines() if "_OK" in line]
        if lines:
            print(f"   -> {lines[0]}", flush=True)
        else:
            print(f"   -> PASS ({script_name})", flush=True)

    print(f"ALL {total} GODOT HEADLESS SUITES PASSED SUCCESSFULLY (0 FAILURES).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
