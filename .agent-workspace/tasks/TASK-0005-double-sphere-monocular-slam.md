# TASK-0005 — Native Double Sphere monocular visual SLAM

```text
Record schema: 2
Status: completed-unmerged
Owner: Codex
Parallel-safe: no
Parallel approval: not-required
Plan source: `.agent-workspace/plans/TASK-0005-double-sphere-monocular-slam.md`
Current milestone: none
Last verified vendor commits: `44c2581`, `f7a03ed`; M9 `90015f6`; M12 `51de8fb`; M13 `0538239`; M14 `e2c516c`; M15 `3673acf`; M16 `8f155fc`; M17 `f427b77`
Definition approval: approved; M2 execution approved 2026-08-11
Parent task: none
Parent milestone: none
```

## Objective

Enable visual-only monocular SLAM from raw calibrated Double Sphere (DS) fisheye images while preserving the full calibrated field of view and existing DS stereo, pinhole-monocular, and Kannala--Brandt monocular behavior.

## Acceptance criteria

- [ ] DS monocular settings construct a DS camera and enter `System::TrackMonocular`.
- [ ] Central-bearing tests recover valid relative pose and 3D points.
- [x] Valid DS rays with non-positive camera-frame `z` are not rejected.
- [ ] Invalid domain, poor parallax, bad matches, and invalid pose hypotheses reject safely.
- [ ] DS stereo, pinhole monocular, and Kannala--Brandt monocular regressions pass.
- [x] Raw replay has an honestly recorded initialization/map result and diagnostics.

## Scope

In scope: visual-only `System::MONOCULAR`; native central-bearing DS two-view initialization; DS monocular settings; existing ROS `mono` entry point; focused tests and raw replay.

Out of scope: `TrackFisheyeMonocular`; rectification; RGB-D; IMU-monocular; multi-camera SLAM; calibration estimation; DS stereo changes; external solver dependencies unless later separately approved.

Kalibr is a reference for DS projection, unprojection, validity boundaries, and
test vectors only. TASK-0005 must not import Kalibr code or add it as a build or
runtime dependency.

## Affected areas and conflict assessment

| Area | Expected impact / conflict |
| --- | --- |
| Vendor `DoubleSphere` | Replace its intentional `false` reconstruction stub. |
| Vendor reconstruction helper | Add a narrow central-bearing pose helper; preserve legacy pinhole reconstruction. |
| Vendor `Settings` | Accept DS for `MONOCULAR`; retain DS RGB-D and IMU-monocular rejection. |
| Tracking/System/Frame | Preserve `TrackMonocular`; audit only pinhole visibility assumptions exposed by full-FoV evidence. |
| ROS `src/monocular/` | Reuse current node; add only DS config/runbook or needed metadata validation. |
| TASK-0002 DS stereo | No intended behavior change; retain as regression coverage. |

Not parallel-safe: package/vendor changes are coupled in the canonical checkout.

## Repository scope

| Repository | Target branch | Task branch | Worktree | Baseline / validation |
| --- | --- | --- | --- | --- |
| `.` | `dev` | `task/TASK-0005-double-sphere-monocular-slam` | `/workspace/orbslam3_ros_ws/src/orb_slam3_ros` | `7be47b1`; package build/evaluation later |
| `third_party/ORB-SLAM3` | `master` | `task/TASK-0005-double-sphere-monocular-slam` | `/workspace/orbslam3_ros_ws/src/orb_slam3_ros/third_party/ORB-SLAM3` | `5ebad2f`; focused CTest later |

## Plan

`.agent-workspace/plans/TASK-0005-double-sphere-monocular-slam.md`; no current execution milestone. The plan owns state, scope, validation, risks, and revisions.

## Documentation and ADR traceability

- Source-brief migration: the original request to extend TASK-0002's DS stereo
  model to monocular fisheye SLAM, plan comprehensively before coding, minimize
  disruption, and start from the existing `src/monocular/` path is incorporated
  in this task and its permanent plan.
- - Changed path: `config/monocular/double_sphere_cam0.yaml`; reason: single-camera raw DS calibration from validated Kalibr cam0 values.
- Changed path: `how-to-use-monocular-double-sphere.md`; reason: reproducible existing `mono` invocation and calibration/topic limits.
- No separate ADR is required: M6 records the durable final decision in the permanent plan.

## Current verified state

- TASK-0002 integrated native DS geometry/raw DS stereo but intentionally rejects DS monocular settings and returns `false` from DS two-view reconstruction.
- `TrackMonocular` owns the shared tracking lifecycle and calls the camera polymorphic reconstruction method; a fisheye-specific API would duplicate state.
- The approved route is full-FoV central-bearing reconstruction, validated by positive bearing range, DS domain, triangulation, and reprojection rather than `z > 0`.
- M1 found generic monocular reconstruction and BA paths already use camera
  polymorphism. `Frame::isInFrustum`, `Frame::isInFrustumChecks`, and KeyFrame
  projection helpers still impose pinhole `Pc.z >= 0` and, in places, `x/z`,
  `y/z`; M5 owns evidence-gated runtime repairs for those full-FoV blockers.

## Validation

- M1 completed on 2026-08-11: DS/settings/tracking/reconstruction/visibility
  call paths inspected; `git diff --check` passed for the M1 start contract at
  package commit `40ea51a`.
- M2 vendor implementation committed at `147486a` and focused pose-validation test committed at `3102405`; focused central-bearing and existing DS geometry CTests passed.
- M3 vendor commit `c8e8b36` permits DS only for visual monocular/stereo settings; DS geometry, central-bearing initialization, stereo settings, and new monocular-settings CTests passed (4/4).
- M5 user-operated 10x raw replay on `/data/stereo-test/_0` reached keypoint extraction, tracking, point/map initialization, and several SLAM frames.
- M7 selected `nFeatures=2000`, `scaleFactor=2.0`, `nLevels=8`, `iniThFAST=20`, and `minThFAST=10` after two controlled 1x 772-frame replays. It reduced local-map failures from 340 to 296 and resets from 11 to 4 versus baseline, but stable tracking remains unproven.
- M8 added a configurable sparse-cell FAST fallback and passed focused vendor tests; its 1x replay published 772 cam0 frames but processed 760, with 299 local-map failures and 8 resets. It did not improve the M7 result, so its YAML override was removed and M9 (AGAST detector-only) is ready for approval.
- M10 completed: visual-monocular DS frustum and last-frame projection matching now use DS projection-domain validity; focused tests and a controlled replay are recorded. The replay did not improve the M7 stability metrics, and residual weighting remains deferred.
- M9 added an optional AGAST candidate detector in vendor commit `90015f6`; five focused CTests and the package build passed. Its 1x replay processed 768 of 772 published frames, with 8 maps, 295 local-map failures, and 3 resets. Peripheral associations improved only slightly, so FAST remains the default.
- M12 vendor commit `51de8fb` adds bounded DS local-map matcher diagnostics. Six focused CTests and the package build passed. Replays show only 18-21 percent of 90-135 degree projections found a candidate window, most compared candidates failed the Hamming threshold, and few accepted matches survived pose optimization; unequal callback counts limit A/B metrics.
- M17 vendor commit `f427b77` adds opt-in tangent-patch ORB and BRISK diagnostics. A validated 10x replay yielded 12 bin-2 comparisons: normalized ORB improved mean Hamming best/second distance to 52.4/55.0 from raw 59.8/63.0, but neither it nor BRISK produced a geometry-valid global match; the prototype cost 1.17 s per sampled map point.
- M18 documents the selected M7 profile, executable raw-DS monocular run command, evidence-linked limitations, and likely failures in `README.md` and the detailed runbook.
- M19 adds `scripts/run_ds_monocular_replay.sh`, a process-group-supervised paired replay runner. It stops replay when SLAM exits and stops SLAM (including its descendants) when replay exits or the runner receives `Ctrl-C`; a mocked normal-completion test verified no surviving launcher descendant.

## Next action

TASK-0005 documentation is complete on the task branches. Integration into `dev`/`master`, archive, tag, push, and post-merge validation remain explicitly unapproved.

## Closure

| Repository | Source branch | Target branch | Integration commit | Post-merge validation |
| --- | --- | --- | --- | --- |
| `.` | `not started` | `dev` | `not merged` | `not run` |
| `third_party/ORB-SLAM3` | `not started` | `master` | `not merged` | `not run` |
