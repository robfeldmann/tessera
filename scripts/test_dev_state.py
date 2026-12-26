"""Tests for the local development state report."""

from __future__ import annotations

import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path


SCRIPTS = Path(__file__).parent


class LinuxStateTests(unittest.TestCase):
    def test_the_static_sdk_is_the_one_for_the_active_compiler(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            scripts = root / "scripts"
            (scripts / "config").mkdir(parents=True)
            for name in ("dev-state.sh", "linux-sdk-version.sh"):
                shutil.copy(SCRIPTS / name, scripts / name)
            (root / ".swift-version").write_text("6.3.3\n")
            (scripts / "config/swift-sdks.json").write_text(
                json.dumps(
                    {
                        version: {
                            "linuxStaticSDKBundleID": f"bundle-{version}",
                            "linuxStaticSDKID": f"sdk-{version}",
                        }
                        for version in ("6.3.2", "6.3.3")
                    }
                )
            )
            stubs = root / "bin"
            stubs.mkdir()
            self.stub(
                stubs / "swift",
                'case "$1" in\n'
                '  --version) echo "Apple Swift version 6.3.2" ;;\n'
                "  sdk) echo bundle-6.3.2 ;;\n"
                "esac\n",
            )
            self.stub(stubs / "limactl", "")
            result = subprocess.run(
                [str(scripts / "dev-state.sh")],
                env={
                    "HOME": str(root / "home"),
                    "PATH": f"{stubs}{os.pathsep}{os.environ['PATH']}",
                },
                capture_output=True,
                text=True,
                timeout=60,
                check=True,
            )
        self.assertIn("Static Linux SDK: bundle-6.3.2 / sdk-6.3.2 (installed)", result.stdout)

    def stub(self, path: Path, body: str) -> None:
        path.write_text(f"#!/usr/bin/env bash\n{body}")
        path.chmod(0o755)


if __name__ == "__main__":
    unittest.main()
