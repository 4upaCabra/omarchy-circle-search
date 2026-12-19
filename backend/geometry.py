#!/usr/bin/env python3
"""Geometry helpers for Circle to Search (stdlib only)."""
from __future__ import annotations

import sys

sys.dont_write_bytecode = True


def logical_to_physical_crop(
    x: float,
    y: float,
    w: float,
    h: float,
    scale: float,
    img_w: int,
    img_h: int,
) -> dict[str, int]:
    """Convert logical QML screen coordinates to clamped physical image crop bounds."""
    return logical_to_physical_crop_xy(x, y, w, h, scale, scale, img_w, img_h)


def logical_to_physical_crop_xy(
    x: float,
    y: float,
    w: float,
    h: float,
    scale_x: float,
    scale_y: float,
    img_w: int,
    img_h: int,
) -> dict[str, int]:
    """Convert logical QML coordinates to clamped physical image crop bounds using per-axis scale."""
    if img_w <= 0 or img_h <= 0:
        raise ValueError("image dimensions must be positive")
    sx = float(scale_x) if isinstance(scale_x, (int, float)) and scale_x > 0 else 1.0
    sy = float(scale_y) if isinstance(scale_y, (int, float)) and scale_y > 0 else 1.0

    px = max(0, min(img_w - 1, int(round(float(x) * sx))))
    py = max(0, min(img_h - 1, int(round(float(y) * sy))))
    raw_pw = max(1, int(round(float(w) * sx)))
    raw_ph = max(1, int(round(float(h) * sy)))

    pw = max(1, min(img_w - px, raw_pw))
    ph = max(1, min(img_h - py, raw_ph))
    return {"x": px, "y": py, "w": pw, "h": ph}


def logical_to_physical_crop_by_viewport(
    x: float,
    y: float,
    w: float,
    h: float,
    view_w: float,
    view_h: float,
    img_w: int,
    img_h: int,
) -> dict[str, int]:
    """Derive exact scale from image size vs logical overlay viewport size (handles fractional HiDPI)."""
    sx = (float(img_w) / float(view_w)) if view_w and view_w > 0 else 1.0
    sy = (float(img_h) / float(view_h)) if view_h and view_h > 0 else 1.0
    return logical_to_physical_crop_xy(x, y, w, h, sx, sy, img_w, img_h)


def main(argv: list[str]) -> int:
    if len(argv) >= 2 and argv[1] == "crop-bounds":
        if len(argv) == 9:
            res = logical_to_physical_crop(
                float(argv[2]),
                float(argv[3]),
                float(argv[4]),
                float(argv[5]),
                float(argv[6]),
                int(argv[7]),
                int(argv[8]),
            )
            print(f"{res['x']} {res['y']} {res['w']} {res['h']}")
            return 0
        if len(argv) == 10:
            res = logical_to_physical_crop_by_viewport(
                float(argv[2]),
                float(argv[3]),
                float(argv[4]),
                float(argv[5]),
                float(argv[6]),
                float(argv[7]),
                int(argv[8]),
                int(argv[9]),
            )
            print(f"{res['x']} {res['y']} {res['w']} {res['h']}")
            return 0
        print("usage: geometry.py crop-bounds x y w h (scale | view_w view_h) img_w img_h", file=sys.stderr)
        return 64
    if len(argv) >= 2 and argv[1] == "crop-bounds-view":
        if len(argv) != 10:
            print("usage: geometry.py crop-bounds-view x y w h view_w view_h img_w img_h", file=sys.stderr)
            return 64
        res = logical_to_physical_crop_by_viewport(
            float(argv[2]),
            float(argv[3]),
            float(argv[4]),
            float(argv[5]),
            float(argv[6]),
            float(argv[7]),
            int(argv[8]),
            int(argv[9]),
        )
        print(f"{res['x']} {res['y']} {res['w']} {res['h']}")
        return 0
    return 64


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
