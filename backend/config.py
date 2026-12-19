#!/usr/bin/env python3
"""Configuration manager for Circle to Search (stdlib only)."""
from __future__ import annotations

import json
import os
import sys
import tempfile
from typing import Any

sys.dont_write_bytecode = True

SEARCH_ENGINES = ("google_lens", "yandex")

DEFAULT_CONFIG: dict[str, Any] = {
    "defaultSearchEngine": "google_lens",
    "searchAutoPaste": True,
    "searchAutoPasteDelaySec": 2.2,
    "geminiWebappUrl": "https://gemini.google.com/app?hl=ru",
    "geminiDefaultPrompt": "Объясни, что на картинке",
    "geminiAutoSend": True,
    "geminiNewWindow": False,
    "geminiLaunchDelaySec": 2.5,
    "closeAfterBrowserSearch": True,
}


def config_path() -> str:
    base = os.environ.get("XDG_CONFIG_HOME") or os.path.join(os.path.expanduser("~"), ".config")
    return os.path.join(base, "circle-search", "config.json")


def _clean_str(val: Any, default: str, max_len: int = 512) -> str:
    if not isinstance(val, str):
        return default
    return val.strip()[:max_len]


def _clean_bool(val: Any, default: bool) -> bool:
    return val if isinstance(val, bool) else default


def _clean_delay(val: Any, default: float) -> float:
    try:
        num = float(str(val).replace(",", "."))
    except (ValueError, TypeError):
        return default
    if 0.5 <= num <= 10.0:
        return round(num, 2)
    return default


def _sanitize_config(raw: dict[str, Any]) -> dict[str, Any]:
    cfg = dict(DEFAULT_CONFIG)
    if not isinstance(raw, dict):
        return cfg

    if raw.get("defaultSearchEngine") in SEARCH_ENGINES:
        cfg["defaultSearchEngine"] = raw["defaultSearchEngine"]

    cfg["searchAutoPaste"] = _clean_bool(raw.get("searchAutoPaste"), cfg["searchAutoPaste"])
    cfg["searchAutoPasteDelaySec"] = _clean_delay(
        raw.get("searchAutoPasteDelaySec"), cfg["searchAutoPasteDelaySec"]
    )

    webapp_url = _clean_str(raw.get("geminiWebappUrl"), cfg["geminiWebappUrl"], 512)
    if webapp_url.startswith(("http://", "https://")):
        cfg["geminiWebappUrl"] = webapp_url

    prompt = _clean_str(raw.get("geminiDefaultPrompt"), cfg["geminiDefaultPrompt"], 512)
    if prompt:
        cfg["geminiDefaultPrompt"] = prompt

    cfg["geminiAutoSend"] = _clean_bool(raw.get("geminiAutoSend"), cfg["geminiAutoSend"])
    cfg["geminiNewWindow"] = _clean_bool(raw.get("geminiNewWindow"), cfg["geminiNewWindow"])
    cfg["geminiLaunchDelaySec"] = _clean_delay(
        raw.get("geminiLaunchDelaySec"), cfg["geminiLaunchDelaySec"]
    )

    cfg["closeAfterBrowserSearch"] = _clean_bool(
        raw.get("closeAfterBrowserSearch"), cfg["closeAfterBrowserSearch"]
    )

    return cfg


def load_config(path: str | None = None) -> dict[str, Any]:
    target = path or config_path()
    try:
        with open(target, "r", encoding="utf-8") as fh:
            data = json.load(fh)
        return _sanitize_config(data)
    except (FileNotFoundError, json.JSONDecodeError, OSError):
        return dict(DEFAULT_CONFIG)


def save_config(patch: dict[str, Any], path: str | None = None) -> dict[str, Any]:
    target = path or config_path()
    current = load_config(target)
    if isinstance(patch, dict):
        merged = dict(current)
        for key in DEFAULT_CONFIG:
            if key in patch:
                merged[key] = patch[key]
    else:
        merged = current
    sanitized = _sanitize_config(merged)

    parent = os.path.dirname(target)
    os.makedirs(parent, mode=0o700, exist_ok=True)
    os.chmod(parent, 0o700)

    fd, tmp_path = tempfile.mkstemp(prefix=".config-", suffix=".tmp", dir=parent)
    try:
        os.chmod(tmp_path, 0o600)
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            json.dump(sanitized, fh, ensure_ascii=False, indent=2)
            fh.write("\n")
        os.replace(tmp_path, target)
        os.chmod(target, 0o600)
    except Exception:
        try:
            os.unlink(tmp_path)
        except OSError:
            pass
        raise
    return sanitized


def main(argv: list[str]) -> int:
    if len(argv) < 2:
        print("usage: config.py read|write", file=sys.stderr)
        return 64
    cmd = argv[1]
    if cmd == "read":
        print(json.dumps(load_config(), ensure_ascii=False))
        return 0
    if cmd == "write":
        raw_text = sys.stdin.read() if len(argv) == 2 else argv[2]
        try:
            patch = json.loads(raw_text or "{}")
        except json.JSONDecodeError as exc:
            print(json.dumps({"error": f"invalid json: {exc}"}))
            return 1
        saved = save_config(patch)
        print(json.dumps(saved, ensure_ascii=False))
        return 0
    print("usage: config.py read|write", file=sys.stderr)
    return 64


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
