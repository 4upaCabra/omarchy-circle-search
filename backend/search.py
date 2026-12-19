#!/usr/bin/env python3
"""Clipboard-only browser search & URL launcher for Circle to Search (stdlib only)."""
from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
import sys
import time
import urllib.parse
from typing import Any

sys.dont_write_bytecode = True

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import config as cfg_mod  # noqa: E402

IMAGE_SEARCH_TARGETS: dict[str, tuple[str, str]] = {
    "google_lens": ("Google Lens", "https://lens.google.com/"),
    "yandex": ("Яндекс Картинки", "https://yandex.ru/images/"),
}


def is_safe_http_url(url: str) -> bool:
    try:
        parsed = urllib.parse.urlsplit(url.strip())
    except ValueError:
        return False
    return parsed.scheme in ("http", "https") and bool(parsed.netloc)


def copy_bytes_to_clipboard(data: bytes, mime_type: str) -> None:
    if not data:
        raise ValueError("clipboard data is empty")
    # wl-copy forks a Wayland clipboard server; redirect stdout/stderr so caller never hangs.
    proc = subprocess.Popen(
        ["wl-copy", "--type", mime_type],
        stdin=subprocess.PIPE,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        start_new_session=True,
    )
    assert proc.stdin is not None
    proc.stdin.write(data)
    proc.stdin.close()
    try:
        rc = proc.wait(timeout=1.0)
        if rc != 0:
            raise RuntimeError(f"wl-copy exited with status {rc}")
    except subprocess.TimeoutExpired:
        pass


def copy_image_to_clipboard(image_path: str) -> None:
    if not os.path.isfile(image_path):
        raise FileNotFoundError(f"image not found: {image_path}")
    with open(image_path, "rb") as fh:
        copy_bytes_to_clipboard(fh.read(), "image/png")


def paste_ctrl_v() -> None:
    if not shutil.which("wtype"):
        raise RuntimeError("Утилита wtype не найдена (нужна для автовставки).")
    subprocess.run(
        ["wtype", "-M", "ctrl", "-k", "v", "-m", "ctrl"],
        check=True,
        capture_output=True,
        timeout=2.0,
    )


def launch_browser(url: str) -> None:
    if not is_safe_http_url(url):
        raise ValueError(f"refusing unsafe URL: {url}")
    cmd = ["omarchy-launch-browser", url] if shutil.which("omarchy-launch-browser") else ["xdg-open", url]
    subprocess.Popen(
        cmd,
        stdin=subprocess.DEVNULL,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        start_new_session=True,
    )


def sanitize_notification_text(message: str, max_len: int = 400) -> str:
    cleaned = re.sub(r"[\x00-\x1f\x7f]+", " ", str(message or ""))
    cleaned = cleaned.replace("<", "‹").replace(">", "›").strip()
    return cleaned[:max_len]


def notify(message: str) -> None:
    safe_msg = sanitize_notification_text(message)
    if shutil.which("omarchy-notification-send"):
        cmd = [
            "omarchy-notification-send",
            "--app-name", "Circle to Search",
            "-g", "󰍉",
            "Circle to Search",
            safe_msg,
        ]
    elif shutil.which("notify-send"):
        cmd = ["notify-send", "-a", "Circle to Search", "Circle to Search", safe_msg]
    else:
        return
    subprocess.Popen(
        cmd,
        stdin=subprocess.DEVNULL,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        start_new_session=True,
    )


def open_image_target(
    target_id: str,
    image_path: str,
    *,
    auto_paste: bool | None = None,
    paste_delay_sec: float | None = None,
    cfg: dict[str, Any] | None = None,
) -> dict[str, object]:
    if target_id not in IMAGE_SEARCH_TARGETS:
        raise ValueError(f"unsupported search target: {target_id}")
    if not os.path.isfile(image_path):
        raise FileNotFoundError(f"image not found: {image_path}")

    active_cfg = cfg if cfg is not None else cfg_mod.load_config()
    do_auto_paste = (
        bool(active_cfg.get("searchAutoPaste", True))
        if auto_paste is None
        else bool(auto_paste)
    )
    delay = (
        float(active_cfg.get("searchAutoPasteDelaySec", 2.2))
        if paste_delay_sec is None
        else float(paste_delay_sec)
    )

    label, url = IMAGE_SEARCH_TARGETS[target_id]
    with open(image_path, "rb") as fh:
        png_bytes = fh.read()

    if do_auto_paste:
        # Let the QML LayerShell overlay tear down and release keyboard focus.
        time.sleep(0.25)

    copy_bytes_to_clipboard(png_bytes, "image/png")
    launch_browser(url)

    pasted = False
    if do_auto_paste and shutil.which("wtype"):
        time.sleep(max(0.5, min(10.0, delay)))
        try:
            paste_ctrl_v()
            pasted = True
        except Exception:
            pasted = False

    if pasted:
        msg = f"Фрагмент вставлен в {label} (если не сработало — Ctrl+V)"
    else:
        msg = f"Изображение скопировано в буфер — вставьте (Ctrl+V) в {label}"

    notify(msg)
    return {
        "ok": True,
        "target": target_id,
        "label": label,
        "url": url,
        "pasted": pasted,
        "message": msg,
    }


def main(argv: list[str]) -> int:
    if len(argv) < 2:
        print("usage: search.py image|url ...", file=sys.stderr)
        return 64
    cmd = argv[1]
    try:
        if cmd == "image":
            if len(argv) < 4:
                return 64
            result = open_image_target(argv[2], argv[3])
            print(json.dumps(result, ensure_ascii=False))
            return 0
        if cmd == "url":
            url = argv[2] if len(argv) >= 3 else sys.stdin.read()
            launch_browser(url)
            print(json.dumps({"ok": True, "url": url.strip()}, ensure_ascii=False))
            return 0
    except Exception as exc:
        print(json.dumps({"ok": False, "error": str(exc)}, ensure_ascii=False))
        return 1
    return 64


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
