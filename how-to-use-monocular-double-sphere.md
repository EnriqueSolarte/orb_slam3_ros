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

For an automatically supervised paired replay, use the package runner. It starts SLAM and `camera_dataset_replay` in separate process groups and stops the complete job when either one exits or when you press `Ctrl-C`:

```bash
cd /workspace/orbslam3_ros_ws/src/orb_slam3_ros
./scripts/run_ds_monocular_replay.sh \
  /data/stereo-test/_0 \
  /data/stereo-test/_0-camchain.yaml \
  config/monocular/double_sphere_cam0.yaml \
  /cam_2/image_raw \
  1.0
```

The command uses those same paths as defaults, so `./scripts/run_ds_monocular_replay.sh` is sufficient for the standard dataset. It must run in the configured ROS/Docker environment after `scripts/build.sh`. This runner is the supported way to avoid orphaned processes; manually launching the two commands below requires stopping both yourself.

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

## Evidence-backed limits

The M7 raw-ORB profile is the most reliable configuration measured on this
calibrated cam0 sequence: a controlled 1x replay reduced local-map failures
from 340 to 296 and active-map resets from 11 to 4. It does not establish
stable full-recording tracking or trajectory accuracy, especially in the
90--135-degree peripheral region. For the selected settings, known failure
modes, and the M7--M17 evidence behind them, see the
[README DS monocular guide](README.md#raw-double-sphere-fisheye-monocular-evidence-backed-profile)
and the [TASK-0005 final evidence summary](.agent-workspace/plans/TASK-0005-double-sphere-monocular-slam.md#final-evidence-summary-and-operating-decision).
