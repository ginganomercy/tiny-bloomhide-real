#!/usr/bin/env python3
"""Configure Godot Android export settings, signing credentials, and Gradle build templates.

This script replaces inline YAML heredocs in GitHub Actions workflows with a strictly typed,
idempotent CLI that can be unit-tested independently.
"""

from __future__ import annotations

import argparse
from dataclasses import dataclass
from pathlib import Path
import re
import shutil
import stat
import sys
import zipfile

ANDROID_PRESET_SECTIONS: tuple[str, ...] = ("[preset.1.options]", "[preset.2.options]")
ANDROID_SOURCE_ZIP_NAME: str = "android_source.zip"
BUILD_VERSION_FILENAME: str = ".build_version"
GDIGNORE_FILENAME: str = ".gdignore"
GRADLE_WRAPPER_FILENAME: str = "gradlew"
GRADLEW_EXECUTABLE_MODE: int = (
    stat.S_IRWXU | stat.S_IRGRP | stat.S_IXGRP | stat.S_IROTH | stat.S_IXOTH
)
KEYSTORE_OPTION_PREFIXES: tuple[str, ...] = (
    "keystore/release=",
    "keystore/release_user=",
    "keystore/release_password=",
)


@dataclass(frozen=True)
class AndroidExportConfig:
    """Resolved parameters required to configure Godot headless Android exports."""

    godot_version: str
    project_dir: Path
    config_dir: Path
    templates_dir: Path
    keystore_path: Path
    key_alias: str
    key_pass: str
    sdk_dir: Path
    jdk_dir: Path
    prepare_gradle: bool


def escape_godot_string(value: str) -> str:
    """Escape backslashes and double quotes for Godot .cfg/.tres string literals."""
    return value.replace("\\", "\\\\").replace('"', '\\"')


def derive_editor_settings_filename(godot_version: str) -> str:
    """Derive Godot's major.minor editor settings filename (e.g. 4.7.2 -> editor_settings-4.7.tres)."""
    match = re.match(r"^(\d+)\.(\d+)(?:\.\d+)?$", godot_version.strip())
    if match is None:
        raise ValueError(f"Unsupported Godot version format: {godot_version!r}")
    major, minor = match.groups()
    return f"editor_settings-{major}.{minor}.tres"


def write_editor_settings(config: AndroidExportConfig) -> Path:
    """Write Godot EditorSettings resource containing Android SDK, JDK, and debug keystore paths."""
    config.config_dir.mkdir(parents=True, exist_ok=True)
    settings_path = config.config_dir / derive_editor_settings_filename(config.godot_version)

    sdk_dir = escape_godot_string(config.sdk_dir.as_posix())
    jdk_dir = escape_godot_string(config.jdk_dir.as_posix())
    keystore_path = escape_godot_string(config.keystore_path.as_posix())
    key_pass = escape_godot_string(config.key_pass)
    key_alias = escape_godot_string(config.key_alias)

    content = (
        '[gd_resource type="EditorSettings" format=3]\n\n'
        "[resource]\n"
        f'export/android/android_sdk_path = "{sdk_dir}"\n'
        f'export/android/java_sdk_path = "{jdk_dir}"\n'
        f'export/android/debug_keystore = "{keystore_path}"\n'
        f'export/android/debug_keystore_pass = "{key_pass}"\n'
        f'export/android/debug_keystore_user = "{key_alias}"\n'
    )
    settings_path.write_text(content, encoding="utf-8")
    return settings_path


def _upsert_section_keystore(
    section_body: str, keystore_lines: tuple[str, str, str]
) -> str:
    """Replace existing keystore/release* lines in a preset section or prepend them cleanly."""
    filtered_lines = [
        line
        for line in section_body.splitlines()
        if not line.strip().startswith(KEYSTORE_OPTION_PREFIXES)
    ]
    # Preserve leading blank separator after the section header while eliminating stale blanks.
    while filtered_lines and filtered_lines[0].strip() == "":
        filtered_lines.pop(0)
    rebuilt_lines = ["", *keystore_lines, *filtered_lines]
    return "\n".join(rebuilt_lines) + "\n"


def inject_release_keystore_into_presets(
    presets_path: Path,
    keystore_path: Path,
    key_alias: str,
    key_pass: str,
    sections: tuple[str, ...] = ANDROID_PRESET_SECTIONS,
) -> None:
    """Idempotently configure release keystore entries on Android presets in export_presets.cfg."""
    if not presets_path.is_file():
        raise FileNotFoundError(f"export_presets.cfg not found at: {presets_path}")

    escaped_keystore = escape_godot_string(keystore_path.as_posix())
    escaped_alias = escape_godot_string(key_alias)
    escaped_pass = escape_godot_string(key_pass)

    keystore_lines = (
        f'keystore/release="{escaped_keystore}"',
        f'keystore/release_user="{escaped_alias}"',
        f'keystore/release_password="{escaped_pass}"',
    )

    lines = presets_path.read_text(encoding="utf-8").splitlines()
    section_indices: list[tuple[int, str]] = [
        (idx, line.strip())
        for idx, line in enumerate(lines)
        if line.strip().startswith("[") and line.strip().endswith("]")
    ]

    updated_chunks: list[str] = []
    cursor = 0
    for idx, header in section_indices:
        if idx > cursor:
            updated_chunks.append("\n".join(lines[cursor:idx]))
        # Find end of this section before the next header or EOF.
        next_idx = len(lines)
        for cand_idx, _ in section_indices:
            if cand_idx > idx:
                next_idx = cand_idx
                break

        updated_chunks.append(header)
        body = "\n".join(lines[idx + 1 : next_idx])
        if header in sections:
            updated_chunks.append(_upsert_section_keystore(body, keystore_lines).rstrip("\n"))
        else:
            updated_chunks.append(body)
        cursor = next_idx

    if cursor < len(lines):
        updated_chunks.append("\n".join(lines[cursor:]))

    presets_path.write_text("\n".join(updated_chunks).rstrip() + "\n", encoding="utf-8")


def prepare_gradle_build_template(
    project_dir: Path, templates_dir: Path, godot_version: str
) -> Path:
    """Extract Godot's android_source.zip into res://android/build with .build_version and .gdignore."""
    source_zip = templates_dir / ANDROID_SOURCE_ZIP_NAME
    if not source_zip.is_file():
        raise FileNotFoundError(
            f"Godot Android source template missing at '{source_zip}'. "
            "Ensure export templates are installed before enabling Gradle builds."
        )

    android_root = project_dir / "android"
    build_dir = android_root / "build"

    if build_dir.exists():
        shutil.rmtree(build_dir)

    build_dir.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(source_zip, "r") as archive:
        archive.extractall(build_dir)

    (android_root / BUILD_VERSION_FILENAME).write_text(
        f"{godot_version.strip()}.stable\n", encoding="utf-8"
    )
    (build_dir / GDIGNORE_FILENAME).write_text("\n", encoding="utf-8")

    gradlew_path = build_dir / GRADLE_WRAPPER_FILENAME
    if gradlew_path.is_file():
        gradlew_path.chmod(GRADLEW_EXECUTABLE_MODE)

    return build_dir


def parse_args(argv: list[str] | None = None) -> AndroidExportConfig:
    """Parse and validate CLI arguments into an immutable AndroidExportConfig instance."""
    parser = argparse.ArgumentParser(
        description="Configure Godot headless Android export settings and optional Gradle template."
    )
    parser.add_argument("--godot-version", required=True, help="Godot version (e.g. 4.7.2)")
    parser.add_argument(
        "--project-dir",
        type=Path,
        default=Path("godot"),
        help="Path to the Godot project directory (default: godot)",
    )
    parser.add_argument(
        "--config-dir",
        type=Path,
        default=Path.home() / ".config" / "godot",
        help="Path to Godot user config directory (default: ~/.config/godot)",
    )
    parser.add_argument(
        "--templates-dir",
        type=Path,
        default=None,
        help="Path to versioned Godot export templates directory",
    )
    parser.add_argument("--keystore-path", type=Path, required=True, help="Path to Android keystore")
    parser.add_argument("--key-alias", required=True, help="Android signing key alias")
    parser.add_argument("--key-pass", required=True, help="Android signing keystore/key password")
    parser.add_argument("--sdk-dir", type=Path, required=True, help="Android SDK root directory")
    parser.add_argument("--jdk-dir", type=Path, required=True, help="Java JDK 17 root directory")
    parser.add_argument(
        "--prepare-gradle",
        action="store_true",
        help="Extract android_source.zip into godot/android/build for AAB/Gradle builds",
    )

    parsed = parser.parse_args(argv)
    templates_dir: Path = (
        parsed.templates_dir
        if parsed.templates_dir is not None
        else Path.home()
        / ".local"
        / "share"
        / "godot"
        / "export_templates"
        / f"{parsed.godot_version.strip()}.stable"
    )
    return AndroidExportConfig(
        godot_version=parsed.godot_version.strip(),
        project_dir=parsed.project_dir,
        config_dir=parsed.config_dir,
        templates_dir=templates_dir,
        keystore_path=parsed.keystore_path,
        key_alias=parsed.key_alias,
        key_pass=parsed.key_pass,
        sdk_dir=parsed.sdk_dir,
        jdk_dir=parsed.jdk_dir,
        prepare_gradle=bool(parsed.prepare_gradle),
    )


def main(argv: list[str] | None = None) -> int:
    """Execute Godot Android CI configuration steps cleanly and report resolved paths."""
    config = parse_args(argv)
    settings_path = write_editor_settings(config)
    inject_release_keystore_into_presets(
        presets_path=config.project_dir / "export_presets.cfg",
        keystore_path=config.keystore_path,
        key_alias=config.key_alias,
        key_pass=config.key_pass,
    )
    print(f"Configured Godot EditorSettings: {settings_path}")
    print(f"Updated Android release keystore in: {config.project_dir / 'export_presets.cfg'}")

    if config.prepare_gradle:
        build_dir = prepare_gradle_build_template(
            project_dir=config.project_dir,
            templates_dir=config.templates_dir,
            godot_version=config.godot_version,
        )
        print(f"Prepared Gradle Android build template: {build_dir}")

    return 0


if __name__ == "__main__":
    sys.exit(main())
