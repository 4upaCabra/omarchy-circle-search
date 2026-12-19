#!/usr/bin/env python3
"""AI router for Circle to Search: Gemini Web App automation."""
from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
import time
from typing import Any

sys.dont_write_bytecode = True

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import config as cfg_mod  # noqa: E402
import search as search_mod  # noqa: E402

CHROMIUM_CLASSES = ("brave", "chrome", "chromium", "vivaldi", "edge", "opera", "helium")


def runtime_dir() -> str:
    base = os.environ.get("XDG_RUNTIME_DIR", "")
    return os.path.realpath(os.path.join(base, "circle-search")) if base else ""


def is_allowed_image(image_path: str) -> bool:
    if not image_path or not os.path.isfile(image_path):
        return False
    if os.environ.get("CIRCLE_SEARCH_TEST") == "1":
        return True
    rt = runtime_dir()
    if not rt:
        return False
    real = os.path.realpath(image_path)
    return real.startswith(rt + os.sep)


def list_hypr_clients() -> list[dict[str, Any]]:
    if not shutil.which("hyprctl"):
        return []
    try:
        proc = subprocess.run(
            ["hyprctl", "clients", "-j"],
            capture_output=True,
            text=True,
            timeout=2.0,
            check=True,
        )
        data = json.loads(proc.stdout or "[]")
        return data if isinstance(data, list) else []
    except (OSError, subprocess.SubprocessError, json.JSONDecodeError):
        return []


def find_gemini_window(clients: list[dict[str, Any]]) -> dict[str, Any] | None:
    """Find an existing Gemini web app or browser Gemini window, preferring exact webapp match."""
    exact_matches: list[dict[str, Any]] = []
    title_matches: list[dict[str, Any]] = []

    for c in clients:
        if not isinstance(c, dict) or not c.get("address"):
            continue
        cls = str(c.get("class") or "").lower()
        init_cls = str(c.get("initialClass") or "").lower()
        init_title = str(c.get("initialTitle") or "").lower()
        title = str(c.get("title") or "").lower()

        if "gemini.google.com" in cls or "gemini.google.com" in init_cls or "gemini.google.com" in init_title:
            exact_matches.append(c)
            continue

        is_chromium = any(tok in cls or tok in init_cls for tok in CHROMIUM_CLASSES)
        if is_chromium and "gemini" in title:
            title_matches.append(c)

    pool = exact_matches or title_matches
    if not pool:
        return None
    pool.sort(key=lambda item: item.get("focusHistoryID", 999999))
    return pool[0]


def focus_window(address: str) -> None:
    if not address or not shutil.which("hyprctl"):
        return
    res = subprocess.run(
        ["hyprctl", "dispatch", f'hl.dsp.focus({{ window = "address:{address}" }})'],
        capture_output=True,
        text=True,
        timeout=2.0,
    )
    if res.returncode != 0:
        subprocess.run(
            ["hyprctl", "dispatch", "focuswindow", f"address:{address}"],
            capture_output=True,
            text=True,
            timeout=2.0,
        )


def paste_ctrl_v() -> None:
    search_mod.paste_ctrl_v()


def press_return() -> None:
    if not shutil.which("wtype"):
        raise RuntimeError("Утилита wtype не найдена.")
    subprocess.run(
        ["wtype", "-k", "Return"],
        check=True,
        capture_output=True,
        timeout=2.0,
    )


def launch_gemini_webapp(url: str, new_window: bool = False) -> None:
    if not search_mod.is_safe_http_url(url):
        raise ValueError(f"Некорректный URL веб-приложения Gemini: {url}")
    if shutil.which("omarchy-launch-webapp"):
        cmd = ["omarchy-launch-webapp", url, "--new-window"] if new_window else ["omarchy-launch-webapp", url]
    elif shutil.which("omarchy-launch-browser"):
        cmd = ["omarchy-launch-browser", url]
    else:
        cmd = ["xdg-open", url]
    subprocess.Popen(
        cmd,
        stdin=subprocess.DEVNULL,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        start_new_session=True,
    )


def send_to_gemini_webapp(
    image_path: str,
    prompt: str,
    cfg: dict[str, Any],
    *,
    new_window: bool | None = None,
) -> dict[str, Any]:
    with open(image_path, "rb") as fh:
        png_bytes = fh.read()

    # Wait briefly for the QML LayerShell overlay to tear down and release keyboard focus.
    time.sleep(0.25)

    force_new = bool(cfg.get("geminiNewWindow", False)) if new_window is None else bool(new_window)
    clients = list_hypr_clients()
    win = None if force_new else find_gemini_window(clients)

    if win:
        focus_window(str(win["address"]))
        time.sleep(0.45)
    else:
        existing_addrs = {
            str(c.get("address"))
            for c in clients
            if isinstance(c, dict) and c.get("address")
        }
        url = str(cfg.get("geminiWebappUrl") or "https://gemini.google.com/app?hl=ru")
        launch_gemini_webapp(url, new_window=force_new)
        deadline = time.monotonic() + 10.0
        win = None
        while time.monotonic() < deadline:
            time.sleep(0.25)
            cur_clients = list_hypr_clients()
            if force_new:
                new_clients = [
                    c for c in cur_clients
                    if isinstance(c, dict) and str(c.get("address") or "") not in existing_addrs
                ]
                win = find_gemini_window(new_clients)
            else:
                win = find_gemini_window(cur_clients)
            if win:
                break
        if not win:
            search_mod.copy_bytes_to_clipboard(png_bytes, "image/png")
            return {
                "ok": False,
                "error": "Окно Gemini не появилось вовремя — изображение оставлено в буфере (нажмите Ctrl+V вручную).",
            }
        focus_window(str(win["address"]))
        delay = float(cfg.get("geminiLaunchDelaySec") or 2.5)
        time.sleep(max(0.5, min(10.0, delay)))

    search_mod.copy_bytes_to_clipboard(png_bytes, "image/png")
    time.sleep(0.18)
    paste_ctrl_v()
    time.sleep(1.0)

    eff_prompt = (prompt or "").strip() or str(
        cfg.get("geminiDefaultPrompt") or "Объясни, что на картинке"
    )
    search_mod.copy_bytes_to_clipboard(eff_prompt.encode("utf-8"), "text/plain;charset=utf-8")
    time.sleep(0.15)
    paste_ctrl_v()

    if cfg.get("geminiAutoSend", True):
        time.sleep(0.35)
        press_return()

    return {
        "ok": True,
        "opened_webapp": True,
        "message": "Фрагмент и сообщение отправлены в веб-приложение Gemini.",
    }


def run_ai(request: dict[str, Any], cfg: dict[str, Any] | None = None) -> dict[str, Any]:
    cfg = cfg or cfg_mod.load_config()
    provider = str(request.get("provider") or "gemini_webapp")
    image_path = str(request.get("image_path") or "")
    prompt = str(request.get("prompt") or "")

    if not is_allowed_image(image_path):
        return {"ok": False, "error": "Изображение для анализа не найдено или вне runtime-директории."}

    if provider == "gemini_webapp":
        try:
            raw_new = request.get("new_window")
            new_window = raw_new if isinstance(raw_new, bool) else None
            return send_to_gemini_webapp(image_path, prompt, cfg, new_window=new_window)
        except Exception as exc:
            return {"ok": False, "error": str(exc)}

    return {"ok": False, "error": f"Неизвестный ИИ-провайдер: {provider}"}


def main() -> int:
    try:
        req = json.loads(sys.stdin.read() or "{}")
    except json.JSONDecodeError as exc:
        print(json.dumps({"ok": False, "error": f"Некорректный JSON-запрос: {exc}"}, ensure_ascii=False))
        return 1
    res = run_ai(req)
    print(json.dumps(res, ensure_ascii=False))
    return 0 if res.get("ok") else 1


if __name__ == "__main__":
    raise SystemExit(main())
