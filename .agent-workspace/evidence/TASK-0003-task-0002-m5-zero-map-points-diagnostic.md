# TASK-0003 diagnostic from TASK-0002 M5: stereo initialization creates zero map points

- Status: open
- Date observed: 2026-08-04
- Task: TASK-0003
- Parent task: TASK-0002
- Parent milestone: M5 — Raw dataset evaluation
- Environment: `orb-slam3-ros-dev`

## Problem statement

The native Double Sphere stereo node accepts the selected raw camera streams
and reaches ORB-SLAM3 stereo initialization, but the initial map contains zero
map points. The next tracking attempt finds fewer than 15 matches against the
reference keyframe, tracking fails, and ORB-SLAM3 resets the active map.

The evidence locates the failure between image ingestion and usable stereo
map-point creation. It does not yet show whether the first failing stage is ORB
extraction, left/right correspondence, DS triangulation or reprojection
filtering, synchronization, or calibration consistency.

## Reproduction

Replay:

```sh
ros2 run camera_dataset_replay replay_camera --ros-args \
  -p recording_directory:=/data/stereo-test/_0 \
  -p calibration_path:=/data/stereo-test/_0-camchain.yaml \
  -p playback_rate:=10.0
```

DS stereo inside `orb-slam3-ros-dev`:

```sh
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

Observed output:

```text
mnInitialFrameId = 61
32 Frames set to lost
First KF:32; Map init KF:31
New Map created with 0 points
TRACK_REF_KF: Less than 15 matches!!
Fail to track local map!
LM: Active map reset recieved
LM: Active map reset, waiting...
LM: Reseting current map in Local Mapping...
LM: End reseting Local Mapping...
```

## Evidence and interpretation

- `New Map created with 0 points` is the primary failure: stereo
  initialization did not produce usable map points.
- The fewer-than-15 reference-keyframe matches and active-map reset are
  downstream consequences, not the original cause.
- No green feature markers were visible. This is relevant but does not prove
  that ORB extraction returned zero features; the overlay can depend on later
  association and tracking state.
- The run used `playback_rate:=10.0`, so timing and synchronization remain
  variables.

## Open hypotheses

These are unverified possibilities:

1. ORB extraction yields too few usable keypoints in one or both images.
2. Keypoints exist, but stereo matching yields too few candidates.
3. Candidates exist, but DS epipolar, triangulation, positive-depth, or
   reprojection checks reject them.
4. Topics, timestamps, encodings, or ordered-pair calibration are inconsistent
   at runtime despite CameraInfo validation.
5. Ten-times replay causes dropped or poorly synchronized pairs.

## Next diagnostic action

First repeat the live run at `playback_rate:=1.0` and record topic rates and
paired timestamp deltas. If the map still contains zero points, run one known
synchronized pair through the production ORB/DS paths and record:

1. decoded dimensions, encoding, and timestamps;
2. left and right extracted keypoints;
3. stereo correspondence candidates;
4. epipolar-test acceptances;
5. successful DS triangulations;
6. positive-depth and reprojection-filter acceptances;
7. final map points created.

This identifies the first failing boundary without changing calibration or
weakening rejection thresholds speculatively.

## Completion condition

The first stage that reduces a valid synchronized pair to zero usable map
points is identified with recorded counts and a reproducible command. Any code
fix must then be validated with both the focused diagnostic and M5 live replay.

## Traceability

- Child task: `.agent-workspace/tasks/TASK-0003-task-0002-m5-diagnose-ds-stereo-zero-map-points.md`
- Parent task: `.agent-workspace/tasks/TASK-0002-native-double-sphere-stereo-support.md`
- Child plan: `.agent-workspace/plans/TASK-0003-task-0002-m5-diagnose-ds-stereo-zero-map-points.md`
- Parent plan: `.agent-workspace/plans/TASK-0002-native-double-sphere-stereo-support.md`
- Runbook: `how-to-use-stereo-fish-eye-setting.md`
- Relevant core paths: `third_party/ORB-SLAM3/src/Tracking.cc` and
  `third_party/ORB-SLAM3/src/Frame.cc`

## 2026-08-04 static code finding

Current code provides a concrete defect candidate:

1. The DS stereo Frame constructor leaves overlap bounds at `[0, -1]`.
2. `ORBextractor::operator()` therefore classifies every keypoint outside the
   overlap, stores it in the leading mono region, and returns
   `monoIndex == keypoint_count`.
3. `ComputeStereoFishEyeMatches()` constructs its keypoint and descriptor
   ranges from `monoLeft` / `monoRight` to the end.
4. For DS those ranges are empty, so brute-force stereo matching cannot produce
   a match and stereo initialization creates zero map points.

Evidence paths:
`third_party/ORB-SLAM3/src/Frame.cc:1067-1081,1141-1185` and
`third_party/ORB-SLAM3/src/ORBextractor.cc:1086-1167`.

This code evidence disproves neither successful ORB extraction nor runtime
transport. M1 must still confirm the actual counts on the supplied pair before
the correction is approved.

## 2026-08-04 approved diagnostic experiment

The TASK-0003 vendor branch classifies the complete DS image width as stereo-eligible and prints extracted, mono-prefix, eligible-descriptor, KNN-query, ratio-match, and triangulation counts. No threshold or calibration changed.

The experiment was built and run directly inside `orb-slam3-ros-dev`. The focused Double Sphere CTest selection passed 3/3. The first pair reported 1,011 left and 1,007 right eligible features, 110 ratio matches, 84 triangulated points, and `New Map created with 84 points`. The second pair reported 1,007 left and 1,008 right features, 106 ratio matches, and 73 triangulated points before aborting with `double free or corruption (out)`.

This confirms the empty-range cause and proves that full-image classification restores non-zero initialization. It is not yet an acceptable production correction because the newly reachable subsequent tracking path corrupts heap memory; M5 owns that follow-up.
