import os
import sys
import tempfile
import unittest
from unittest import mock

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "backend")))

import ai  # noqa: E402
import config  # noqa: E402
import search  # noqa: E402


class TestAi(unittest.TestCase):
    def test_find_gemini_window_prefers_webapp_class_over_tab_title(self):
        clients = [
            {
                "address": "0x111",
                "class": "brave-origin",
                "initialClass": "brave-origin",
                "title": "Gemini - tab in browser",
                "focusHistoryID": 0,
            },
            {
                "address": "0x222",
                "class": "chrome-gemini.google.com__app-Default",
                "initialClass": "chrome-gemini.google.com__app-Default",
                "title": "Google Gemini",
                "focusHistoryID": 3,
            },
        ]
        found = ai.find_gemini_window(clients)
        self.assertIsNotNone(found)
        self.assertEqual(found["address"], "0x222")

    def test_find_gemini_window_falls_back_to_chromium_title(self):
        clients = [
            {"address": "0x333", "class": "brave-origin", "title": "Google Gemini — Brave", "focusHistoryID": 1},
            {"address": "0x444", "class": "kitty", "title": "gemini notes", "focusHistoryID": 0},
        ]
        found = ai.find_gemini_window(clients)
        self.assertIsNotNone(found)
        self.assertEqual(found["address"], "0x333")

    def test_send_to_gemini_webapp_existing_window_autosend(self):
        with tempfile.NamedTemporaryFile(suffix=".png") as tmp, \
             mock.patch.dict(os.environ, {"CIRCLE_SEARCH_TEST": "1"}):
            tmp.write(b"\x89PNG\r\n\x1a\nfake")
            tmp.flush()
            cfg = dict(config.DEFAULT_CONFIG, geminiAutoSend=True)
            clients = [{"address": "0xabc", "class": "chrome-gemini.google.com__app-Default", "focusHistoryID": 0}]

            with mock.patch.object(ai.time, "sleep"), \
                 mock.patch.object(ai, "list_hypr_clients", return_value=clients), \
                 mock.patch.object(ai, "focus_window") as m_focus, \
                 mock.patch.object(ai, "launch_gemini_webapp") as m_launch, \
                 mock.patch.object(search, "copy_bytes_to_clipboard") as m_clip, \
                 mock.patch.object(ai, "paste_ctrl_v") as m_paste, \
                 mock.patch.object(ai, "press_return") as m_ret:
                res = ai.run_ai({"provider": "gemini_webapp", "image_path": tmp.name, "prompt": ""}, cfg=cfg)
                self.assertTrue(res["ok"])
                m_launch.assert_not_called()
                m_focus.assert_called_once_with("0xabc")
                self.assertEqual(m_clip.call_count, 2)
                self.assertEqual(m_clip.call_args_list[0][0][1], "image/png")
                self.assertEqual(m_clip.call_args_list[1][0][0], "Объясни, что на картинке".encode("utf-8"))
                self.assertEqual(m_clip.call_args_list[1][0][1], "text/plain;charset=utf-8")
                self.assertEqual(m_paste.call_count, 2)
                m_ret.assert_called_once()

    def test_send_to_gemini_webapp_launches_and_respects_no_autosend(self):
        with tempfile.NamedTemporaryFile(suffix=".png") as tmp, \
             mock.patch.dict(os.environ, {"CIRCLE_SEARCH_TEST": "1"}):
            tmp.write(b"\x89PNG\r\n\x1a\nfake")
            tmp.flush()
            cfg = dict(config.DEFAULT_CONFIG, geminiAutoSend=False)
            webapp_win = [{"address": "0xdef", "class": "chrome-gemini.google.com__app-Default", "focusHistoryID": 0}]

            with mock.patch.object(ai.time, "sleep"), \
                 mock.patch.object(ai, "list_hypr_clients", side_effect=[[], [], webapp_win]), \
                 mock.patch.object(ai, "focus_window") as m_focus, \
                 mock.patch.object(ai, "launch_gemini_webapp") as m_launch, \
                 mock.patch.object(search, "copy_bytes_to_clipboard"), \
                 mock.patch.object(ai, "paste_ctrl_v") as m_paste, \
                 mock.patch.object(ai, "press_return") as m_ret:
                res = ai.run_ai({"provider": "gemini_webapp", "image_path": tmp.name, "prompt": "Что за шрифт?"}, cfg=cfg)
                self.assertTrue(res["ok"])
                m_launch.assert_called_once_with("https://gemini.google.com/app?hl=ru", new_window=False)
                m_focus.assert_called_once_with("0xdef")
                self.assertEqual(m_paste.call_count, 2)
                m_ret.assert_not_called()

    def test_send_to_gemini_webapp_new_window_ignores_existing(self):
        with tempfile.NamedTemporaryFile(suffix=".png") as tmp, \
             mock.patch.dict(os.environ, {"CIRCLE_SEARCH_TEST": "1"}):
            tmp.write(b"\x89PNG\r\n\x1a\nfake")
            tmp.flush()
            cfg = dict(config.DEFAULT_CONFIG, geminiNewWindow=False, geminiAutoSend=True)
            old_win = {"address": "0xold", "class": "chrome-gemini.google.com__app-Default", "focusHistoryID": 0}
            new_win = {"address": "0xnew", "class": "chrome-gemini.google.com__app-Default", "focusHistoryID": 1}

            with mock.patch.object(ai.time, "sleep"), \
                 mock.patch.object(ai, "list_hypr_clients", side_effect=[[old_win], [old_win], [old_win, new_win]]), \
                 mock.patch.object(ai, "focus_window") as m_focus, \
                 mock.patch.object(ai, "launch_gemini_webapp") as m_launch, \
                 mock.patch.object(search, "copy_bytes_to_clipboard") as m_clip, \
                 mock.patch.object(ai, "paste_ctrl_v") as m_paste, \
                 mock.patch.object(ai, "press_return") as m_ret:
                res = ai.run_ai(
                    {"provider": "gemini_webapp", "image_path": tmp.name, "prompt": "", "new_window": True},
                    cfg=cfg,
                )
                self.assertTrue(res["ok"])
                m_launch.assert_called_once_with("https://gemini.google.com/app?hl=ru", new_window=True)
                m_focus.assert_called_once_with("0xnew")
                self.assertEqual(m_clip.call_count, 2)
                self.assertEqual(m_paste.call_count, 2)
                m_ret.assert_called_once()

    def test_unknown_provider_rejected(self):
        with tempfile.NamedTemporaryFile(suffix=".png") as tmp, \
             mock.patch.dict(os.environ, {"CIRCLE_SEARCH_TEST": "1"}):
            res = ai.run_ai({"provider": "cli", "image_path": tmp.name, "prompt": "hi"}, cfg=config.DEFAULT_CONFIG)
            self.assertFalse(res["ok"])
            self.assertIn("Неизвестный ИИ-провайдер", res["error"])


if __name__ == "__main__":
    unittest.main()
