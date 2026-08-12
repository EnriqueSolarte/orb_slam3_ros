# Raw Double Sphere monocular SLAM

TASK-0005 M4 provides a reproducible configuration for visual-only monocular
ORB-SLAM3 from raw, calibrated Double Sphere images. It uses the existing
`mono` executable and does not rectify, crop, or project images into a virtual
pinhole camera.

## Calibration authority

[`config/monocular/double_sphere_cam0.yaml`](config/monocular/double_sphere_cam0.yaml)
contains the DS calibration for Kalibr `cam0`, copied from the dataset-validated
`config/stereo/stereo_test_cam0_cam1.yaml` camera-1 values. The parameter order
is `[xi, alpha, fx, fy, cx, cy]`; keep the YAML dimensions and raw image stream
consistent with that calibration.

The supplied dataset maps Kalibr `cam0` to `/cam_2/image_raw`. This mapping is
input-specific: use the equivalent raw image topic for another calibrated
camera, and generate/maintain a settings file with that camera's own DS values.

## Run

Inside the configured ROS/Docker development environment, source the workspace
and run the existing monocular node with the ORB vocabulary and DS settings:

```bash
ros2 run orbslam3 mono \
  /workspace/orbslam3_ros_ws/src/orb_slam3_ros/third_party/ORB-SLAM3/Vocabulary/ORBvoc.txt \
  /workspace/orbslam3_ros_ws/src/orb_slam3_ros/config/monocular/double_sphere_cam0.yaml \
  --ros-args -r camera:=/cam_2/image_raw
```

The executable subscribes to the relative topic `camera`; the remap selects the
raw calibrated image stream without adding a second transport path. It does not
subscribe to `CameraInfo`, because DS `xi` and `alpha` are not represented by
that ROS message and the YAML is the calibration authority.

## Current limits

This configuration proves settings construction and invocation only. It does
not yet claim a successful raw replay, map creation, stable tracking, or
full-field-of-view runtime compatibility; those measurements and any
proof-required downstream corrections belong to TASK-0005 M5.
