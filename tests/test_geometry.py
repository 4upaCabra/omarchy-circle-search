import os
import sys
import unittest

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "backend")))

import geometry  # noqa: E402


class TestGeometry(unittest.TestCase):
    def test_logical_to_physical_crop_hidpi(self):
        res_1x = geometry.logical_to_physical_crop(10, 20, 100, 50, 1.0, 1920, 1080)
        self.assertEqual(res_1x, {"x": 10, "y": 20, "w": 100, "h": 50})

        res_15x = geometry.logical_to_physical_crop(100, 200, 300, 150, 1.5, 3840, 2160)
        self.assertEqual(res_15x, {"x": 150, "y": 300, "w": 450, "h": 225})

        res_clamp = geometry.logical_to_physical_crop(1800, 1000, 500, 500, 2.0, 3840, 2160)
        self.assertEqual(res_clamp, {"x": 3600, "y": 2000, "w": 240, "h": 160})

    def test_viewport_crop_fractional_scale_1_2(self):
        # 1920x1080 physical display at scale 1.2 has logical viewport 1600x900
        res = geometry.logical_to_physical_crop_by_viewport(
            800, 450, 200, 100, 1600, 900, 1920, 1080
        )
        self.assertEqual(res, {"x": 960, "y": 540, "w": 240, "h": 120})


if __name__ == "__main__":
    unittest.main()
