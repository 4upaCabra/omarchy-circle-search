import os
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "backend")))

import qr  # noqa: E402


class TestQr(unittest.TestCase):
    def test_missing_file_returns_empty(self):
        self.assertEqual(qr.scan_qr("/nonexistent/path/crop.png"), [])

    def test_scan_qr_deduplicates_lines(self):
        with tempfile.NamedTemporaryFile(suffix=".png") as tmp:
            proc = subprocess.CompletedProcess(
                args=["zbarimg"],
                returncode=0,
                stdout="https://example.com\nhttps://example.com\nHELLO\n",
                stderr="",
            )
            with mock.patch.object(qr.shutil, "which", return_value="/usr/bin/zbarimg"), \
                 mock.patch.object(qr.subprocess, "run", return_value=proc):
                self.assertEqual(qr.scan_qr(tmp.name), ["https://example.com", "HELLO"])


if __name__ == "__main__":
    unittest.main()
