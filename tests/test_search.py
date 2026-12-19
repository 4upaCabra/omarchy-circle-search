import os
import sys
import tempfile
import unittest
from unittest import mock

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "backend")))

import search  # noqa: E402


class TestSearch(unittest.TestCase):
    def test_all_image_targets_present_and_no_upload(self):
        for key in ("google_lens", "yandex"):
            self.assertIn(key, search.IMAGE_SEARCH_TARGETS)
            _, url = search.IMAGE_SEARCH_TARGETS[key]
            self.assertNotIn("catbox", url)
            self.assertNotIn("uploadbyurl", url)
        for removed in ("bing", "tineye", "web_gemini", "web_chatgpt"):
            self.assertNotIn(removed, search.IMAGE_SEARCH_TARGETS)

    def test_open_image_target_auto_paste_enabled(self):
        with tempfile.NamedTemporaryFile(suffix=".png") as tmp:
            tmp.write(b"\x89PNG\r\n\x1a\n")
            tmp.flush()
            with mock.patch.object(search.time, "sleep") as m_sleep, \
                 mock.patch.object(search, "copy_bytes_to_clipboard") as m_clip, \
                 mock.patch.object(search, "launch_browser") as m_browser, \
                 mock.patch.object(search.shutil, "which", return_value="/usr/bin/wtype"), \
                 mock.patch.object(search, "paste_ctrl_v") as m_paste, \
                 mock.patch.object(search, "notify") as m_notify:
                res = search.open_image_target(
                    "yandex",
                    tmp.name,
                    auto_paste=True,
                    paste_delay_sec=1.5,
                    cfg={},
                )
                self.assertTrue(res["ok"])
                self.assertTrue(res["pasted"])
                m_clip.assert_called_once_with(b"\x89PNG\r\n\x1a\n", "image/png")
                m_browser.assert_called_once_with("https://yandex.ru/images/")
                m_paste.assert_called_once()
                self.assertEqual(m_sleep.call_count, 2)
                m_notify.assert_called_once()
                self.assertIn("вставлен", str(res["message"]))

    def test_open_image_target_auto_paste_disabled(self):
        with tempfile.NamedTemporaryFile(suffix=".png") as tmp:
            tmp.write(b"\x89PNG\r\n\x1a\n")
            tmp.flush()
            with mock.patch.object(search.time, "sleep") as m_sleep, \
                 mock.patch.object(search, "copy_bytes_to_clipboard") as m_clip, \
                 mock.patch.object(search, "launch_browser") as m_browser, \
                 mock.patch.object(search, "paste_ctrl_v") as m_paste, \
                 mock.patch.object(search, "notify") as m_notify:
                res = search.open_image_target(
                    "google_lens",
                    tmp.name,
                    auto_paste=False,
                    cfg={},
                )
                self.assertTrue(res["ok"])
                self.assertFalse(res["pasted"])
                m_clip.assert_called_once()
                m_browser.assert_called_once_with("https://lens.google.com/")
                m_paste.assert_not_called()
                m_sleep.assert_not_called()
                m_notify.assert_called_once()
                self.assertIn("Ctrl+V", str(res["message"]))

    def test_open_image_target_fallback_without_wtype(self):
        with tempfile.NamedTemporaryFile(suffix=".png") as tmp:
            tmp.write(b"\x89PNG\r\n\x1a\n")
            tmp.flush()
            with mock.patch.object(search.time, "sleep"), \
                 mock.patch.object(search, "copy_bytes_to_clipboard") as m_clip, \
                 mock.patch.object(search, "launch_browser") as m_browser, \
                 mock.patch.object(search.shutil, "which", return_value=None), \
                 mock.patch.object(search, "paste_ctrl_v") as m_paste, \
                 mock.patch.object(search, "notify") as m_notify:
                res = search.open_image_target(
                    "google_lens",
                    tmp.name,
                    auto_paste=True,
                    cfg={},
                )
                self.assertTrue(res["ok"])
                self.assertFalse(res["pasted"])
                m_clip.assert_called_once()
                m_browser.assert_called_once_with("https://lens.google.com/")
                m_paste.assert_not_called()
                m_notify.assert_called_once()

    def test_safe_http_url_check(self):
        self.assertTrue(search.is_safe_http_url("https://example.com/a"))
        self.assertTrue(search.is_safe_http_url("http://example.com/a"))
        self.assertFalse(search.is_safe_http_url("file:///etc/passwd"))
        self.assertFalse(search.is_safe_http_url("javascript:alert(1)"))

    def test_notify_prefers_omarchy_notification_send_with_sanitized_text(self):
        with mock.patch.object(
            search.shutil,
            "which",
            side_effect=lambda name: "/usr/bin/omarchy-notification-send" if name == "omarchy-notification-send" else None,
        ), mock.patch.object(search.subprocess, "Popen") as m_popen:
            search.notify('<img src="https://example.invalid/x"> done')
            m_popen.assert_called_once()
            cmd = m_popen.call_args[0][0]
            self.assertEqual(cmd[0], "omarchy-notification-send")
            self.assertNotIn("<", cmd[-1])
            self.assertNotIn(">", cmd[-1])


if __name__ == "__main__":
    unittest.main()
