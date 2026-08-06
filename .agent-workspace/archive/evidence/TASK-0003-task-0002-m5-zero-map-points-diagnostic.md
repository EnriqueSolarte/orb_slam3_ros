# TASK-0003 diagnostic from TASK-0002 M5: stereo initialization creates zero map points

- Status: resolved and archived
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

- Child task: `.agent-workspace/archive/TASK-0003-task-0002-m5-diagnose-ds-stereo-zero-map-points.md`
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

## 2026-08-04 M5 AddressSanitizer findings

A fully instrumented ORB-SLAM3, g2o, and ROS stereo executable replayed the
dataset at `playback_rate:=1.0`. The first report was an invalid free in
`g2o::HyperGraph::clear()` after `Optimizer::PoseOptimization()`. ASan showed
that the pointer was 16 bytes inside a 288-byte allocation originating in
Eigen's `handmade_aligned_malloc()` through
`VertexSE3Expmap::operator new()`.

Generated compiler flags explained the mismatch: ORB-SLAM3 uses C++14, while
standalone g2o had no standard option and GCC 13 therefore used C++17. Eigen's
aligned allocation macro emits custom `new/delete` under C++14 but is empty when
C++17 over-alignment is available. Consequently, ORB-SLAM3 allocated with the
custom allocator and g2o's deleting destructor called global sized `delete` on
the interior aligned pointer.

This is not a ROS image-lifetime defect. `StereoSlamNode::GrabStereo()` calls
`System::TrackStereo()` synchronously, and `System::TrackStereo()` clones both
images before tracking. The invalid operation occurs during local optimizer
teardown.

As a confirmation experiment, instrumented g2o was rebuilt with
`CMAKE_CXX_STANDARD=14` and `CMAKE_CXX_STANDARD_REQUIRED=ON`. The same 1x replay
created 84 map points from the first pair and produced 73 triangulations from
the second without the g2o bad-free. ASan then exposed the next defect:

```text
AddressSanitizer: heap-buffer-overflow
READ of size 8
ORB_SLAM3::FrameDrawer::Update(Tracking*)  FrameDrawer.cc:425
```

`FrameDrawer::Update()` loops over combined left-plus-right map-point and outlier
arrays, but obtains display coordinates from `mvCurrentKeys[i]` for every index.
That vector contains only left-camera keypoints, so a relevant right-camera
index reads beyond it. The right coordinate must come from
`mvCurrentKeysRight[i - Nleft]`.

## Proposed correction boundary

1. Require C++14 for standalone g2o so its Eigen-visible ABI matches ORB-SLAM3.
2. Select left or right keypoints explicitly in `FrameDrawer::Update()` while
   preserving the combined indexing of `mvpMapPoints` and `mvbOutlier`.
3. Cover both camera sides and both matched/outlier branches with a focused
   regression, rebuild with ASan, and repeat the 1x replay through the former
   second-frame failure.

The proposal does not alter calibration, DS geometry, thresholds, ROS message
ownership, viewer concurrency, or the full-image overlap correction. Full
772-frame validation remains a later milestone.

## 2026-08-04 M3 result and M6 finding

Vendor commit `4da5914` aligns standalone g2o with ORB-SLAM3's C++14 build and
corrects `FrameDrawer` left/right keypoint selection. The focused ASan CTest
selection passed 4/4, including the new combined-index regression. The ROS ASan
build also completed.

At 1x, replay passed both prior second-frame failures and processed further
pairs. After tracking reported a local-map failure and entered relocalization,
ASan reported a new heap-buffer-overflow at `ORBmatcher.cc:1973`:

```text
ORBmatcher::SearchByProjection(Frame&, KeyFrame*, ...)  ORBmatcher.cc:1973
Tracking::Relocalization()                              Tracking.cc:3718
```

The loop iterates the keyframe's combined `NLeft + NRight` map-point vector,
but the orientation check reads `pKF->mvKeysUn[i]`, which contains left-camera
keypoints only. A right-camera map-point index therefore reads beyond that
vector. M6 owns the corresponding left/right keypoint translation and focused
regression before full replay resumes.

## 2026-08-04 M6 result and M7 finding

Vendor commit `28ecb3e` resolves relocalization orientation keypoints through
the keyframe's combined left/right representation. Its focused regression
covers the left boundary, right offset, monocular form, and past-end rejection.
With leak detection disabled to match the existing runtime ASan policy, all
five CTests passed.

The 1x replay passed the former `ORBmatcher.cc:1973` boundary and reported
`Relocalized!!`. ASan then stopped the local-mapping thread at a later defect:

```text
AddressSanitizer: heap-buffer-overflow
READ of size 4
LocalMapping::CreateNewMapPoints()  LocalMapping.cc:500
```

`idx2` is a combined keyframe index and may select
`mvKeysRight[idx2 - NLeft]`. The same code unconditionally reads
`mvuRight[idx2]`, but dual-camera `mvuRight` stores only `NLeft` classic
rectified-stereo slots and does not represent the second camera. The read is
therefore invalid for a right-camera match. M7 will short-circuit rectified
coordinate and depth access whenever `mpCamera2` is present, preserving the
existing dual-camera triangulation path.

## 2026-08-04 M7 result and M8 finding

Vendor commit `161b12a` prevents dual-camera local mapping from reading the
left-only rectified coordinate/depth arrays with combined right-camera indices.
The focused test proves that a large dual-camera index does not touch an empty
rectified vector, while classic rectified access remains bounds checked. All
six ASan CTests passed.

Replay passed the former `LocalMapping.cc:500` boundary and reached local bundle
adjustment. ASan then reported:

```text
AddressSanitizer: stack-use-after-scope
EdgeSE3ProjectXYZ::linearizeOplus()  OptimizableTypes.cpp:152
Optimizer::LocalBundleAdjustment()   Optimizer.cc:1411
```

At line 150, `auto projectJac = -pCamera->projectJac(xyz_trans)` deduces an
Eigen lazy negation expression. That expression references the matrix returned
by `projectJac()`, but the returned temporary expires at the semicolon. Lines
152 and 159 then evaluate the dangling expression. M8 will materialize it as an
explicit `Eigen::Matrix<double, 2, 3>` without changing the Jacobian formula.

## 2026-08-04 M8 result and M9 finding

Vendor commit `f5cf12e` materializes the negated projection Jacobian as an
explicit `Eigen::Matrix<double, 2, 3>`. All six ASan CTests passed, and replay
continued through local bundle adjustment without the prior lifetime report.

ASan next reported a heap-buffer-overflow in
`LocalMapping::KeyFrameCulling()` at line 968. The function loops over the
combined map-point array, including the duplicate right-camera observation,
but applies `mvDepth[i]` unconditionally for every non-monocular feature.
`mvDepth` has only `NLeft` entries for dual-camera frames, so the right index is
outside the vector. The adjacent right-octave selection also uses
`mvKeysRight[i]` instead of `mvKeysRight[i - NLeft]`. M9 will evaluate close
depth only through the left observation and correct the right offset without
changing culling thresholds.

## 2026-08-04 M9 result

Vendor commit `5ebad2f` filters close-depth observations through the left slot
only and subtracts `NLeft` before right-keypoint octave access. The extended
focused regression verifies close, invalid, duplicated-right, and out-of-range
depth behavior. All six ASan CTests passed.

The boundary replay continued through repeated local bundle adjustments,
keyframe-culling cycles, relocalizations, and active-map resets without
producing an M9 ASan log. M4 is therefore unblocked for a fresh complete
772-frame replay.

## 2026-08-04 M4 complete branch replay

The final branch replay used `/data/stereo-test/_0` with
`/data/stereo-test/_0-camchain.yaml` at `playback_rate:=1.0`. Before the run,
g2o, ORB-SLAM3, and the ROS package were rebuilt consistently in Release mode.
This was necessary because an earlier diagnostic attempt had loaded an ASan
g2o shared library into an otherwise Release process; the resulting allocation
failure was a build-artifact mismatch and is not evidence of another source
defect.

The consistent Release build passed all six focused CTests and
`colcon build --packages-select orbslam3 --cmake-force-configure`. The replay
publisher finished all 772 frames for each calibrated stream, and the stereo
node processed 772 synchronized pairs. Measured per-pair ranges were:

- left extraction: 960-1,014 features;
- right extraction: 995-1,014 features;
- ratio-test stereo matches: 23-165, average 103.7;
- triangulated stereo points: 2-113, average 50.3.

The node created six non-empty maps containing 84, 63, 68, 52, 39, and 63
points. It did not report heap corruption, a bad allocation, a sanitizer
failure, a segmentation fault, or an abort. This validates the zero-map-point
correction and the downstream memory-safety corrections across the complete
recording.

Tracking nevertheless remained unstable: the log contains 213
`Fail to track local map!` messages and three active-map resets. The evidence
therefore supports two separate conclusions:

1. TASK-0003 corrected the empty DS stereo candidate range and all memory
   defects reached during the supplied replay.
2. TASK-0003 does not demonstrate stable end-to-end tracking on this dataset.
   After integration and post-merge validation, TASK-0002 M5 must record this
   result honestly and either accept the failed tracking-quality evaluation or
   extract a separate, dependent issue task for that concern.

## Post-integration confirmation

Package integration commit `e53cd1d` and vendor fast-forward `5ebad2f` passed
the focused 6/6 CTests, ROS build, and agent-workspace validation. A second
complete 1x replay processed all 772 pairs, created four non-empty maps with
84, 40, 68, and 74 points, and reported no heap, sanitizer, allocation,
segmentation, or abort failure. It logged 128 local-map tracking failures, so
the resolved evidence closes the zero-point and memory-safety issue while
preserving unstable tracking as TASK-0002 M5's measured outcome.
