# ORB-SLAM3 ROS 2

ROS 2 Jazzy wrappers for ORB-SLAM3. This repository pins ORB-SLAM3 and
Pangolin as Git submodules under `third_party/` and uses a mounted-source
Docker development workflow.

## Supported workflow

The supported image is a development image. It bind-mounts the ROS workspace
so source changes are available immediately inside the container. A standalone
runtime image without a source mount is intentionally not provided.

### Prerequisites

- Docker with NVIDIA Container Toolkit support for `--gpus all`.
- An X11 session on the host (`DISPLAY`, `xhost`, and `/tmp/.X11-unix`).
- A host user permitted to access required camera/USB devices. The runner
  exposes `/dev/video*` and `/dev/bus/usb` when available.

### Clone and build

Create a ROS 2 workspace, clone recursively, and build the development image:

```bash
mkdir -p ~/orbslam3_ros_ws/src
git clone --recurse-submodules https://gitlab.com/itrirobotics/software/perception/orb-slam3-ros \
  ~/orbslam3_ros_ws/src/orb_slam3_ros
cd ~/orbslam3_ros_ws/src/orb_slam3_ros
./docker/docker_build.sh
```

Build the mounted dependencies and ROS overlay:

```bash
./scripts/build.sh
```

The script builds Pangolin, ORB-SLAM3 and its third-party libraries from
`third_party/`, then creates the workspace overlay at `install/`.

## Raw Double Sphere fisheye monocular (evidence-backed profile)

The package supports visual-only monocular SLAM directly from a calibrated raw
Double Sphere (DS) image stream. It does **not** rectify, crop, or convert the
stream to a virtual pinhole image. Use this profile as the most reliable
configuration demonstrated for the calibrated cam0 sequence; it is a reference
setting, not a guarantee of stable tracking on another camera, calibration, or
scene.

### Settings

Start with a DS-monocular YAML containing the correct `Camera1.xi`,
`Camera1.alpha`, `Camera1.fx`, `Camera1.fy`, `Camera1.cx`, `Camera1.cy`, image
dimensions, and colour order for the selected raw camera. For the ORB settings,
use the profile below. These values were selected in controlled 1x replay of
772 calibrated frames; the committed example is
[`config/monocular/double_sphere_cam0.yaml`](config/monocular/double_sphere_cam0.yaml).

```yaml
Camera.type: "DoubleSphere"
ORBextractor.nFeatures: 2000
ORBextractor.scaleFactor: 2.0
ORBextractor.nLevels: 8
ORBextractor.iniThFAST: 20
ORBextractor.minThFAST: 10
ORBextractor.detector: "FAST"
ORBextractor.multiProjection: 0
ORBextractor.minCandidatesForFallback: 1
LocalMapping.dsMonocularBusyQueueLimit: 0
ORBmatcher.dsGlobalCandidateDiagnostic: 0
ORBmatcher.dsPatchDescriptorDiagnostic: 0
```

Do not copy the camera intrinsics from the example to another camera. DS
calibration and raw image dimensions must match exactly; the YAML, not
`CameraInfo`, is the authority for DS `xi` and `alpha`.

### Run

For dataset replay, run the supervised launcher from the package directory. It creates separate process groups for SLAM and `camera_dataset_replay`, then stops the peer (including ROS descendants) when either program exits or when you press `Ctrl-C`:

```bash
cd /workspace/orbslam3_ros_ws/src/orb_slam3_ros
./scripts/run_ds_monocular_replay.sh \
  /data/stereo-test/_0 \
  /data/stereo-test/_0-camchain.yaml \
  config/monocular/double_sphere_cam0.yaml \
  /cam_2/image_raw \
  1.0
```

Those are the default arguments for the standard dataset. Run it inside the configured ROS/Docker environment after `scripts/build.sh`.

For a live camera (or when replay is managed separately), run the existing `mono` executable and remap its relative `camera` subscription to the selected calibrated raw stream:

```bash
source /workspace/orbslam3_ros_ws/install/setup.bash
ros2 run orbslam3 mono \
  /workspace/orbslam3_ros_ws/src/orb_slam3_ros/third_party/ORB-SLAM3/Vocabulary/ORBvoc.txt \
  /workspace/orbslam3_ros_ws/src/orb_slam3_ros/config/monocular/double_sphere_cam0.yaml \
  --ros-args -r camera:=/cam_2/image_raw
```

For tracking-quality evaluation, replay at `playback_rate:=1.0`. A 10x replay
is useful to stress throughput, but dropped/backlogged frames make it unsuitable
for comparing tracking quality. The detailed topic/calibration runbook is
[Raw Double Sphere monocular SLAM](how-to-use-monocular-double-sphere.md).

### Limitations and likely failures

- This is visual-only monocular SLAM. Scale is unobservable, and initialization
  can fail on pure rotation, weak parallax, poor texture, or incorrect matches.
- The selected profile improved the tested sequence from 340 to 296
  local-map tracking failures and from 11 to 4 active-map resets. It did not
  demonstrate stable full-recording tracking or trajectory accuracy.
- Peripheral observations (roughly 90--135 degrees) remain the primary risk.
  Increasing keypoints, FAST fallback, AGAST, hybrid multi-projection features,
  busy local-mapper admission, and global raw-ORB search did not establish a
  reliable fix.
- Keep multi-projection disabled: the hybrid experiment increased peripheral
  features by 36.7 percent but increased front-end cost by 180.6 percent without
  demonstrating improved map stability.
- Keep the patch/BRISK diagnostic disabled. Tangent-plane ORB improved Hamming
  distance, but produced no geometry-valid peripheral match; BRISK was weaker,
  and the prototype cost about 1.17 seconds per sampled map point.
- A calibration mismatch, peripheral reprojection error, motion blur, or weak
  peripheral texture can still cause short maps, local-map tracking failures,
  and active-map resets.

The evidence and decisions behind this profile are recorded in the permanent
[TASK-0005 final evidence summary](.agent-workspace/plans/TASK-0005-double-sphere-monocular-slam.md#final-evidence-summary-and-operating-decision),
including M7 tuning, M8--M17 experiments, measurements, and deferred follow-up.

### Parse a Kalibr camchain and generate Double Sphere stereo settings

This converter is delivered by TASK-0002.

The package includes a converter for a Kalibr *camchain* YAML containing a
calibrated pair of Double Sphere cameras (`camera_model: ds`,
`distortion_model: none`). It reads the named `cam0`, `cam1`, ... entries and
writes an ORB-SLAM3 `File.version: "1.0"` stereo settings YAML without
rectifying the images.

For each selected camera, the converter requires these Kalibr fields:

```yaml
cam0:
  camera_model: ds
  distortion_model: none
  intrinsics: [xi, alpha, fx, fy, cx, cy]
  resolution: [width, height]

cam1:
  T_cn_cnm1:  # 4x4 rigid transform from the preceding Kalibr camera
    - [ ... ]
  camera_model: ds
  distortion_model: none
  intrinsics: [xi, alpha, fx, fy, cx, cy]
  resolution: [width, height]
```

The camera entries must be consecutively named from `cam0`; the selected
cameras must be distinct and have the same resolution. `intrinsics` maps
directly to `Camera1`/`Camera2` as `xi`, `alpha`, `fx`, `fy`, `cx`, and `cy`.
The converter follows and composes `T_cn_cnm1` entries through the chain, so
non-adjacent pairs such as `cam0` and `cam2` are supported.

Run it from the package root:

```bash
python3 tools/kalibr_to_orbslam_ds.py \
  /path/to/camchain.yaml \
  config/stereo/my_ds_pair.yaml \
  --left-camera cam0 \
  --right-camera cam2
```

`--left-camera` and `--right-camera` select an ordered stereo pair from the
Kalibr camchain. The generated `Stereo.T_c1_c2` maps coordinates from the
selected right-camera frame into the selected left-camera frame. Keep that
ordering aligned with the `left_image_topic` and `right_image_topic` used at
runtime; swapping either side requires regenerating the YAML.

For the supplied multi-camera example, the committed output was produced with:

```bash
python3 tools/kalibr_to_orbslam_ds.py \
  /media/v1-data/multi-cam-rig-system/2026-07-29/multi-cam/_0-camchain.yaml \
  config/stereo/multi_cam_ds_cam0_cam2.yaml \
  --left-camera cam0 \
  --right-camera cam2
```

The vendored core recognizes `Camera.type: "DoubleSphere"` for raw stereo
tracking. DS has no rectification path: always pass `false` as `do_rectify`.

### Run raw Double Sphere stereo

The `stereo` executable keeps its three positional arguments and adds ROS 2
parameters for the selected calibrated pair. For example:

```bash
ros2 run orbslam3 stereo /path/to/ORBvoc.txt \
  config/stereo/multi_cam_ds_cam0_cam2.yaml false \
  --ros-args \
  -p left_image_topic:=/cam_0/image_raw \
  -p right_image_topic:=/cam_2/image_raw \
  -p left_camera_info_topic:=/cam_0/camera_info \
  -p right_camera_info_topic:=/cam_2/camera_info \
  -p sync_queue_size:=10
```

Before the first image pair reaches tracking, both CameraInfo streams must
match the YAML `Camera.width`, `Camera.height`, `fx`, `fy`, `cx`, and `cy` for
their respective cameras. A mismatch logs the field and blocks tracking. The
node does not read, infer, or replace DS `xi`/`alpha` from CameraInfo: the
settings YAML remains the calibration authority.

### Run and verify

From the package root, start an interactive development shell:

```bash
./docker/docker_run.sh bash
```

Inside the container, source the overlay and confirm package discovery:

```bash
source /workspace/orbslam3_ros_ws/install/setup.bash
ros2 pkg list | grep -E '^orbslam3$'
```

`docker/docker_run.sh` enables Pangolin visualization and therefore requires
an X11 display. It forwards GPU access, network/IPC access, and available USB
and video devices. Do not run it on a host where granting those capabilities
is inappropriate.

### SMARTNav stereo bag

Run the helper from the package root. With no arguments it downloads the
SMARTNav bag to `bags/optitrack_flight_1` under the mounted workspace:

```bash
./scripts/run_smartnav_stereo.sh
```

Optional arguments are a ROS 2 bag directory, a ZED settings YAML file, and
the playback rate. Both supplied paths must be inside the workspace because
only that workspace is mounted into the container.

## Dependency pins

Initialize or update the pinned sources after an existing clone with:

```bash
git submodule update --init --recursive
```

The selected ORB-SLAM3 and Pangolin revisions are recorded by Git submodule
entries and documented in [ADR 0001](docs/adr/0001-pinned-dependencies-and-mounted-development.md).

## License and acknowledgments

See the upstream licenses in `third_party/ORB-SLAM3/License-gpl.txt` and
`third_party/Pangolin/LICENSE` before redistributing derived work. This package
builds on the upstream ORB-SLAM3 ROS 2 wrapper work.
