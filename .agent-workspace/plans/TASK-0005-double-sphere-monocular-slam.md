# TASK-0005 plan — Native Double Sphere monocular visual SLAM

```text
Record schema: 2
Task: TASK-0005
Status: in-progress
Owner: Codex
Dependencies: TASK-0002 integrated
Plan revision: 3
Current milestone: M1
```

Proposed milestones grant no execution authority.

## Architecture decision

Use `System::TrackMonocular` and `Tracking::GrabImageMonocular` unchanged. `DoubleSphere::ReconstructWithTwoViews` delegates to a narrow central-camera helper. The helper consumes unprojected DS bearings, robustly estimates an essential pose, selects a pose using positive bearing range, triangulates rays, and validates DS domain/reprojection error. It must preserve the full calibrated field of view and never use camera-frame `z > 0` as a visibility proxy.

Kalibr is reference-only: compare its DS equations, domain checks, and focused
test vectors with the existing vendor DS model. Do not import Kalibr code or add
Kalibr as a dependency.

## Milestone index

| ID | Milestone | State | Revision | Depends on | Last change |
| --- | --- | --- | --- | --- | --- |
| M1 | Contract, full-FoV audit, solver design | `in-progress` | 2 | TASK-0002 | Execution approved 2026-08-11 |
| M2 | Central-bearing DS two-view reconstruction | `proposed` | 1 | M1 | Created 2026-08-11 |
| M3 | DS monocular settings/core integration | `proposed` | 1 | M2 | Created 2026-08-11 |
| M4 | ROS configuration/raw-stream operation | `proposed` | 1 | M3 | Created 2026-08-11 |
| M5 | Replay evaluation/full-FoV compatibility audit | `proposed` | 1 | M3, M4 | Created 2026-08-11 |
| M6 | Documentation/merge readiness | `proposed` | 1 | M5 | Created 2026-08-11 |

## M1 — Contract, full-FoV audit, and solver design

State: `in-progress`
Revision: 2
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

## M2 — Central-bearing DS two-view reconstruction

State: `proposed`
Revision: 1
Depends on: M1

Deliverable: DS reconstruction from full-FoV central-bearing correspondences. Scope: pose estimation, pose disambiguation, ray triangulation, and DS-domain/reprojection validation only. Tests: exact/noisy scenes, valid non-positive-z rays, outliers, bad matches, invalid rays, pure rotation, and poor parallax. Preserve `TrackMonocular`, legacy `TwoViewReconstruction`, and DS stereo.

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

State: `proposed`
Revision: 1
Depends on: M3, M4

Record initialization attempts, matches, bearing inliers, triangulated points, map creation, tracking losses, and timing. Repair only identified downstream pinhole assumptions with focused regression tests.

## M6 — Documentation and merge readiness

State: `proposed`
Revision: 1
Depends on: M5

Deliverable: runbook, limitations, evidence, reviewed diffs, and vendor/package validation. Integration remains separately approval-gated.

## Plan change log

| Date | Milestone | Change | Reason | Approval |
| --- | --- | --- | --- | --- |
| 2026-08-11 | Plan, M1-M6 | Revision 1 created | User approved visual-only, full-FoV DS monocular planning with central-bearing initialization and no fisheye-specific tracking API | approved for tracking/planning; execution pending |
| 2026-08-11 | Architecture decision | Revision 2 records Kalibr as a reference-only source | User rejected a new dependency; reuse only the mathematical behavior as a comparison/reference | approved |
| 2026-08-11 | M1 | Revision 3 starts M1 and records its Kalibr/central-bearing software-design contract | User approved branch creation, commit, and M1 start | approved |
