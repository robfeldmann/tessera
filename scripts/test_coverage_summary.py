"""Tests for the coverage summary."""

from __future__ import annotations

import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path


SCRIPT = Path(__file__).with_name("coverage-summary.py")


class CoverageSummaryTests(unittest.TestCase):
    def test_a_relative_root_counts_the_files_under_it(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary).resolve()
            summary = {
                key: {"count": 10, "covered": 5} for key in ("lines", "functions", "regions")
            }
            report = root / "coverage.json"
            report.write_text(
                json.dumps(
                    {
                        "data": [
                            {
                                "files": [
                                    {
                                        "filename": str(root / "Sources/Module/File.swift"),
                                        "summary": summary,
                                    }
                                ]
                            }
                        ]
                    }
                )
            )
            result = subprocess.run(
                [sys.executable, str(SCRIPT), str(report), "--root", "."],
                cwd=root,
                capture_output=True,
                text=True,
                timeout=60,
                check=True,
            )
        self.assertRegex(result.stdout, r"lines\s+5/10\s+50\.00%")


if __name__ == "__main__":
    unittest.main()
