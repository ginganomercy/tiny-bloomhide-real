"""Run all Godot headless verification suites recursively with clean reporting."""

from __future__ import annotations

import os
import subprocess
import sys
from pathlib import Path

SUITE_TIMEOUT_SEC: int = 45
GODOT_BIN = os.environ.get("GODOT_BIN", r"C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe")
TEST_GROUP_ORDER: tuple[str, ...] = ("unit", "integration", "pipeline")


def discover_godot_suites(tests_root: Path) -> list[str]:
    """Recursively discover `test_*.gd` suites grouped cleanly by phase directory."""
    discovered: list[str] = []
    for group in TEST_GROUP_ORDER:
        group_dir = tests_root / group
        if not group_dir.is_dir():
            continue
        for script_file in sorted(group_dir.rglob("test_*.gd")):
            discovered.append(script_file.relative_to(tests_root).as_posix())
    return discovered


def main() -> int:
    """Execute each discovered Godot headless verification script and aggregate exit status."""
    workspace = Path(__file__).resolve().parent.parent
    godot_path = workspace / "godot"
    tests_root = godot_path / "scripts" / "tests"

    if not Path(GODOT_BIN).exists():
        print(f"ERROR: Godot binary not found at: {GODOT_BIN}")
        return 1

    suites = discover_godot_suites(tests_root)
    if not suites:
        print(f"ERROR: No test_*.gd suites found under: {tests_root}")
        return 1

    total = len(suites)
    print(f"--- Running {total} Godot Headless Verification Suites ---")

    for idx, script_rel in enumerate(suites, 1):
        script_res = f"res://scripts/tests/{script_rel}"
        print(f"[{idx}/{total}] Running {script_rel}...", flush=True)
        cmd = [GODOT_BIN, "--headless", "--path", str(godot_path), "--script", script_res]
        try:
            res = subprocess.run(cmd, capture_output=True, text=True, timeout=SUITE_TIMEOUT_SEC)
        except subprocess.TimeoutExpired:
            print(f"FAIL: {script_rel} timed out after {SUITE_TIMEOUT_SEC} seconds!", flush=True)
            return 1

        if res.returncode != 0:
            print(f"FAIL: {script_rel} exited with code {res.returncode}", flush=True)
            print("STDOUT:\n" + res.stdout, flush=True)
            print("STDERR:\n" + res.stderr, flush=True)
            return res.returncode

        lines = [line.strip() for line in res.stdout.splitlines() if "_OK" in line]
        if lines:
            print(f"   -> {lines[0]}", flush=True)
        else:
            print(f"   -> PASS ({script_rel})", flush=True)

    print(f"ALL {total} GODOT HEADLESS SUITES PASSED SUCCESSFULLY (0 FAILURES).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
