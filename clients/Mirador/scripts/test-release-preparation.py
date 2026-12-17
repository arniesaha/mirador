#!/usr/bin/env python3
"""Exercise local export intent and the unsigned-archive guard on macOS.

This uses an ad-hoc-signed disposable archive and replaces only xcodebuild, so it
never contacts Apple or produces an IPA.
"""
from __future__ import annotations

import os
import plistlib
import shutil
import subprocess
import tempfile
from pathlib import Path


CLIENT = Path(__file__).resolve().parents[1]
SCRIPT = CLIENT / "scripts" / "testflight-build.sh"


def run(command: list[str], **kwargs: object) -> subprocess.CompletedProcess[str]:
    return subprocess.run(command, check=True, text=True, capture_output=True, **kwargs)


def signed_archive(root: Path) -> None:
    app = root / "Mirador.xcarchive" / "Products" / "Applications" / "Mirador.app"
    app.parent.mkdir(parents=True)
    shutil.copyfile("/bin/sh", app)
    app.chmod(0o755)
    run(["codesign", "--force", "--sign", "-", str(app)])
    with (root / "Mirador.xcarchive" / "Info.plist").open("wb") as stream:
        plistlib.dump({"ApplicationProperties": {"SigningIdentity": "-"}}, stream)


def unsigned_archive(root: Path) -> None:
    app = root / "Mirador.xcarchive" / "Products" / "Applications" / "Mirador.app"
    app.parent.mkdir(parents=True)
    app.write_bytes(b"deliberately unsigned test app")
    app.chmod(0o755)
    with (root / "Mirador.xcarchive" / "Info.plist").open("wb") as stream:
        plistlib.dump({"ApplicationProperties": {"SigningIdentity": "-"}}, stream)


def export_options(mode: str, root: Path, fake_bin: Path) -> dict[str, object]:
    env = os.environ | {
        "BUILD_ROOT": str(root),
        "DEVELOPMENT_TEAM": "DK2PC4RH5G",
        "PATH": f"{fake_bin}:{os.environ['PATH']}",
    }
    run([str(SCRIPT), mode], env=env)
    with (root / "ExportOptions.plist").open("rb") as stream:
        return plistlib.load(stream)


def main() -> None:
    # Keep all disposable test material under the supplied worktree, not /tmp.
    test_parent = CLIENT / "build"
    test_parent.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=test_parent, prefix="release-prep-test-") as raw:
        work = Path(raw)
        fake_bin = work / "bin"
        fake_bin.mkdir()
        fake_xcodebuild = fake_bin / "xcodebuild"
        fake_xcodebuild.write_text("#!/bin/sh\nexit 0\n")
        fake_xcodebuild.chmod(0o755)

        empty = work / "empty"
        refused = subprocess.run(
            [str(SCRIPT), "public-export"],
            text=True,
            capture_output=True,
            env=os.environ | {"BUILD_ROOT": str(empty), "DEVELOPMENT_TEAM": "DK2PC4RH5G"},
        )
        assert refused.returncode != 0 and "Signed archive missing" in refused.stderr

        unsigned_root = work / "unsigned"
        unsigned_archive(unsigned_root)
        unsigned = subprocess.run(
            [str(SCRIPT), "public-export"],
            text=True,
            capture_output=True,
            env=os.environ | {"BUILD_ROOT": str(unsigned_root), "DEVELOPMENT_TEAM": "DK2PC4RH5G"},
        )
        assert unsigned.returncode != 0, "public-export accepted an unsigned app"

        internal_root = work / "internal"
        signed_archive(internal_root)
        internal = export_options("export", internal_root, fake_bin)
        assert internal["testFlightInternalTestingOnly"] is True

        public_root = work / "public"
        signed_archive(public_root)
        public = export_options("public-export", public_root, fake_bin)
        assert "testFlightInternalTestingOnly" not in public
        assert public["method"] == "app-store-connect"
        assert public["teamID"] == "DK2PC4RH5G"

    print("release preparation export guards: OK")


if __name__ == "__main__":
    main()
