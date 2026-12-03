#!/usr/bin/env python3
"""Unit tests for scripts/ci/configure_android_export.py."""

from __future__ import annotations

from pathlib import Path
import tempfile
import unittest
import zipfile

from configure_android_export import (
    AndroidExportConfig,
    derive_editor_settings_filename,
    escape_godot_string,
    inject_release_keystore_into_presets,
    prepare_gradle_build_template,
    write_editor_settings,
)


SAMPLE_PRESETS = """[preset.0]
name="Windows Desktop"

[preset.0.options]
binary_format/architecture="x86_64"

[preset.1]
name="Android"

[preset.1.options]

gradle_build/use_gradle_build=true
gradle_build/export_format=1

[preset.2]
name="Android APK"

[preset.2.options]

gradle_build/use_gradle_build=false
gradle_build/export_format=0
"""


class ConfigureAndroidExportTests(unittest.TestCase):
    """Verify Godot Android CI export helper behavior and idempotency."""

    def test_derive_editor_settings_filename(self) -> None:
        self.assertEqual(derive_editor_settings_filename("4.7.2"), "editor_settings-4.7.tres")
        self.assertEqual(derive_editor_settings_filename("4.6"), "editor_settings-4.6.tres")
        with self.assertRaises(ValueError):
            derive_editor_settings_filename("invalid-version")

    def test_escape_godot_string(self) -> None:
        self.assertEqual(
            escape_godot_string(r'C:\Users\dev"quote'),
            r'C:\\Users\\dev\"quote',
        )

    def test_write_editor_settings_creates_expected_tres(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            cfg = AndroidExportConfig(
                godot_version="4.7.2",
                project_dir=root / "godot",
                config_dir=root / "cfg",
                templates_dir=root / "tpl",
                keystore_path=root / "release.keystore",
                key_alias="ci_alias",
                key_pass='pass"123',
                sdk_dir=root / "sdk",
                jdk_dir=root / "jdk",
                prepare_gradle=False,
            )
            out_path = write_editor_settings(cfg)
            self.assertEqual(out_path.name, "editor_settings-4.7.tres")
            text = out_path.read_text(encoding="utf-8")
            self.assertIn('export/android/debug_keystore_user = "ci_alias"', text)
            self.assertIn('export/android/debug_keystore_pass = "pass\\"123"', text)

    def test_inject_release_keystore_is_idempotent(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            presets = Path(tmp) / "export_presets.cfg"
            presets.write_text(SAMPLE_PRESETS, encoding="utf-8")

            inject_release_keystore_into_presets(
                presets_path=presets,
                keystore_path=Path("/tmp/first.keystore"),
                key_alias="alias1",
                key_pass="pass1",
            )
            inject_release_keystore_into_presets(
                presets_path=presets,
                keystore_path=Path("/tmp/second.keystore"),
                key_alias="alias2",
                key_pass="pass2",
            )

            text = presets.read_text(encoding="utf-8")
            self.assertEqual(text.count('keystore/release="/tmp/second.keystore"'), 2)
            self.assertNotIn("first.keystore", text)
            self.assertNotIn("alias1", text)
            self.assertIn("[preset.0.options]\nbinary_format/architecture", text)

    def test_prepare_gradle_build_template_extracts_markers(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            project_dir = root / "godot"
            templates_dir = root / "templates"
            project_dir.mkdir(parents=True)
            templates_dir.mkdir(parents=True)

            source_zip = templates_dir / "android_source.zip"
            with zipfile.ZipFile(source_zip, "w") as zf:
                zf.writestr("gradlew", "#!/bin/sh\necho gradle\n")
                zf.writestr("app/build.gradle", "// gradle\n")

            build_dir = prepare_gradle_build_template(
                project_dir=project_dir,
                templates_dir=templates_dir,
                godot_version="4.7.2",
            )
            self.assertTrue((build_dir / ".gdignore").is_file())
            self.assertTrue((build_dir / "app" / "build.gradle").is_file())
            self.assertEqual(
                (project_dir / "android" / ".build_version").read_text(encoding="utf-8"),
                "4.7.2.stable\n",
            )


if __name__ == "__main__":
    unittest.main()
