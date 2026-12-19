import os
import stat
import sys
import tempfile
import unittest

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "backend")))

import config  # noqa: E402


class TestConfig(unittest.TestCase):
    def test_defaults_have_no_api_or_cli_fields(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = os.path.join(tmp, "circle-search", "config.json")
            defaults = config.load_config(path)
            self.assertEqual(defaults["defaultSearchEngine"], "google_lens")
            self.assertTrue(defaults["searchAutoPaste"])
            self.assertEqual(defaults["searchAutoPasteDelaySec"], 2.2)
            self.assertEqual(defaults["geminiWebappUrl"], "https://gemini.google.com/app?hl=ru")
            self.assertEqual(defaults["geminiDefaultPrompt"], "Объясни, что на картинке")
            self.assertTrue(defaults["geminiAutoSend"])
            self.assertFalse(defaults["geminiNewWindow"])
            self.assertEqual(defaults["geminiLaunchDelaySec"], 2.5)
            self.assertTrue(defaults["closeAfterBrowserSearch"])
            for removed_key in (
                "defaultAiProvider",
                "enableLocalCli",
                "cliAgent",
                "cliCustomCommand",
                "geminiApiKey",
                "geminiModel",
                "geminiGrounding",
                "openaiBaseUrl",
                "openaiApiKey",
                "openaiModel",
            ):
                self.assertNotIn(removed_key, defaults)

    def test_save_permissions_and_migration_from_old_config(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = os.path.join(tmp, "circle-search", "config.json")
            os.makedirs(os.path.dirname(path), exist_ok=True)
            with open(path, "w", encoding="utf-8") as fh:
                fh.write(
                    '{"defaultSearchEngine": "tineye", "defaultAiProvider": "cli", '
                    '"enableLocalCli": true, "cliAgent": "opencode", "geminiApiKey": "old-secret"}'
                )

            migrated = config.load_config(path)
            self.assertEqual(migrated["defaultSearchEngine"], "google_lens")
            for removed_key in ("defaultAiProvider", "enableLocalCli", "cliAgent", "geminiApiKey"):
                self.assertNotIn(removed_key, migrated)

            saved = config.save_config(
                {
                    "defaultSearchEngine": "bing",
                },
                path,
            )
            self.assertEqual(saved["defaultSearchEngine"], "google_lens")

            saved = config.save_config(
                {
                    "defaultSearchEngine": "yandex",
                    "searchAutoPaste": False,
                    "searchAutoPasteDelaySec": 1.8,
                    "geminiNewWindow": True,
                    "geminiLaunchDelaySec": 3.5,
                    "unknownField": "ignored",
                    "enableLocalCli": True,
                },
                path,
            )
            self.assertEqual(saved["defaultSearchEngine"], "yandex")
            self.assertFalse(saved["searchAutoPaste"])
            self.assertEqual(saved["searchAutoPasteDelaySec"], 1.8)
            self.assertTrue(saved["geminiNewWindow"])
            self.assertEqual(saved["geminiLaunchDelaySec"], 3.5)
            self.assertNotIn("unknownField", saved)
            self.assertNotIn("enableLocalCli", saved)

            mode = stat.S_IMODE(os.stat(path).st_mode)
            self.assertEqual(mode, 0o600)


if __name__ == "__main__":
    unittest.main()
