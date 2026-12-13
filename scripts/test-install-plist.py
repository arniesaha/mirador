#!/usr/bin/env python3
"""Exercise the installer's real renderer without signing, launchctl or real tokens."""
import os
from pathlib import Path
import plistlib
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RENDERER = (ROOT / "scripts/install-launchagent.sh").read_text().split("python3 - <<'PY'\n")[-1].split("\nPY", 1)[0]


class InstallPlistTests(unittest.TestCase):
    def render(self, existing=None, overrides=None):
        with tempfile.TemporaryDirectory(prefix="mirador-plist-") as directory:
            root = Path(directory)
            old = root / "existing.plist"
            if existing is not None:
                old.write_bytes(plistlib.dumps({"EnvironmentVariables": existing}))
            output = root / "output.plist"
            environment = {key: value for key, value in os.environ.items() if not key.startswith("MIRADOR_")}
            environment.update({
                "MIRADOR_TEMPLATE_PLIST": str(ROOT / "launchd/com.mirador.host.plist"),
                "MIRADOR_OUTPUT_PLIST": str(output),
                "MIRADOR_BINARY_PATH": "/Users/Other User/scratch/mirador/bin/mirador",
                "MIRADOR_ACCOUNT_HOME": "/Users/Other User",
                "MIRADOR_EXISTING_PLIST": str(old),
                "MIRADOR_TOKEN": "fake-local-token",
            })
            environment.update(overrides or {})
            result = subprocess.run([sys.executable, "-c", RENDERER], env=environment, capture_output=True)
            return result.returncode, plistlib.loads(output.read_bytes()) if output.exists() else None

    def test_fresh_install_is_portable_and_availability_is_opt_in(self):
        status, plist = self.render()
        self.assertEqual(status, 0)
        self.assertEqual(plist["ProgramArguments"][0], "/Users/Other User/scratch/mirador/bin/mirador")
        self.assertEqual(plist["StandardErrorPath"], "/Users/Other User/Library/Logs/mirador.err.log")
        self.assertEqual(plist["StandardOutPath"], "/Users/Other User/Library/Logs/mirador.out.log")
        self.assertNotIn("MIRADOR_DISPLAY_NAME", plist["EnvironmentVariables"])
        self.assertEqual(plist["EnvironmentVariables"]["MIRADOR_KEEP_AVAILABLE_ON_AC"], "0")

    def test_update_preserves_preferences_but_uses_current_token(self):
        status, plist = self.render(existing={"MIRADOR_DISPLAY_NAME": "Existing Virtual", "MIRADOR_KEEP_AVAILABLE_ON_AC": "1", "MIRADOR_TOKEN": "old-fake-token"})
        self.assertEqual(status, 0)
        self.assertEqual(plist["EnvironmentVariables"]["MIRADOR_DISPLAY_NAME"], "Existing Virtual")
        self.assertEqual(plist["EnvironmentVariables"]["MIRADOR_KEEP_AVAILABLE_ON_AC"], "1")
        self.assertEqual(plist["EnvironmentVariables"]["MIRADOR_TOKEN"], "fake-local-token")

    def test_explicit_overrides_can_enable_disable_and_reset_display(self):
        for value in ("0", "1"):
            status, plist = self.render(existing={"MIRADOR_DISPLAY_NAME": "Old", "MIRADOR_KEEP_AVAILABLE_ON_AC": "1"}, overrides={"MIRADOR_DISPLAY_NAME": "", "MIRADOR_KEEP_AVAILABLE_ON_AC": value})
            self.assertEqual(status, 0)
            self.assertNotIn("MIRADOR_DISPLAY_NAME", plist["EnvironmentVariables"])
            self.assertEqual(plist["EnvironmentVariables"]["MIRADOR_KEEP_AVAILABLE_ON_AC"], value)

    def test_invalid_power_option_rejects_before_service_is_modified(self):
        status, plist = self.render(overrides={"MIRADOR_KEEP_AVAILABLE_ON_AC": "maybe"})
        self.assertNotEqual(status, 0)
        self.assertIsNone(plist)


if __name__ == "__main__":
    unittest.main()
