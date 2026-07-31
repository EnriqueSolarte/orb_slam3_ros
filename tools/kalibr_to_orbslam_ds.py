#!/usr/bin/env python3
"""Convert a Kalibr Double Sphere camchain into ORB-SLAM3 stereo settings."""

import argparse
from pathlib import Path
from typing import Any

import yaml


def identity() -> list[list[float]]:
    return [[1.0 if row == column else 0.0 for column in range(4)] for row in range(4)]


def matmul(left: list[list[float]], right: list[list[float]]) -> list[list[float]]:
    return [
        [sum(left[row][index] * right[index][column] for index in range(4)) for column in range(4)]
        for row in range(4)
    ]


def invert_rigid(transform: list[list[float]]) -> list[list[float]]:
    rotation = [[transform[row][column] for column in range(3)] for row in range(3)]
    translation = [transform[row][3] for row in range(3)]
    inverse_rotation = [[rotation[column][row] for column in range(3)] for row in range(3)]
    inverse_translation = [
        -sum(inverse_rotation[row][column] * translation[column] for column in range(3))
        for row in range(3)
    ]
    return [inverse_rotation[row] + [inverse_translation[row]] for row in range(3)] + [[0.0, 0.0, 0.0, 1.0]]


def validate_transform(value: Any, camera_name: str) -> list[list[float]]:
    if not isinstance(value, list) or len(value) != 4 or any(not isinstance(row, list) or len(row) != 4 for row in value):
        raise ValueError(f"{camera_name}.T_cn_cnm1 must be a 4x4 matrix")
    transform = [[float(element) for element in row] for row in value]
    if transform[3] != [0.0, 0.0, 0.0, 1.0]:
        raise ValueError(f"{camera_name}.T_cn_cnm1 must be a rigid homogeneous transform")
    return transform


def camera_poses(camchain: dict[str, Any]) -> dict[str, list[list[float]]]:
    poses: dict[str, list[list[float]]] = {}
    current = identity()
    for index in range(len(camchain)):
        name = f"cam{index}"
        if name not in camchain:
            raise ValueError("Kalibr cameras must be consecutively named cam0, cam1, ...")
        if index:
            current = matmul(validate_transform(camchain[name].get("T_cn_cnm1"), name), current)
        poses[name] = current
    return poses


def selected_camera(camchain: dict[str, Any], name: str) -> dict[str, Any]:
    try:
        camera = camchain[name]
    except KeyError as error:
        raise ValueError(f"selected camera {name!r} is absent from the camchain") from error
    if camera.get("camera_model") != "ds" or camera.get("distortion_model") != "none":
        raise ValueError(f"{name} must use Kalibr camera_model: ds and distortion_model: none")
    intrinsics = camera.get("intrinsics")
    resolution = camera.get("resolution")
    if not isinstance(intrinsics, list) or len(intrinsics) != 6:
        raise ValueError(f"{name}.intrinsics must be [xi, alpha, fx, fy, cx, cy]")
    if not isinstance(resolution, list) or len(resolution) != 2:
        raise ValueError(f"{name}.resolution must be [width, height]")
    return camera


def format_number(value: float) -> str:
    return format(float(value), ".17g")


def render_settings(left_name: str, left: dict[str, Any], right_name: str, right: dict[str, Any], transform: list[list[float]]) -> str:
    if left["resolution"] != right["resolution"]:
        raise ValueError("selected cameras must have the same image resolution")
    lines = ["%YAML:1.0", "", f"# Generated from Kalibr cameras {left_name} (left) and {right_name} (right).", 'File.version: "1.0"', 'Camera.type: "DoubleSphere"', ""]
    for prefix, camera in (("Camera1", left), ("Camera2", right)):
        for key, value in zip(("xi", "alpha", "fx", "fy", "cx", "cy"), camera["intrinsics"]):
            lines.append(f"{prefix}.{key}: {format_number(value)}")
    width, height = left["resolution"]
    flattened = ", ".join(format_number(value) for row in transform for value in row)
    lines.extend((
        "", "Stereo.T_c1_c2: !!opencv-matrix", "  rows: 4", "  cols: 4", "  dt: f", f"  data: [ {flattened} ]", "",
        f"Camera.width: {int(width)}", f"Camera.height: {int(height)}", "Camera.fps: 20", "Camera.RGB: 1", "Stereo.ThDepth: 40.0", "",
        "ORBextractor.nFeatures: 1000", "ORBextractor.scaleFactor: 1.2", "ORBextractor.nLevels: 8", "ORBextractor.iniThFAST: 20", "ORBextractor.minThFAST: 7", "",
        "Viewer.KeyFrameSize: 0.05", "Viewer.KeyFrameLineWidth: 1.0", "Viewer.GraphLineWidth: 1.0", "Viewer.PointSize: 2.0", "Viewer.CameraSize: 0.05", "Viewer.CameraLineWidth: 2.0", "Viewer.ViewpointX: 0.0", "Viewer.ViewpointY: -10.0", "Viewer.ViewpointZ: -0.1", "Viewer.ViewpointF: 2000.0", "",
    ))
    return "\n".join(lines)


def convert(camchain_path: Path, left_name: str, right_name: str) -> str:
    with camchain_path.open(encoding="utf-8") as stream:
        camchain = yaml.safe_load(stream)
    if not isinstance(camchain, dict) or left_name == right_name:
        raise ValueError("camchain must be a mapping and left/right cameras must differ")
    poses = camera_poses(camchain)
    left = selected_camera(camchain, left_name)
    right = selected_camera(camchain, right_name)
    return render_settings(left_name, left, right_name, right, matmul(poses[left_name], invert_rigid(poses[right_name])))


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("camchain", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--left-camera", required=True)
    parser.add_argument("--right-camera", required=True)
    args = parser.parse_args()
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(convert(args.camchain, args.left_camera, args.right_camera), encoding="utf-8")


if __name__ == "__main__":
    main()
