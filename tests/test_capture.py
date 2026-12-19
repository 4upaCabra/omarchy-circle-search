import os
import subprocess
import tempfile
import unittest

CAPTURE_SH = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "backend", "capture.sh"))


class TestCapture(unittest.TestCase):
    def test_clean_removes_only_specified_files_and_skips_missing(self):
        with tempfile.TemporaryDirectory() as runtime_dir:
            rt = os.path.join(runtime_dir, "circle-search")
            os.makedirs(rt, mode=0o700, exist_ok=True)
            file_a = os.path.join(rt, "crop-1.png")
            file_b = os.path.join(rt, "crop-2.png")
            missing = os.path.join(rt, "crop-missing.png")
            for p in (file_a, file_b):
                with open(p, "wb") as fh:
                    fh.write(b"png")

            env = dict(os.environ, XDG_RUNTIME_DIR=runtime_dir)
            proc = subprocess.run(
                ["bash", CAPTURE_SH, "clean", missing, file_a],
                env=env,
                capture_output=True,
                text=True,
            )
            self.assertEqual(proc.returncode, 0, proc.stderr)
            self.assertFalse(os.path.exists(file_a))
            self.assertTrue(os.path.exists(file_b))


if __name__ == "__main__":
    unittest.main()
