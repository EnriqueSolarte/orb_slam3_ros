# How to use native Double Sphere stereo fisheye settings

Task: TASK-0002

This guide runs the current native Double Sphere (DS) stereo implementation in
the `orb-slam3-ros-dev` Docker container started by `docker/docker_run.sh`.
DS input images are raw fisheye images: do not rectify them or convert them to
a virtual pinhole image.

## 1. Build the workspace in the container

From the `orb_slam3_ros` package root on the host, start the development
container and open an interactive shell:

```bash
./docker/docker_run.sh bash
```

`docker_run.sh` creates the `orb-slam3-ros-dev` container, mounts the ROS
workspace at `/workspace/orbslam3_ros_ws`, and uses host networking. Keep this
shell for the DS stereo process. Inside it, build and source the ROS workspace:

```bash
source /opt/ros/jazzy/setup.bash
cd /workspace/orbslam3_ros_ws
colcon build --packages-select orbslam3
source install/setup.bash
```

## 2. Create settings for the selected physical camera pair

The settings YAML selects an *ordered* pair: left camera first, right camera
second. It contains the two DS intrinsics and the right-to-left extrinsic
`Stereo.T_c1_c2`.

For the supplied multi-camera Kalibr recording, the names in the Kalibr
camchain and the ROS topic suffixes are different:

| Kalibr camera | ROS image topic | ROS CameraInfo topic |
| --- | --- | --- |
| `cam0` | `/cam_2/image_raw` | `/cam_2/camera_info` |
| `cam1` | `/cam_3/image_raw` | `/cam_3/camera_info` |
| `cam2` | `/cam_4/image_raw` | `/cam_4/camera_info` |

For example, if the live/replayed pair is `/cam_2` and `/cam_3`, create a
`cam0`-left / `cam1`-right YAML on the host (where the dataset path is
available):

```bash
cd /media/q200/kike/orbslam3_ros_jazzy_ws/dev-orbslam3-ros2-ws/src/orb_slam3_ros

python3 tools/kalibr_to_orbslam_ds.py \
  /media/v1-data/multi-cam-rig-system/2026-07-29/multi-cam/_0-camchain.yaml \
  config/stereo/multi_cam_ds_cam0_cam1.yaml \
  --left-camera cam0 \
  --right-camera cam1
```

The workspace is mounted at `/workspace/orbslam3_ros_ws` in the container, so
the resulting YAML is immediately available there. Do not use the existing
`multi_cam_ds_cam0_cam2.yaml` with `/cam_2` and `/cam_3`: it represents the
physical `/cam_2` and `/cam_4` pair instead.

## 3. Publish the four required ROS topics

Before or while starting DS stereo, ensure these topics are available for the
chosen `/cam_2` + `/cam_3` pair:

```text
/cam_2/image_raw
/cam_2/camera_info
/cam_3/image_raw
/cam_3/camera_info
```

The image streams must be raw fisheye images and have matching timestamps (or
timestamps sufficiently close for the configured approximate synchronizer).

The CameraInfo messages must use the corresponding image dimensions and these
matrix entries:

```text
K[0] = fx, K[4] = fy, K[2] = cx, K[5] = cy
```

CameraInfo does **not** encode the DS parameters `xi` and `alpha`. Those values
come only from the generated settings YAML.

`camera_dataset_replay` can publish the image and CameraInfo streams from the
supplied recording. Because both containers/processes use host networking, a
publisher on the host can be consumed by the Docker-based stereo node.

### Concrete `stereo-test` replay

For this example, the replay package and recording are:

```text
Replay package: /media/q200/kike/orbslam3_ros_jazzy_ws/dev-orbslam3-ros2-ws/src/camera_dataset_replay
Recording root: /media/v1-data/multi-cam-rig-system/2026-07-29/stereo-test
Recording images: .../stereo-test/_0
Kalibr camchain: .../stereo-test/_0-camchain.yaml
```

The camchain declares the selected left/right pair as Kalibr `cam0` and
`cam1`, which publish `/cam_2` and `/cam_3` respectively. Generate the DS
settings from this exact camchain, rather than a similarly named recording:

```bash
cd /media/q200/kike/orbslam3_ros_jazzy_ws/dev-orbslam3-ros2-ws/src/orb_slam3_ros

python3 tools/kalibr_to_orbslam_ds.py \
  /media/v1-data/multi-cam-rig-system/2026-07-29/stereo-test/_0-camchain.yaml \
  config/stereo/stereo_test_cam0_cam1.yaml \
  --left-camera cam0 \
  --right-camera cam1
```

The repository also contains the validated version of
`config/stereo/stereo_test_cam0_cam1.yaml`. Its camera parameters and transform
come from the command above, while its ORB extractor settings were tuned on the
recording to 2,000 features, a 1.5 scale factor, and 6 pyramid levels. Running
the converter again replaces those three values with converter defaults, so
retain or reapply the validated tuning unless the dataset or evaluation goal
changes.

The container created by the current `docker/docker_run.sh` mounts the
workspace and therefore the DS package, but it does **not** mount
`/media/v1-data`. Thus, run DS stereo inside the container and run
`camera_dataset_replay` in a separate host terminal; Docker host networking
lets the container subscribe to the host publisher's topics. Do not copy the
dataset into the workspace merely to make it visible.

In the separate host terminal:

```bash
source /opt/ros/jazzy/setup.bash
cd /media/q200/kike/orbslam3_ros_jazzy_ws/dev-orbslam3-ros2-ws
colcon build --packages-select camera_dataset_replay
source install/setup.bash

ros2 run camera_dataset_replay replay_camera --ros-args \
  -p recording_directory:=/media/v1-data/multi-cam-rig-system/2026-07-29/stereo-test/_0 \
  -p calibration_path:=/media/v1-data/multi-cam-rig-system/2026-07-29/stereo-test/_0-camchain.yaml \
  -p playback_rate:=1.0 \
  -p loop:=true
```

`loop:=true` keeps the publisher alive while the DS process starts. The replay
node publishes all three calibrated streams; DS stereo subscribes only to the
selected `/cam_2` and `/cam_3` topics.

## 4. Run DS stereo inside `orb-slam3-ros-dev`

Return to the shell opened through `./docker/docker_run.sh bash`. After
sourcing the overlay in step 1, run:

```bash
ros2 run orbslam3 stereo \
  /workspace/orbslam3_ros_ws/src/orb_slam3_ros/third_party/ORB-SLAM3/Vocabulary/ORBvoc.txt \
  /workspace/orbslam3_ros_ws/src/orb_slam3_ros/config/stereo/stereo_test_cam0_cam1.yaml \
  false \
  --ros-args \
  -p left_image_topic:=/cam_2/image_raw \
  -p right_image_topic:=/cam_3/image_raw \
  -p left_camera_info_topic:=/cam_2/camera_info \
  -p right_camera_info_topic:=/cam_3/camera_info \
  -p sync_queue_size:=10
```

The third positional argument is `do_rectify`. It must be `false` for DS. The
node rejects `do_rectify=true` for a DS settings file.

For the existing `cam0`-left / `cam2`-right settings file, keep the same
command but use `multi_cam_ds_cam0_cam2.yaml` and replace the right image and
CameraInfo topics with `/cam_4/image_raw` and `/cam_4/camera_info`.

## 5. Confirm startup before interpreting tracking

For DS settings, the node must report:

```text
DoubleSphere CameraInfo validation enabled
Left CameraInfo matches the DS YAML
Right CameraInfo matches the DS YAML
```

Tracking does not receive image pairs until both messages have passed. If a
field disagrees, the node reports the mismatching side and field, then blocks
tracking instead of silently altering calibration.

## Troubleshooting

| Symptom | Meaning and action |
| --- | --- |
| `CameraInfo ... incompatible with the DS YAML` | Check image size and `K[0]`, `K[4]`, `K[2]`, `K[5]`; regenerate the YAML from the same Kalibr camchain if necessary. |
| Waiting for both CameraInfo streams | Verify both `camera_info` topics are published after the DS node starts. |
| `do_rectify=false` error | Run with the literal third argument `false`; DS operates on raw fisheye images. |
| No stereo tracking after validation succeeds | Confirm left/right topic selection, timestamps, image encodings, and scene/motion quality. This is runtime evidence to investigate, not a reason to change calibration automatically. |
| DS YAML exists on host but not in container | Generate it under the mounted workspace (`src/orb_slam3_ros/config/stereo/`), not under an unmounted host directory. |
