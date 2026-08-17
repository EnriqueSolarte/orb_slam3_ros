# TASK-0005 plan — Native Double Sphere monocular visual SLAM

```text
Record schema: 2
Task: TASK-0005
Status: completed-unmerged
Owner: Codex
Dependencies: TASK-0002 integrated
Plan revision: 32
Current milestone: none
```

Proposed milestones grant no execution authority.

## Milestone states

| State | Meaning |
| --- | --- |
| `proposed` | Newly discovered work recorded for evaluation; no execution authority. |
| `pending` | Approved future work whose prerequisites are incomplete. |
| `ready-for-approval` | Defined next slice awaiting explicit implementation approval. |
| `in-progress` | Explicitly approved slice currently executing. |
| `blocked` | Approved work cannot proceed because of a recorded condition. |
| `completed` | Completion condition met with validation evidence. |
| `deferred` | Valid work intentionally postponed outside the current sequence. |
| `superseded` | Work will not execute because another milestone or decision replaces it. |

## Architecture decision

Use `System::TrackMonocular` and `Tracking::GrabImageMonocular` unchanged. `DoubleSphere::ReconstructWithTwoViews` delegates to a narrow central-camera helper. The helper consumes unprojected DS bearings, robustly estimates an essential pose, selects a pose using positive bearing range, triangulates rays, and validates DS domain/reprojection error. It must preserve the full calibrated field of view and never use camera-frame `z > 0` as a visibility proxy.

Kalibr is reference-only: compare its DS equations, domain checks, and focused
test vectors with the existing vendor DS model. Do not import Kalibr code or add
Kalibr as a dependency.

## Milestone index

| ID | Milestone | State | Revision | Depends on | Last change |
| --- | --- | --- | --- | --- | --- |
| M1 | Contract, full-FoV audit, solver design | `completed` | 3 | TASK-0002 | Audit accepted 2026-08-11 |
| M2 | Central-bearing DS two-view reconstruction | `completed` | 2 | M1 | Vendor commits `147486a`, `3102405`; CTests passed 2026-08-11 |
| M3 | DS monocular settings/core integration | `completed` | 1 | M2 | Vendor commit `c8e8b36`; 4 focused CTests passed 2026-08-12 |
| M4 | ROS configuration/raw-stream operation | `completed` | 1 | M3 | Package config/runbook and build passed 2026-08-12 |
| M5 | Replay evaluation/full-FoV compatibility audit | `completed` | 2 | M3, M4 | User-observed raw smoke run accepted 2026-08-12 |
| M6 | Documentation, decision record, and handoff readiness | `completed` | 11 | M9, M11, M12, M14, M15, M16, M17 | Final evidence summary and recommended operating profile recorded; integration remains unapproved |
| M12 | Fisheye peripheral descriptor/matcher diagnostic | `completed` | 3 | M9, M11 | Vendor `51de8fb`; focused tests, package build, and constrained replay diagnostics recorded 2026-08-12 |
| M13 | DS multi-projection ORB front-end experiment | `completed` | 3 | M12 | Address peripheral candidate-window and patch-distortion loss while retaining ORB descriptors 2026-08-12 |
| M14 | Hybrid peripheral DS ORB and keyframe-gate telemetry | `completed` | 2 | M12, M13 | Preserve raw central ORB; add peripheral evidence and measure insertion gates |
| M15 | Bounded DS local-mapper keyframe admission | `completed` | 2 | M14 | Admit already-qualified DS keyframes while busy only below a fixed queue limit |
| M16 | DS global-candidate matcher diagnostic | `completed` | 2 | M12, M14, M15 | Distinguish local-window loss from descriptor discrimination using geometry-labelled global candidates |
| M17 | DS patch-normalization and alternate-descriptor diagnostic | `completed` | 2 | M16 | Vendor `f427b77`; normalized ORB improves Hamming distance but yields no geometry-valid match; BRISK is weaker |
| M18 | README DS monocular operational guide | `completed` | 2 | M6, M17 | README/how-to now identify the M7 profile, limitations, and final evidence reference |
| M19 | Supervised DS replay process cleanup | `completed` | 2 | M18 | Runner isolates process groups; mocked replay completion proved peer cleanup |
| M10 | DS peripheral visibility compatibility and telemetry | `completed` | 2 | M8 | Vendor `f068cac`; focused tests, package build, and replay recorded 2026-08-12 |
| M11 | DS radial tracking-quality telemetry | `completed` | 2 | M10 | Vendor `44c2581`, `f7a03ed`; final replay recorded 2026-08-12 |
| M8 | FAST fallback coverage experiment | `completed` | 1 | M7 | Vendor commit `30edd3b`; replay did not improve 2026-08-12 |
| M9 | Alternative detector experiment (AGAST) | `completed` | 4 | M8, M11 | Vendor `90015f6`; focused tests and 1x replay recorded 2026-08-12 |

## M1 — Contract, full-FoV audit, and solver design

State: `completed`
Revision: 3
Depends on: TASK-0002

Deliverable: a verified inventory of DS initialization/downstream visibility assumptions, synthetic-test requirements, dataset/metrics, and an approval-sized M2 design. Inspect `DoubleSphere`, `GeometricCamera`, `TwoViewReconstruction`, `Tracking`, `Frame`, `MapPoint`, and projection/visibility sites. No code change. Completion requires user approval of the M2 API, algorithm, and test matrix.

### Software design contract

- Kalibr means the ETH Zürich ASL repository
  [`ethz-asl/kalibr`](https://github.com/ethz-asl/kalibr), and is reference-only:
  compare its DS projection/unprojection equations, validity boundaries, and
  test vectors against the vendor `DoubleSphere` model.
- Do not copy/import Kalibr code and do not add it as a build or runtime
  dependency.
- For every valid matched DS pixel pair, use native DS unprojection to obtain
  two bearing vectors. Estimate relative pose before triangulation; two rays
  alone cannot determine a 3D point without pose.
- The M2 design must estimate pose from robust central-bearing correspondences,
  then select a pose and triangulate using positive ray range, DS-domain checks,
  and DS reprojection error. It must not reduce the problem to `x/z`, `y/z` or
  reject a valid observation solely because its camera-frame `z` is non-positive.
- Preserve `System::TrackMonocular`, `Tracking::GrabImageMonocular`, legacy
  `TwoViewReconstruction`, and DS stereo. A public `TrackFisheyeMonocular` API
  is not part of this task.

### Closeout

- **What:** Audited DS initialization, generic optimization, and projection/
  visibility paths; defined the smallest central-bearing M2 boundary.
- **Why:** DS temporal matches are rays, not pinhole-plane points. Full-FoV
  design must not couple ORB-SLAM3 to Kalibr or duplicate tracking lifecycle.
- **How:** Traced `DoubleSphere`, `GeometricCamera`, `Tracking`, `Frame`,
  `KeyFrame`, `G2oTypes`, and `Optimizer`; compared bearing semantics to
  reference-only Kalibr.
- **Where:** Inspected `src/Tracking.cc`, `src/Frame.cc`, `src/KeyFrame.cc`,
  `src/G2oTypes.cc`, `src/Optimizer.cc`, and camera-model sources. No vendor
  source changed.
- **Evidence:** Package M1 contract commit `40ea51a`; `git diff --check` passed
  before it. Generic mono reconstruction/BA uses virtual camera projection and
  Jacobians, but Frame frustum checks and KeyFrame projection helpers reject
  `Pc.z < 0`.
- **Known limits:** Host-only source audit; no Docker build or replay. M5 owns
  runtime visibility repairs; they are not bundled into initial M2 scope.

## M2 — Central-bearing DS two-view reconstruction

State: `ready-for-approval`
Revision: 2
Depends on: M1

### Deliverable

DS reconstruction from full-FoV central-bearing correspondences, exposed only
through the existing `DoubleSphere::ReconstructWithTwoViews` virtual method.

### Class and API boundary

Add `CentralCameraTwoViewReconstruction` in the vendor repository. It owns
robust central-bearing pose estimation, candidate-pose selection, and ray
triangulation; it does not own DS pixel equations or tracking state.

`DoubleSphere::ReconstructWithTwoViews` owns matched-keypoint validation and DS
pixel-to-bearing conversion, then delegates valid bearing pairs to the helper.
The public `GeometricCamera` signature, `System::TrackMonocular`,
`Tracking::GrabImageMonocular`, and legacy `TwoViewReconstruction` stay
unchanged.

### Algorithm contract

1. DS-unproject both pixels for each indexed ORB match; reject invalid/nonfinite
   rays and normalize every valid ray.
2. Fit an essential matrix from central-bearing pairs with deterministic RANSAC
   eight-point sampling; enforce essential rank/singular values and score with
   a bearing epipolar residual.
3. Decompose the selected matrix into `R,t`; choose a hypothesis by positive
   range along both rays, not camera-frame `z`.
4. Triangulate accepted pairs as closest points of posed rays. Reject insufficient
   angle, non-positive range, excessive ray separation, invalid DS projection,
   or excessive DS reprojection error.
5. Return existing `T21`, `vP3D`, and `vbTriangulated` outputs so current map
   creation remains the only caller.

The first version rejects pure rotation, insufficient parallax, and
homography-dominant/planar scenes. Bearing-space homography initialization is
a later proposed extension, not hidden M2 scope.

### Files and tests

- New vendor files: `include/CentralCameraTwoViewReconstruction.h`,
  `src/CentralCameraTwoViewReconstruction.cc`, and focused test source.
- DS edits: `include/CameraModels/DoubleSphere.h`,
  `src/CameraModels/DoubleSphere.cpp`, and `CMakeLists.txt` registration.
- Tests: exact/noisy pose; valid non-positive-z rays; outliers; invalid rays;
  wrong matches; pure rotation; poor parallax; pose sign; triangulation and
  reprojection error.
- Regressions: existing DS geometry/stereo, pinhole monocular, and
  Kannala--Brandt monocular initialization.

### Risks and non-goals

No Kalibr source import/dependency. M2 does not modify runtime frustum checks;
M5 owns the identified `Pc.z` blockers after replay evidence. No new fisheye
tracking API and no RGB-D, IMU, multi-camera, or DS stereo changes.

### Approval and completion condition

Execution requires explicit M2 approval in Docker. Completion requires focused
vendor tests, existing regressions, and a clean committed vendor slice with a
coordinating package record.

## M3 — DS monocular settings and core integration

State: `proposed`
Revision: 1
Depends on: M2

Permit DS only for visual `MONOCULAR`; keep DS RGB-D and IMU-monocular rejected. Test valid construction, malformed/missing values, unsupported modes, DS stereo, pinhole monocular, and Kannala--Brandt monocular regressions.

## M4 — ROS configuration and raw-stream operation

State: `proposed`
Revision: 1
Depends on: M3

Deliverable: minimal DS YAML and reproducible current `mono` invocation on raw calibrated images. Add ROS code only if the current transport proves inadequate.

## M5 — Replay evaluation and full-FoV compatibility audit
State: `completed`
Revision: 2
Depends on: M3, M4

Recorded the user-observed limited raw-stream smoke result. Full-recording measurement and profile selection are explicitly continued by M7.

### Closeout

- **What:** User-operated raw DS monocular smoke replay reached feature extraction, tracking, two-view initialization, map creation, and several subsequent SLAM frames.
- **Why:** This verifies that M2--M4 connect on the calibrated dataset rather than only in synthetic/unit tests.
- **How:** `mono` used `double_sphere_cam0.yaml` with `/cam_2/image_raw` remapped from `camera_dataset_replay`; replay ran at `playback_rate:=10.0`.
- **Where:** Runtime evidence is user-reported for the package `mono` executable and `/data/stereo-test/_0` cam0 stream; no source was changed.
- **Evidence:** User observed keypoint extraction, tracked/initialized points, map initialization, and short-run SLAM continuation on 2026-08-12.
- **Known limits:** The 10x replay did not process all frames after an uncommitted ORB tuning experiment. Frame counts, loss/reset diagnostics, and a controlled 1x result were not collected; M7 owns selection of a tuned profile.

## M7 — Evidence-driven DS monocular ORB tuning

State: `ready-for-approval`
Revision: 1
Depends on: M5

### Deliverable

A checked-in DS monocular ORB extractor profile selected from reproducible full-recording experiments, with its measurements and limitations documented.

### Scope

Evaluate `ORBextractor.nFeatures`, `scaleFactor`, `nLevels`, `iniThFAST`, and `minThFAST` against the calibrated raw cam0 stream. Preserve DS calibration, central-bearing geometry, ROS transport, and all unrelated settings.

### Validation

Run controlled 1x replays for the baseline and each candidate. Record published/processed frames, map creations/resets, tracking-loss events, initialization result, and effective processing rate. Verify the selected YAML loads and the package builds.

### Completion condition

One reproducible profile is selected using recorded evidence, or the data shows no candidate meets the stated full-recording criterion and that limitation is recorded honestly.

### Decisions and risks

A 10x replay is a throughput stress experiment, not a tracking-quality score: dropped frames can result from subscriber backlog. Tune one small parameter combination at a time and do not weaken DS geometry or calibration to improve a metric.

### Closeout

- **What:** Selected the user-proposed ORB profile `nFeatures=2000`,
  `scaleFactor=2.0`, `nLevels=8`, `iniThFAST=20`, `minThFAST=10` for the
  calibrated cam0 DS monocular configuration.
- **Why:** It improved the controlled full-recording outcome over the committed
  baseline without changing DS calibration, central-bearing geometry, or ROS
  transport.
- **How:** Two 1x replays used the same `/data/stereo-test/_0` cam0 stream and
  `camera_dataset_replay` calibration. The baseline used `1.5/6/7` for
  scale-factor/levels/min-FAST; the selected profile used `2.0/8/10`.
- **Where:** `config/monocular/double_sphere_cam0.yaml` in the package
  repository. Logs were captured under `/tmp/task0005_m7_logs/` and are
  ephemeral validation evidence, not durable task authority.
- **Evidence:** Both runs published and `mono` processed all 772 cam0 frames.
  Baseline: 14 maps, 340 `Fail to track local map` events, 11 active-map resets.
  Selected profile: 8 maps, 296 local-map failures, 4 resets. The settings test
  loaded the selected YAML in visual `MONOCULAR` mode; package build had passed
  in M4.
- **Known limits:** The selected profile is better only for this calibrated
  sequence and these measurements. It still has 296 local-map failures and four
  resets, so it does not establish stable tracking or trajectory accuracy.

### Post-closeout hypothesis (2026-08-12)

The remaining instability may be related to visual-monocular keyframe insertion
rather than the ORB extractor profile alone. This is not established by the M7
measurements: they counted map creations, tracking failures, and active-map
resets, but did not record why `Tracking::NeedNewKeyFrame()` accepted or
rejected each frame. In visual `MONOCULAR` mode, the current logic inserts only
when tracking remains above 15 inliers, the inlier/reference ratio crosses its
0.90 threshold, and local mapping is able to accept a keyframe. A follow-up
must instrument those gates and mapper state before changing insertion policy;
it must not reinterpret this annotation as evidence that denser keyframes are
beneficial.

### Post-closeout detector decision (2026-08-12)

M7’s selected ORB profile remains the baseline. The approved next experiment is
M8: preserve FAST and ORB descriptors, but apply the existing lower FAST
threshold to cells with fewer than five initial candidates. If M8 does not show
an adequate controlled replay improvement, M9 may evaluate AGAST as a detector
only; the existing octree distribution, orientation, ORB descriptor, vocabulary,
and matcher must remain unchanged.

## M8 — FAST fallback coverage experiment

State: `completed`
Revision: 1
Depends on: M7

### Deliverable

Make the existing FAST fallback fill a cell that has too few initial-threshold
candidates, rather than only a cell with none. Preserve FAST as the detector and
preserve octree distribution, orientation, ORB descriptor generation, vocabulary,
matching, DS geometry, and keyframe policy.

### Scope and design

Add an optional `ORBextractor.minCandidatesForFallback` setting. Its default is
`1`, preserving existing behavior for every existing configuration. The DS
monocular experiment sets it to a small value (initially `5`): when a 35x35
extractor cell yields fewer candidates at `iniThFAST`, rerun FAST at `minThFAST`
and pass those candidates to the unchanged octree selector.

### Validation and completion condition

Add a focused extractor regression proving that the configured fallback produces
more usable low-contrast candidates while the legacy default remains available.
Run the focused vendor tests and a controlled 1x raw replay against the M7
measurements. Complete only if results and limits are recorded; do not claim that
more candidates improve tracking without the replay evidence.

### Risks and out of scope

The fallback can admit weak corners, increasing compute or mismatches. M8 does
not change descriptors, detection family, DS calibration, central-bearing
initialization, mapper/keyframe policy, or replay transport.

### Closeout

- **What:** Added optional `ORBextractor.minCandidatesForFallback`; the default
  `1` preserves legacy empty-cell fallback, while the M8 candidate value `5`
  reruns FAST at `minThFAST` for sparse cells.
- **Why:** Test whether incomplete spatial coverage, rather than descriptor
  choice, was contributing to the M7 replay instability.
- **How:** FAST remains the only detector. The lower-threshold candidate set
  enters the existing octree selector, then the unchanged orientation and ORB
  descriptor steps. M8 restores the DS YAML to the M7 default after evaluation
  because the candidate did not improve the measured outcome.
- **Where:** Vendor commit `30edd3b` changes `ORBextractor`, `Settings`,
  `Tracking`, and focused tests; the package YAML was used only as the
  experiment switch and contains no active M8 override.
- **Evidence:** Focused vendor CTest passed 4/4: DS geometry, central-bearing
  reconstruction, DS monocular settings, and FAST fallback. The synthetic
  fallback test produced 203 keypoints versus 148 with legacy behavior and
  retained 32-byte ORB descriptors. The package built with `colcon build
  --packages-select orbslam3`. On the 1x raw replay, all 772 cam0 frames were
  published but `mono` processed 760; it recorded 20 maps, 299 local-map
  failures, and 8 resets, compared with M7’s 296 failures and 4 resets.
- **Known limits:** The M8 replay is not frame-for-frame comparable to M7
  because the subscriber processed 12 fewer frames. It nevertheless supplies
  no stability improvement and the selected value is not retained. M9 is
  eligible for approval but has not executed.


## M9 — Alternative detector experiment (AGAST)

State: `completed`
Revision: 4
Depends on: M8, M11

### Deliverable

Add a YAML-selected AGAST candidate detector to ORBextractor, defaulting to legacy FAST, then evaluate AGAST against the committed M7 profile at 1x.

### Scope and design

Only candidate detection changes. AGAST candidates enter the existing cell fallback, octree distribution, orientation, and ORB descriptor pipeline; vocabulary, matching, tracking, keyframe policy, camera geometry, and M11 telemetry remain unchanged. The setting is ORBextractor.detector: FAST or AGAST; absent or unknown values use FAST for compatibility.

### Validation and completion condition

Add focused extraction and settings tests, build vendor and package, and replay a temporary M7 config with detector AGAST at 1x. Record candidate quality and standard map, failure, and reset metrics versus M7 and M11. Completion requires an honest A-B conclusion, not an improvement.

### Risks and out of scope

AGAST can yield more candidates without improving repeatability. Do not change descriptors, quotas, thresholds, residual weighting, DS visibility, or keyframe logic in M9.

### Closeout

- What: Added ORBextractor candidate-detector selection with FAST as the compatibility default and AGAST OAST 9-16 as the experimental option.
- Why: M11 found that 90-135 degree DS local-map projections rarely became matches or final inliers.
- How: YAML ORBextractor.detector accepts FAST or AGAST. Both initial and regular extractors use the selected detector for primary and sparse-cell fallback candidates, then retain the existing octree distribution, orientation, and ORB descriptors.
- Where: Vendor include ORBextractor.h, include Settings.h, src ORBextractor.cc, src Settings.cc, src Tracking.cc, and test orb_extractor_fallback_test.cpp.
- Evidence: Vendor commit 90015f6; five focused CTests passed, direct settings loading of the temporary AGAST YAML reported Candidate detector AGAST, and colcon build packages-select orbslam3 symlink-install passed. The 1x replay published 772 frames and mono processed 768, created 8 maps, reported 295 local-map failures and 3 resets.
- Result: M11 FAST telemetry had 988 sampled 90-135 degree projections, 20 new matches, and no final associations or inliers. M9 AGAST had 991, 30, 2, and 1 respectively. The peripheral signal improved slightly, but overall failures were effectively unchanged versus M7 296 and M11 294, while four frames were not processed. Do not select AGAST as the new default from one run; FAST remains the default.
- Known limits: AGAST changed candidate locations and initial-map size but this test did not measure descriptor-distance distributions or repeat across recordings. No detector, threshold, quota, keyframe, residual-weighting, camera, or matching policy is claimed improved.

## M10 — DS peripheral visibility compatibility and telemetry

State: `completed`
Revision: 2
Depends on: M8

### Deliverable

Permit visual-monocular DS map-point projection when its calibrated DS projection
is valid even if camera-frame `z` is non-positive. Emit compact radial feature
telemetry during DS monocular operation to establish centre/periphery coverage.

### Scope and design

Add one shared camera-projection validity helper. Pinhole and Kannala--Brandt
retain their positive-depth requirement; Double Sphere relies on finite output
from its existing calibrated projection-domain check. Apply it to the monocular
frustum and last-frame projection-matching paths. Add a focused regression with
a valid negative-z DS point and preserve invalid-domain rejection. During DS
monocular replay, log extracted-keypoint counts in radial image bins at a bounded
interval.

### Validation and completion condition

Run the focused vendor tests, package build, and the same 1x replay. Record
radial coverage, processed/published frames, map creations, local-map failures,
and resets. Completion requires measured evidence, not an assumption that full
FoV acceptance improves stability.

### Risks and out of scope

Valid projection is not a guarantee of a repeatable descriptor or a good map
point. M10 does not change detector selection, feature quotas, keyframe policy,
stereo/RGB-D paths, calibration, or optimizer residual weighting. Bearing-space
residual weighting and DS sector quotas require M10 telemetry first.

### Closeout

- **What:** Added DS-aware projection-domain visibility to the visual-monocular frustum and last-frame projection matcher, plus bounded bearing-bin telemetry.
- **Why:** Both paths previously rejected every `z <= 0` point although the calibrated DS model can project part of that region.
- **How:** `GeometricCamera::projectIfVisible` preserves positive-depth behavior for pinhole/KB and accepts DS only when its existing projection is finite. A focused test covers valid negative-z DS projection, invalid DS domain, and pinhole rejection.
- **Evidence:** Vendor commit `f068cac`; five focused CTests passed; `colcon build --packages-select orbslam3 --symlink-install` passed. The 1x M7-config replay published 772 frames and mono processed 769; it created 11 maps, reported 298 local-map failures, and reset 8 active maps. The M7 reference processed 772 frames with 8 maps, 296 failures, and 4 resets.
- **Telemetry:** The new 50-frame bearing samples contain non-central features: frame 350 recorded `0-45=41`, `45-90=1161`, and `90-135=621`; no sample contained a `135-180` feature. This confirms feature coverage through 135 degrees but does not measure match inliers or reprojection residuals.
- **Result:** The semantic DS visibility correction is verified, but this replay does not demonstrate a stability improvement. Keep residual weighting and DS sector quotas deferred; do not infer peripheral-feature reliability solely from their count.

## M11 — DS radial tracking-quality telemetry

State: `completed`
Revision: 2
Depends on: M10

### Deliverable

Measure, without changing SLAM decisions, whether DS peripheral features become local projection matches and pose-optimization inliers. Include radial pixel residuals and keyframe-decision events so the next behavioral change is evidence-led.

### Scope and design

`Tracking` owns the telemetry: during visual DS monocular local-map tracking it counts projection-visible local map points and new local projection matches by 0-45, 45-90, 90-135, and 135-180 degree bearing bands. After pose optimization it reports associated map points, inliers, outliers, and median pixel residual per band. It also records whether `NeedNewKeyFrame` requested and actually created a keyframe. Output is bounded to every 50th frame plus each tenth failed frame; each emitted sample includes the current keyframe request and creation state.

### Validation and completion condition

Build the vendor and package, run focused CTests, then replay the committed M7 profile at 1x. Record processed and published frames, map creations, failures, resets, and representative radial-quality samples. Completion requires an honest diagnosis; it does not require tracking improvement.

### Risks and out of scope

Telemetry observes final frame associations and cannot attribute every match to a unique upstream matcher once methods overlap. It must not change feature detection, matching thresholds, keyframe criteria, calibration, camera geometry, or optimization weights. M9 AGAST remains separate and unexecuted.

### Closeout

- What: Added DS monocular tracking-quality telemetry by bearing band: local-map projection candidates, new local projection matches, final associations, pose inliers and outliers, median pixel residual, and sampled keyframe request and creation state.
- Why: M10 showed peripheral features but could not distinguish weak detection, matching, pose outliers, or keyframe behavior.
- How: Tracking SearchLocalPoints records DS projection candidates and newly associated feature slots before pose optimization; Tracking LogDSMonocularTrackingQuality reads final frame state after local-map tracking. Output is every 50 frames plus each tenth failed frame, without changing SLAM decisions.
- Where: Vendor include Tracking.h and src Tracking.cc; no public API, settings, detector, matcher threshold, keyframe criterion, or optimizer weight changed.
- Evidence: Vendor commits 44c2581 and f7a03ed; five focused CTests and colcon build packages-select orbslam3 symlink-install passed. Final 1x replay used temporary committed-M7 settings, published and processed 772 frames, created 8 maps, reported 294 local-map failures and 4 resets, and emitted 37 bounded quality samples.
- Result: Across emitted samples, 0-45 degrees had 3867 projected candidates, 790 new matches, 1014 associations, 755 inliers, and 259 outliers; 45-90 had 3523, 583, 356, 292, and 64. The 90-135 band had 988 candidates but only 20 new matches and zero final associations or inliers; 135-180 had none. It is therefore a peripheral repeatability and matching bottleneck before residual weighting. Keyframe requests were true during loss episodes but no keyframe was created while tracking was failed.
- Known limits: Measurements sample final local-map state and do not assign descriptor distance or optimizer residual to a rejected tentative match. Replay counts vary slightly across runs, so these are diagnostic evidence rather than a new stability claim. M9 is the evidence-supported next detector-only experiment; DS sector quotas or residual weighting remain deferred.

## M12 — Fisheye peripheral descriptor/matcher diagnostic

State: `completed`
Revision: 3
Depends on: M9, M11

### Rationale and considered solutions

M11 and M9 establish that this is not primarily a keypoint-count problem: in the 90-135 degree bearing band FAST produced 988 local-map projection candidates but only 20 new matches and zero final associations/inliers; AGAST changed that to 991, 30, 2, and 1. Raw fisheye imagery has spatially varying peripheral distortion, so a fixed image-plane ORB/BRIEF patch can be less repeatable/discriminative at the edge. This is a known limitation in fisheye local-feature research; ORB-SLAM3 supports fisheye cameras, but community reports include calibrated fisheye feature scarcity and tracking loss.

The ordered options are: first measure descriptor-stage versus geometry-stage rejection (this M12); then, if descriptor separation is poor, propose a calibrated distortion-aware binary descriptor such as mdBRIEF/FSD-BRIEF while accounting for vocabulary compatibility; if geometric residuals dominate, propose radial uncertainty/residual weighting; if edge-only, compare a fixed overlapping multi-projection ORB front end; use a learned detector/descriptor only as a separate larger redesign because it changes descriptor type, matching, vocabulary/place recognition, dependencies, and runtime. Global rectification is not preferred because it can reduce usable FoV and add resampling artifacts. Sources: https://arxiv.org/abs/1610.07804, https://arxiv.org/abs/2103.00191, https://github.com/UZ-SLAMLab/ORB_SLAM3, https://github.com/UZ-SLAMLab/ORB_SLAM3/issues/101.

### Deliverable

Measure the cause of the 90-135 degree association loss and produce an evidence-based decision between retaining ORB, using distortion-aware binary descriptors, rectified/multi-projection ORB, or a learned detector/descriptor. No tracking behavior changes.

### Scope and design

Add bounded, DS-monocular diagnostic telemetry for candidate-to-match progression by bearing band: attempted descriptor comparisons, best and second-best Hamming distances, ratio-test and orientation rejection counts, accepted matches, and final pose inliers. Correlate matched map-point reprojection residuals with band. Evaluate the committed M7 FAST baseline and the M9 AGAST option using identical temporary configs and repeat runs where possible.

### Decision gates

- If peripheral candidates have substantially worse best/second-best distance separation or ratio-test survival, evaluate a distortion-aware binary descriptor first.
- If descriptor separation is comparable but geometric residuals or pose outliers dominate, investigate calibrated residual weighting/uncertainty rather than changing descriptors.
- If both are poor only at the image edge, compare a fixed full-FoV rectified or multi-projection front end before a learned replacement.
- A learned detector/descriptor is a separate, larger proposal because it changes descriptor type, matching, vocabulary/place recognition, dependencies, and likely runtime.

### Validation and completion condition

Build vendor and package, run focused CTests, then perform repeated controlled 1x replays. Completion is a documented decision with confidence limits, not an improvement.

### Risks and out of scope

Do not alter FAST/AGAST selection, descriptor bits, matcher thresholds, keyframe policy, optimizer weights, calibration, or map logic in M12. It is an observation and experiment-design milestone only.

### Closeout

- What: Added observation-only local-map projection-match diagnostics: candidate-window availability, descriptor-comparison count, best and second-best Hamming distance, high-distance and ratio rejection, and pre-optimization acceptance, by DS bearing band. Orientation rejection is `na` because this local projection matcher does not apply an orientation-histogram rejection.
- Why: M11 and M9 established that peripheral projections rarely become associations; M12 separates missing nearby candidates, descriptor rejection, and later geometric loss.
- How: ORBmatcher SearchByProjection accepts an optional diagnostic vector without changing thresholds, iteration, assignments, or return value. Tracking supplies it only for DS monocular local-map tracking and emits aggregates at the existing bounded schedule.
- Where: Vendor commit `51de8fb`: include ORBmatcher.h, src ORBmatcher.cc, include Tracking.h, and src Tracking.cc.
- Evidence: Vendor build succeeded; six focused CTests passed; colcon build packages-select orbslam3 symlink-install passed. Temporary committed-M7 FAST and AGAST configs replayed at 1x and each publisher reported all 772 frames.
- Result: FAST b2 (90-135 degrees) had 2,055 sampled projection attempts, 431 candidate windows (21 percent), 546 comparisons, 326 high-distance and 4 ratio rejections, and 70 accepted local matches; just 5 final associations survived and none were inliers. AGAST b2 had 631, 114 (18 percent), 189, 76, 4, 32, 6, and 4. Representative best Hamming distances cluster near or above the existing 100 threshold; the second-best distance is also close, especially for AGAST. The evidence is a two-stage bottleneck: sparse candidate windows first, weak descriptor discrimination second; accepted matches also remain vulnerable to later geometry or pose rejection.
- Decision: Do not replace ORB descriptors yet. The smallest evidence-led corrective route is a separately approved multi-projection overlapping-perspective ORB front end, which can improve candidate-window coverage and patch shape while retaining 32-byte ORB descriptors, Hamming matching, and the existing vocabulary. A calibrated distortion-aware binary descriptor remains the fallback; a learned descriptor remains a larger redesign.
- Known limits: FAST logged 1,544 image callbacks although its publisher reported 772 frames, while AGAST logged 768. FAST and AGAST counts are therefore diagnostic, not a controlled performance comparison. Instrumentation does not cover initialization, BoW, relocalization, or all pose-rejection causes.

## M13 — DS multi-projection ORB front-end experiment

State: `completed`
Revision: 3

Depends on: M12

### Deliverable

Evaluate an overlapping perspective-tile front end for raw DS monocular input: unproject calibrated DS pixels to rays, render fixed overlapping virtual perspective views, extract ordinary ORB in those views, map keypoints back to raw DS image and bearing coordinates, deduplicate overlaps, and retain the existing ORB descriptor, Hamming matcher, vocabulary, and SLAM back end.


### Scope and implementation

Implement five fixed 100-degree virtual pinhole views (forward, left, right, up, down) at configurable square resolution. Each output pixel is mapped through the calibrated DS projection to raw image coordinates once per image size; each virtual view receives a proportional ORB quota. Keypoints are returned in raw DS pixel coordinates, duplicate raw locations across overlaps are removed, and descriptors remain the ordinary 32-byte ORB output. New YAML keys are opt-in and default disabled. Report raw versus multi-projection front-end wall time every 50 DS monocular frames.

### Validation and completion condition

Add a focused DS virtual-view extraction test, build vendor and ROS package, then run raw and multi-projection temporary committed-M7 configurations at 1x. Record received and published frames, maps, failures, resets, b2 telemetry, and mean or median front-end milliseconds. Completion is an honest compute and stability evaluation, not an improvement requirement.

### Decisions and risks

Virtual-view patch scale and orientation, overlap deduplication, raw-coordinate search compatibility, cost, and vocabulary distribution shift. Do not alter calibration, map geometry, matcher thresholds, keyframe policy, residual weighting, or non-DS modes.

### Closeout

Vendor `0538239` adds opt-in five-view DS reprojection with cached raw-coordinate maps, ordinary ORB, raw-coordinate deduplication, and valid virtual-pyramid-level capping (512 px / scale 2 => 3 levels). CTest: 6/6 passed; ROS package build passed. At 10x replay of `/data/stereo-test/_0` it ran past frame 400 and initialized maps. Steady extraction: raw 15.6130 ms (3 samples) vs M13 15.8359 ms (8): +0.2229 ms, +1.4%. First frame cost: 57.11 vs 28.63 ms for one-time grids. Quality regressed: 1,293--1,400 vs 1,938--1,948 keypoints and 90--135-degree bin frame 50: 124 vs 249; more short maps. Keep disabled; this formulation is not deployment-ready.

## M6 — Documentation, decision record, and handoff readiness

State: `completed`
Revision: 11
Depends on: M9, M11, M12, M14, M15, M16, M17
Deliverable: runbook, limitations, evidence, reviewed diffs, and vendor/package validation. Integration remains separately approval-gated.

## Plan change log

| Date | Milestone | Change | Reason | Approval |
| --- | --- | --- | --- | --- |
| 2026-08-11 | Plan, M1-M6 | Revision 1 created | User approved visual-only, full-FoV DS monocular planning with central-bearing initialization and no fisheye-specific tracking API | approved for tracking/planning; execution pending |
| 2026-08-11 | Architecture decision | Revision 2 records Kalibr as a reference-only source | User rejected a new dependency; reuse only the mathematical behavior as a comparison/reference | approved |
| 2026-08-11 | M1 | Revision 3 starts M1 and records its Kalibr/central-bearing software-design contract | User approved branch creation, commit, and M1 start | approved |
| 2026-08-11 | M1, M2 | Revision 4 closes M1 and defines M2 class/API/algorithm/test contract | User accepted M1 audit and requested Docker-based continuation | approved for M1 closeout; M2 execution pending |
| 2026-08-11 | M2 | Completed central-bearing initializer | User-approved M2 implementation validated in vendor commits `147486a` and `3102405` | completed |
| 2026-08-12 | M3 | Completed DS visual-monocular settings | User approved M3; vendor commit `c8e8b36` and four focused CTests passed | completed |
| 2026-08-12 | M4 | Started configuration/runbook slice | User approved M4; existing `mono` transport will be reused by topic remap | approved |
| 2026-08-12 | M4 | Completed DS configuration/runbook | Settings loaded the config and package build passed; raw replay deferred to M5 | completed |
| 2026-08-12 | M5 | Completed limited raw-stream smoke evaluation | User accepted a 10x raw DS run that initialized a map and tracked several frames; full-run metric collection moved to M7 | approved/completed |
| 2026-08-12 | M7, M6 | Added tuning milestone and revised merge-readiness dependency | User requested a dedicated best-settings milestone; tuning evidence must precede merge readiness | approved for tracking; M7 execution pending |
| 2026-08-12 | M7 | Started controlled ORB tuning | User explicitly approved M7 execution | approved |
| 2026-08-12 | M7 | Completed selected ORB profile | Controlled 772-frame 1x comparison favored `2.0/8/10`; full stable tracking remains unproven | completed |
| 2026-08-12 | M7 | Added post-closeout keyframe-insertion hypothesis | User identified keyframe creation as a possible cause; recorded as unvalidated because M7 has no per-frame insertion-gate telemetry | approved for record only |
| 2026-08-12 | M7 | Recorded FAST-coverage and AGAST detector decisions | User approved M8 while preserving ORB descriptors; AGAST recorded as conditional M9 | approved |
| 2026-08-12 | M8, M9 | Completed FAST fallback experiment and promoted detector option to approval-ready | Focused tests passed but replay was not better than M7; AGAST remains unexecuted | M8 completed; M9 execution pending |
| 2026-08-12 | M10 | Added and started DS peripheral compatibility slice | User observed poor peripheral points; code review confirmed visual-monocular DS z-gated matching | approved for execution |
| 2026-08-12 | M10 | Completed DS peripheral compatibility experiment | Vendor `f068cac`, focused tests, package build, and controlled replay completed; replay did not improve M7 stability metrics | completed |
| 2026-08-12 | M11 | Added and started radial tracking-quality telemetry | User approved measurement before another behavioral change | approved for execution |
| 2026-08-12 | M11 | Completed radial tracking-quality telemetry | Final 1x replay shows no surviving 90-135 degree local-map associations; M9 is now evidence-supported | completed |
| 2026-08-12 | M9 | Completed AGAST detector-only experiment | Minor peripheral association signal, but no demonstrated overall stability improvement; FAST remains default | completed |
| 2026-08-12 | M12, M6 | Added descriptor/matcher diagnostic and revised merge-readiness dependency | M9 shows a peripheral association bottleneck; measurement must choose the next corrective route before merge readiness | approved for planning only |
| 2026-08-12 | M12 | Started descriptor/matcher diagnostic and recorded fisheye descriptor discussion | User approved recommendation 1; measure before changing descriptor or tracking behavior | approved for execution |
| 2026-08-12 | M12 | Completed DS matcher diagnostic | Two-stage peripheral candidate-window and descriptor-quality loss observed; exact A/B comparison limited by unequal callback counts | completed |
| 2026-08-12 | M13 | Proposed multi-projection ORB front-end experiment | M12 supports a front-end that addresses both local coverage and patch distortion before a descriptor replacement | proposed; execution pending |
| 2026-08-12 | M13 | Started opt-in multi-projection ORB experiment | User approved M13 implementation and requested measured computational load | approved for execution |
| 2026-08-12 | M13 | Completed DS multi-projection ORB experiment | Stable but fewer features and worse peripheral-bin count; measured steady front-end load +1.4%, so default remains raw | completed |

## M14 — Hybrid peripheral DS ORB and keyframe-gate telemetry

State: `completed`
Revision: 2
Depends on: M12, M13

Deliverable: opt-in raw ORB plus additive 45--135-degree virtual-view ORB features, raw-coordinate deduplication, valid virtual pyramid levels, timing/bin telemetry, and `NeedNewKeyFrame` gate-reason telemetry. Validation: focused tests, vendor/ROS build, matched raw/hybrid replay. No keyframe-policy, matcher, calibration, or descriptor changes.

### Exact design

`ORBextractor.multiProjection: 2` selects hybrid mode; `1` preserves M13 replacement mode and `0` stays raw. Hybrid first runs the unchanged raw ORB extractor, then adds four overlapping virtual views (left/right/up/down; no forward view) at `multiProjectionImageSize` (benchmark 1024 px), with `ORBextractor.multiProjectionPeripheralFeatures` total additive budget (benchmark 1200). The helper excludes virtual features below 45 or at/above 135 degrees after DS unprojection and deduplicates against raw features in 8-pixel raw cells. It retains keypoint/descriptor row alignment.

`NeedNewKeyFrame` logs its early rejection and final condition values only every 50 DS monocular frames. It must not change any return condition. The matched benchmark uses M7 raw settings plus mode 2 / 1024 / 1200. Success means an honest result: stable execution, raised 90--135 degree feature count without losing raw central features, and measured cost; no quality improvement is assumed.

### Closeout

**Implementation.** Vendor `e2c516c` adds mode `2` to `ORBextractor.multiProjection`: unchanged raw ORB first, then four 45--135-degree virtual views (left/right/up/down) at 1024 px and an additive 1,200-feature budget. Raw-coordinate 8-pixel deduplication retains descriptor alignment. Mode `1` remains M13 replacement; mode `0` remains raw. `NeedNewKeyFrame` logs existing decisions and gate values every 50 DS-monocular frames, without altering any branch.


**Evidence.** Focused CTest 6/6 passed; `colcon build --packages-select orbslam3 --symlink-install` passed. Matched 10x `/data/stereo-test/_0` replay: raw steady 14.7847 ms (9 samples), hybrid 41.4843 ms (7), +26.6996 ms / **+180.6%**. Hybrid average bins: 0--45 1035.5 vs raw 1014.6; 45--90 1536.6 vs 1195.7; 90--135 537.0 vs 392.9 (**+36.7%**). Both runs created four maps.

**Conclusion/limits.** Hybrid solves the feature-coverage loss of M13 but is too expensive at this 1024/1200 configuration and did not establish better map stability. Keyframe logs show `c2` often true while `mapper-idle=0`; insertion is therefore constrained by local-mapper availability, not a hidden rejection threshold. Keep M14 disabled; do not change keyframe policy from this evidence. Next research should lower peripheral compute or improve descriptor survival, and measure local-mapper backlog before any insertion-policy change.

## Plan change log addendum

| Date | Milestone | Change | Reason | Approval |
| --- | --- | --- | --- | --- |
| 2026-08-12 | M14 | Completed hybrid peripheral ORB and keyframe-gate experiment | Peripheral coverage +36.7% but front-end cost +180.6%; local-mapper availability, not keyframe threshold, often blocks insertion | completed |

## M15 — Bounded DS local-mapper keyframe admission

State: `completed`
Revision: 2
Depends on: M14

**Goal.** Test whether mapper backpressure, rather than keyframe visual criteria, prevents necessary DS-monocular keyframes.

**Design.** A disabled-by-default `LocalMapping.dsMonocularBusyQueueLimit` YAML key enables only DS visual-monocular admission while the mapper is busy. The normal visual-quality condition (`c2`) and frame spacing (`MinFrames` or `MaxFrames`) remain mandatory. When the mapper is busy and those conditions are satisfied, interrupt BA and return true only if the queue depth is strictly below the configured limit (benchmark 2). All other sensors and the default zero limit retain current behavior. Log queue depth, mapper idleness, BA-interrupt/admit/reject outcome every 50 frames.

**Risks/out of scope.** Queueing may increase mapper latency or map churn. Do not alter feature extraction, descriptors, calibration, matching thresholds, BA algorithm, or unconditional keyframe rate.

**Validation.** Focused CTests, ROS build, matched M14-hybrid baseline versus M15 replay; compare inserts, queue bound, maps/resets, tracking failures, and timing. Completion is a measured bounded-policy decision, not an assumed improvement.

### Closeout

Vendor `3673acf` adds disabled-by-default `LocalMapping.dsMonocularBusyQueueLimit`. For DS visual monocular only, after normal `c2` quality and MinFrames/MaxFrames spacing are met, a busy mapper receives a BA interrupt and admission only when the queue is below the configured limit. Replay used limit 2. Existing behavior is unchanged at limit 0 and for all other sensors.

Focused CTest passed 6/6 and ROS package build passed. In matched M14-hybrid replay, three busy-mapper admissions occurred (frames 100, 150, 200); observed sampled queue high-water was 0, within the bound. Map creations increased from 4 (M14) to 5 (M15), with no demonstrated stability gain. The bound prevented unbounded queuing but did not solve map churn. Keep disabled; local-mapper busy was a contributing gate, not the root cause.

| 2026-08-12 | M15 | Completed bounded local-mapper admission experiment | Three bounded busy admissions, queue stayed within limit, but map churn increased (5 vs 4); keep disabled | completed |

## M16 — DS global-candidate matcher diagnostic

State: `completed`
Revision: 2
Depends on: M12, M14, M15

**Goal.** Determine whether the peripheral failure persists when the local projection search window is removed. This separates candidate-window availability from descriptor discrimination before any descriptor replacement.

**Design.** Diagnostic-only, DS visual-monocular local-map matching. For sampled 90--135-degree projections, retain the current bounded local-window result and additionally search every current-frame descriptor outside only a small duplicate-radius exclusion. Use the existing Hamming distance and ratio logic, then label a proposed match against the projected-map-point geometry/reprojection gate. Report: global candidate count, best/second-best distances, current-window/global pass rates, geometry-valid true matches, and the radial bin. Do not feed global matches to pose optimization or change runtime tracking decisions.

**Interpretation.** If geometry-valid global matches are common but local-window matches are rare, the principal problem is projection uncertainty/search radius. If global candidates still have weak Hamming separation or fail geometric validation, descriptor/patch repeatability is the leading cause. Full-image nearest neighbour by itself is not proof: false matches rise with candidate count, therefore geometric labels and a raw/hybrid A/B are mandatory.

**Validation.** Focused CTests, ROS build, and matched raw/M14-hybrid replay with diagnostics. Measure overhead separately. No production brute-force matching, descriptor replacement, matcher threshold change, or keyframe-policy change.

| 2026-08-12 | M16 | Proposed global-candidate matcher diagnostic | User requested full-FoV brute-force experiment; geometry-labelled diagnostic is needed to make its result interpretable | proposed; execution pending |

### Closeout

Vendor `8f155fc` adds disabled-by-default `ORBmatcher.dsGlobalCandidateDiagnostic`. Every 50th DS-monocular frame, each bin-2 local-map projection is compared against all current-frame descriptors using the existing Hamming/ratio rule; its selected global match is labelled geometric only when within 20 raw pixels of the predicted projection. It never changes frame associations or optimization.

Focused CTest passed 6/6 and ROS package build passed. In matched 10x raw replay: frame 250 had 8 global attempts, best/second means 51.25/55.63, zero ratio accepts and zero geometric labels; frame 300 had 31 attempts, 56.35/60.10, one ratio accept, zero geometric labels. Hybrid frame 250 had 8 attempts, 49.13/54.13, two ratio accepts, zero geometric labels. Global candidates therefore do not recover geometrically valid peripheral correspondences.

Conclusion: local search-window loss is real but not the dominant remaining cause. Even all-FoV nearest neighbours are ambiguous and geometrically wrong. The evidence now supports a descriptor/patch-repeatability intervention ahead of wider search or keyframe policy. Keep diagnostic disabled; do not make brute force production matching.

| 2026-08-12 | M16 | Completed DS global-candidate matcher diagnostic | Full-FoV search produced no geometry-valid bin-2 matches; descriptor/patch discrimination is now leading evidence | completed |

## M17 — DS patch-normalization and alternate-descriptor diagnostic

State: `completed`
Revision: 2
Depends on: M16

**Goal.** Compare two possible repairs for peripheral DS match discrimination: (A) distortion-aware tangent-plane patch normalization while retaining ORB descriptors; (B) an alternate binary descriptor. Neither changes normal SLAM associations, BoW, or mapping.

**Design.** At sampled bin-2 projected map points, build a calibrated tangent-plane 31x31 patch by inverse-projecting perspective pixels through the DS camera, then derive an ORB descriptor on that normalized patch. In parallel derive BRISK binary descriptors on the raw current frame and map-point reference patch, because BRISK provides Hamming descriptors without introducing a learned-model dependency. Compare global best/second Hamming separation and geometry-labelled top match for raw ORB, normalized-patch ORB, and BRISK. Descriptor rows do not enter the ORB vocabulary or production matcher.

**Validation.** Focused build/tests, ROS build, and matched 10x raw replay. Report sample count, accepted ratio matches, geometry-valid labels, and diagnostic cost. A production descriptor migration remains separately approved because it requires vocabulary/relocalization compatibility.

| 2026-08-12 | M17 | Started patch-normalization and alternate descriptor diagnostic | User approved comparison of both alternatives before selecting a production route | approved for execution |

### Closeout

**What and why.** Vendor commit `f427b77` adds an opt-in M17 diagnostic that compares raw ORB, calibrated tangent-plane ORB, and raw-image BRISK for the same sampled 90--135-degree projected map points. M16 established that full-image raw ORB nearest neighbours remain geometrically wrong; this slice tests whether DS patch distortion or the descriptor family is the more plausible cause.

**How and where.** `Frame` retains a shallow grayscale reference and promotes a clone only into keyframes when `ORBmatcher.dsPatchDescriptorDiagnostic: 1` is enabled. `Tracking::SearchLocalPoints()` samples every 50th DS-monocular frame, selects a source observation from the MapPoint, remaps a 65x65 tangent patch through calibrated camera unprojection/projection, computes a 256-bit OpenCV ORB descriptor at its centre, and separately computes BRISK at supplied raw keypoints. Each descriptor family brute-forces all current-frame keypoints; ratio acceptance is labelled geometrically valid only within 20 raw pixels of the map projection. `Frame.{h,cc}`, `KeyFrame.{h,cc}`, `Settings.{h,cc}`, and `Tracking.{h,cc}` are changed in `third_party/ORB-SLAM3`. No descriptor enters BoW, MapPoint state, pose optimization, or normal associations; diagnostic source images are omitted from atlas serialization.

**Evidence.** `git diff --check`; `cmake --build build -j2`; focused `ctest --test-dir build --output-on-failure -R 'double_sphere|settings|projection|feature'` passed 5/5; and `colcon build --packages-select orbslam3 --symlink-install` passed (existing compiler warnings only). A validated temporary-YAML 10x replay published all 772 camera frames. Four sampled frames supplied 12 bin-2 comparisons: raw ORB mean best/second Hamming was 59.8/63.0 with 0 ratio accepts and 0 geometry labels; tangent ORB was 52.4/55.0 with 1 ratio accept and 0 geometry labels; BRISK was 96.7/111.0 with 3 ratio accepts and 0 geometry labels. Tangent-patch plus BRISK work took 14.04 s total, 1.17 s per sampled map point.

**Conclusion and known limits.** Tangent normalization lowers raw Hamming distance materially but does not create a trustworthy full-FoV correspondence in this small, reset-prone replay. BRISK is materially less discriminative here, and its ratio accepts are geometrically false. The current tangent prototype is far too expensive for production and OpenCV ORB is not bit-identical to ORB-SLAM3's extractor. Keep it diagnostic-only; do not migrate descriptors or relax matching thresholds. A future production proposal would need cached normalized descriptors, a compatible vocabulary/relocalization strategy, and broader replay/trajectory evidence.

| 2026-08-12 | M17 | Completed patch-normalization and alternate-descriptor diagnostic | Normalized patches improve descriptor distance but not geometric validity; BRISK is weaker and both are too immature for production | completed |

## Final evidence summary and operating decision

This section is the authoritative concise handoff for TASK-0005. It records the experiments in the order needed to interpret them, distinguishes demonstrated behavior from hypotheses, and gives the safe operational configuration. It does not claim stable full-recording DS monocular SLAM, trajectory accuracy, production readiness, or integration into `dev`/`master`.

### Delivered system boundary

TASK-0005 enables visual-only monocular SLAM directly from calibrated raw Double Sphere images. DS settings construct the DS camera in `System::MONOCULAR`; `System::TrackMonocular` remains the only public tracking path. Initialization uses central bearings, robust relative-pose selection, ray triangulation, DS-domain checks, and DS reprojection checks; valid observations are not rejected merely because camera-frame `z` is non-positive. Existing DS stereo, pinhole monocular, and Kannala--Brandt paths were intentionally preserved.

### Recommended operational setting

Use the M7 raw-ORB profile for quality evaluation, with replay at `playback_rate:=1.0` rather than 10x:

```yaml
ORBextractor.nFeatures: 2000
ORBextractor.scaleFactor: 2.0
ORBextractor.nLevels: 8
ORBextractor.iniThFAST: 20
ORBextractor.minThFAST: 10
ORBextractor.detector: FAST
ORBextractor.multiProjection: 0
ORBextractor.minCandidatesForFallback: 1
LocalMapping.dsMonocularBusyQueueLimit: 0
ORBmatcher.dsGlobalCandidateDiagnostic: 0
ORBmatcher.dsPatchDescriptorDiagnostic: 0
```

This is the best demonstrated profile, not a claim of full stability. In controlled 1x replay it reduced local-map failures from 340 to 296 and active-map resets from 11 to 4 against the committed baseline. The user-owned working copy of `config/monocular/double_sphere_cam0.yaml` is deliberately not altered or included in this closeout commit; apply the values above only after reviewing local calibration/configuration changes.

### Experiment-to-decision record

| Evidence | Measured result | Decision |
| --- | --- | --- |
| M7 ORB tuning | M7 profile improved failures/resets over baseline but remained unstable. | Use M7 raw FAST profile as the reference. |
| M8 sparse-cell FAST fallback | More candidates, but replay was not better than M7. | Leave fallback at default 1; do not use as a stability fix. |
| M9 AGAST detector | Only minor peripheral signal; no demonstrated overall stability gain. | Keep FAST as default. |
| M10--M11 DS visibility/radial telemetry | Removing DS `z`-visibility blockers did not improve M7 stability; 90--135 degree local-map associations still collapsed. | Peripheral failure is not only a pinhole visibility condition. |
| M13 replacement multi-projection ORB | Fewer features/peripheral-bin features despite low steady cost increase. | Keep disabled. |
| M14 hybrid multi-projection ORB | 90--135 degree features +36.7%, but front-end cost +180.6% and no map-stability evidence. | Keep disabled. More detections alone are insufficient. |
| M15 busy local-mapper admission | Bounded queue held, but map churn increased from 4 to 5. | Keep queue limit 0; do not relax keyframe insertion. |
| M16 full-image raw-ORB diagnostic | Global nearest neighbours produced no geometry-valid peripheral match. | Wider search is not a production fix; descriptor/patch repeatability is implicated. |
| M17 tangent ORB and BRISK diagnostic | Tangent ORB improved mean Hamming best/second 59.8/63.0 to 52.4/55.0, but no geometry-valid match; BRISK 96.7/111.0 was weaker; prototype cost 1.17 s per sampled point. | Patch distortion contributes. Do not deploy this prototype, relax thresholds, or migrate to BRISK. |

### Evidence-based diagnosis

There is no demonstrated hyperparameter-only remedy. Increased keypoint count, fallback detection, AGAST, denser peripheral extraction, local-mapper admission, and full-FoV brute-force matching did not establish stable peripheral tracking. The strongest supported diagnosis is a combined peripheral observation-quality problem: DS patch distortion/repeatability is evidenced by M17, while possible calibration/reprojection degradation has not yet been quantitatively isolated. It is not justified to call the feature descriptor alone the root cause.

### Deferred follow-up, if work resumes

1. Measure reprojection residual by bearing angle against a trusted calibration target or independent stereo reference. A strong peripheral residual trend would make calibration/geometry correction the priority.
2. If geometry is sound, prototype cached DS tangent-plane descriptors at keyframe observations and compare only projected local candidates. This preserves the M17 signal without full-image brute force or the current prohibitive cost.
3. Only if cached normalized ORB still lacks geometry-valid matches, evaluate AKAZE/MLDB or a learned descriptor using the same geometry-labelled protocol. Any production descriptor migration must include a compatible vocabulary/relocalization design and trajectory-level validation.

### M6 closeout

**What.** Consolidated the final system boundary, selected M7 profile, experiment outcomes, evidence-based diagnosis, and safe follow-up sequence into this permanent plan section.

**Why.** The experiments changed the likely failure mechanism from keypoint count or keyframe policy to peripheral observation quality. A single authoritative record prevents later work from rerunning rejected approaches or overstating partial evidence.

**Where.** `src/orb_slam3_ros/.agent-workspace/plans/TASK-0005-double-sphere-monocular-slam.md`; task and derived indexes identify the closeout and unmerged handoff state.

**Evidence.** This closeout consolidates committed vendor M2--M17 results, including final vendor `f427b77` and root coordination `59c1708`; final M17 focused CTest passed 5/5, package build passed, and its validated 10x replay published all 772 camera frames. Existing compiler warnings are unchanged Eigen/DBoW2/Kannala warnings.

**Known limits.** No merge, tag, archive, or push occurred. The task remains unmerged because integration approval and post-merge validation were not requested. This closeout does not replace a formal trajectory-accuracy, calibration-target, memory, or long-duration stability evaluation.

| 2026-08-12 | M6 | Completed final decision record and handoff documentation | User requested literal experiment summary, documented operating profile, and task closeout without integration | completed |


## M18 — README DS monocular operational guide

State: `completed`
Revision: 2
Depends on: M6, M17

**Goal.** Publish the most reliable evidence-backed raw DS fisheye-monocular configuration in the package README, with an executable run command, boundaries of validity, likely failures, and a durable reference to the experiment record.

### Closeout

**What and why.** Added a README guide for raw Double Sphere fisheye monocular operation and updated the detailed M4 runbook stale limit statement. The prior runbook said only settings construction was proven, which conflicted with the later M7--M17 evidence.

**How and where.** `README.md` now presents the M7 raw-FAST ORB profile (`2000`, `2.0`, `8`, `20`, `10`), disabled experimental switches, the `mono` invocation, 1x replay guidance, limitations, and a relative link to the final evidence summary. `how-to-use-monocular-double-sphere.md` retains calibration/topic details and links to the README/evidence record. Neither file changes calibration values; users must supply per-camera DS intrinsics and matching dimensions.

**Evidence.** Documentation is derived from M7 controlled 772-frame 1x replay (340 to 296 local-map failures; 11 to 4 resets), and M8--M17 experiment results. `git diff --check` passed; Markdown links/anchors were inspected locally. No runtime source or configuration file changed.

**Known limits.** This is the best measured profile only for the calibrated cam0 sequence. It does not establish stable tracking, trajectory accuracy, or portability to another camera. The user-local modified `config/monocular/double_sphere_cam0.yaml` remains uncommitted and is deliberately excluded.

| 2026-08-17 | M18 | Completed README DS monocular operational guide | User requested reliable configuration, usage, evidence-linked limitations, and likely failures | completed |


## M19 — Supervised DS replay process cleanup

State: `completed`
Revision: 2
Depends on: M18

**Goal.** Provide the supported raw-DS replay path with ownership of both the
SLAM and dataset-replay processes, so interruption or early termination cannot
leave `mono` reparented to PID 1.

### Closeout

**What and why.** Added `scripts/run_ds_monocular_replay.sh` and made it the
recommended paired-replay command in the README and DS runbook. Separate
manual `ros2 run` invocations had no shared parent: an interrupted launcher
could leave the `mono` node orphaned even though replay or the terminal had
ended.

**How and where.** The runner starts `orbslam3 mono` and
`camera_dataset_replay replay_camera` with `setsid`, making each PID a private
process-group leader. It observes both groups, stops the peer when either
exits, and escalates group cleanup from `INT` to `TERM` to `KILL` only if
needed. It signals only the groups it created, so unrelated ROS nodes are not
touched. The standard dataset paths are defaults; command-line arguments retain
per-dataset calibration, topic, settings, and playback-rate control.

**Evidence.** `bash -n scripts/run_ds_monocular_replay.sh` and
`git diff --check` passed. An isolated mocked `ros2` test ran a persistent
mock SLAM process and a successful mock replay; replay returned status 0, the
runner stopped the SLAM group, and final process inspection found no real
`mono` or `replay_camera` process. The test also exposed and corrected the
normal replay exit-status handling.

**Known limits.** This prevents orphans when users launch the pair through the
new runner. It cannot retroactively manage separately launched manual `ros2 run
orbslam3 mono` commands after their original terminal has disappeared. No
vendor SLAM source, calibration, or selected M7 parameters changed; the
user-local YAML edit remains excluded.

| 2026-08-17 | M19 | Completed supervised DS replay cleanup | User reported residual orphaned `mono` processes after paired replay | completed |
