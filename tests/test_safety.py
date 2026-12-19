import glob
import json
import os
import re
import sys
import unittest

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(ROOT, "backend"))

import search  # noqa: E402


class TestSafetyAndI18n(unittest.TestCase):
    def test_all_qml_text_items_use_plain_text(self):
        qml_files = sorted(
            glob.glob(os.path.join(ROOT, "ui", "*.qml"))
            + [os.path.join(ROOT, "BarWidget.qml"), os.path.join(ROOT, "Service.qml")]
        )
        missing = []
        for path in qml_files:
            with open(path, "r", encoding="utf-8") as fh:
                content = fh.read()
            for match in re.finditer(r"\bText\s*\{", content):
                pos = match.end()
                depth = 1
                i = pos
                while i < len(content) and depth > 0:
                    if content[i] == "{":
                        depth += 1
                    elif content[i] == "}":
                        depth -= 1
                    i += 1
                block = content[pos : i - 1]
                if "textFormat: Text.PlainText" not in block:
                    line = content[: match.start()].count("\n") + 1
                    missing.append(f"{os.path.relpath(path, ROOT)}:{line}")
        self.assertEqual(missing, [], f"Text items missing PlainText: {missing}")

    def test_sanitize_notification_text_neutralizes_markup_and_control_chars(self):
        raw = '<img src="https://example.invalid/tracker">\n<b>test</b>\x00'
        safe = search.sanitize_notification_text(raw)
        self.assertNotIn("<", safe)
        self.assertNotIn(">", safe)
        self.assertNotIn("\n", safe)
        self.assertNotIn("\x00", safe)
        self.assertLessEqual(len(search.sanitize_notification_text("a" * 1000)), 400)

    def test_i18n_catalogs_match_keys_and_placeholders(self):
        en_path = os.path.join(ROOT, "i18n", "en.json")
        ru_path = os.path.join(ROOT, "i18n", "ru.json")
        with open(en_path, "r", encoding="utf-8") as fh:
            en = json.load(fh)
        with open(ru_path, "r", encoding="utf-8") as fh:
            ru = json.load(fh)

        self.assertEqual(set(en.keys()), set(ru.keys()))
        for key in en:
            self.assertIsInstance(en[key], str)
            self.assertIsInstance(ru[key], str)
            self.assertTrue(en[key].strip(), f"empty en value for {key}")
            self.assertTrue(ru[key].strip(), f"empty ru value for {key}")
            self.assertEqual(
                "%1" in en[key],
                "%1" in ru[key],
                f"placeholder mismatch for {key}",
            )


if __name__ == "__main__":
    unittest.main()
