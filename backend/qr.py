#!/usr/bin/env python3
"""QR/barcode scanner (zbarimg) for Circle to Search using Python stdlib only."""
from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys

sys.dont_write_bytecode = True

QR_TIMEOUT = 3


def scan_qr(image_path: str) -> list[str]:
    if not shutil.which("zbarimg") or not os.path.isfile(image_path):
        return []
    try:
        proc = subprocess.run(
            ["zbarimg", "--quiet", "--raw", image_path],
            capture_output=True,
            text=True,
            timeout=QR_TIMEOUT,
        )
    except (OSError, subprocess.SubprocessError):
        return []
    if proc.returncode != 0:
        return []
    items = [line.strip() for line in proc.stdout.splitlines() if line.strip()]
    return list(dict.fromkeys(items))


def main(argv: list[str]) -> int:
    if len(argv) < 2:
        print("usage: qr.py <crop_png>", file=sys.stderr)
        return 64
    print(json.dumps({"qr": scan_qr(argv[1])}, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
