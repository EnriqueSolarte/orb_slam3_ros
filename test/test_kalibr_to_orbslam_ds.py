import importlib.util
import tempfile
import unittest
from pathlib import Path

import cv2
import yaml


MODULE_PATH = Path(__file__).parents[1] / "tools" / "kalibr_to_orbslam_ds.py"
SPEC = importlib.util.spec_from_file_location("kalibr_to_orbslam_ds", MODULE_PATH)
converter = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(converter)


def transform(tx: float) -> list[list[float]]:
    return [[1.0, 0.0, 0.0, tx], [0.0, 1.0, 0.0, 0.0], [0.0, 0.0, 1.0, 0.0], [0.0, 0.0, 0.0, 1.0]]


class KalibrConverterTest(unittest.TestCase):
    def setUp(self):
        self.camchain = {
            "cam0": {"camera_model": "ds", "distortion_model": "none", "intrinsics": [0.1, 0.5, 100.0, 101.0, 50.0, 51.0], "resolution": [640, 480]},
            "cam1": {"T_cn_cnm1": transform(1.0), "camera_model": "ds", "distortion_model": "none", "intrinsics": [0.2, 0.6, 110.0, 111.0, 55.0, 56.0], "resolution": [640, 480]},
            "cam2": {"T_cn_cnm1": transform(2.0), "camera_model": "ds", "distortion_model": "none", "intrinsics": [0.3, 0.7, 120.0, 121.0, 60.0, 61.0], "resolution": [640, 480]},
        }

    def test_non_adjacent_pair_composes_right_to_left_transform(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "camchain.yaml"
            path.write_text(yaml.safe_dump(self.camchain), encoding="utf-8")
            settings = converter.convert(path, "cam0", "cam2")
        self.assertIn("Camera1.xi: 0.10000000000000001", settings)
        self.assertIn("Camera2.alpha: 0.69999999999999996", settings)
        self.assertIn("data: [ 1, 0, 0, -3", settings)

    def test_output_loads_with_opencv_filestorage(self):
        with tempfile.TemporaryDirectory() as directory:
            camchain_path = Path(directory) / "camchain.yaml"
            output_path = Path(directory) / "settings.yaml"
            camchain_path.write_text(yaml.safe_dump(self.camchain), encoding="utf-8")
            output_path.write_text(converter.convert(camchain_path, "cam1", "cam2"), encoding="utf-8")
            storage = cv2.FileStorage(str(output_path), cv2.FILE_STORAGE_READ)
            self.assertTrue(storage.isOpened())
            self.assertEqual(storage.getNode("Camera.type").string(), "DoubleSphere")
            self.assertAlmostEqual(storage.getNode("Stereo.T_c1_c2").mat()[0, 3], -2.0)
            storage.release()

    def test_rejects_non_ds_camera(self):
        self.camchain["cam1"]["camera_model"] = "pinhole"
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "camchain.yaml"
            path.write_text(yaml.safe_dump(self.camchain), encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "camera_model: ds"):
                converter.convert(path, "cam0", "cam1")


if __name__ == "__main__":
    unittest.main()
