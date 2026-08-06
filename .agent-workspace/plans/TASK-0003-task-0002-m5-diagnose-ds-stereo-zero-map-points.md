# TASK-0003 plan — Diagnose TASK-0002 M5 DS stereo zero-map-point failure

Record schema: 2
Task: TASK-0003
Status: completed
Owner: Codex
Dependencies: TASK-0002 M5 reproduction evidence; child integration completed
Plan revision: 11
Current milestone: M4

The task is the durable diagnostic/fix contract. This permanent plan preserves
the completed execution strategy and milestone history.

## Milestone states

| State | Meaning |
| --- | --- |
| `proposed` | Recorded discovery with no execution authority. |
| `pending` | Approved future work with incomplete prerequisites. |
| `ready-for-approval` | Defined next slice awaiting approval. |
| `in-progress` | Explicitly approved active work. |
| `blocked` | Approved work stopped by a recorded condition. |
| `completed` | Completion condition met with validation. |
| `deferred` | Valid work postponed. |
| `superseded` | Work replaced by another decision. |

## Milestone index

| ID | Milestone | State | Revision | Depends on | Last change |
| --- | --- | --- | --- | --- | --- |
| M1 | Reproduce and measure the pipeline | `completed` | 2 | none | Empty range confirmed; 84-point map initialized |
| M5 | Isolate second-frame heap corruption | `completed` | 2 | M1 | ABI bad-free and viewer overflow isolated |
| M2 | Determine root cause and approve correction | `completed` | 3 | M5 | Correction approved 2026-08-04 |
| M3 | Implement focused fix and regression test | `completed` | 2 | M2 | Vendor commit `4da5914` |
| M6 | Correct relocalization stereo indexing | `completed` | 1 | M3 | Vendor commit `28ecb3e` |
| M7 | Correct local-mapping rectified-depth indexing | `completed` | 1 | M6 | Vendor commit `161b12a` |
| M8 | Materialize optimizer projection Jacobian | `completed` | 1 | M7 | Vendor commit `f5cf12e` |
| M9 | Correct keyframe-culling stereo indexing | `completed` | 1 | M8 | Vendor commit `5ebad2f` |
| M4 | Validate live replay and hand back to TASK-0002 M5 | `completed` | 6 | M9 | Integrated and post-integration replay passed the safety boundary |

## M1 — Reproduce and measure the pipeline

State: `completed`
Revision: 2
Depends on: none

### Deliverable

A reproducible 1x replay and synchronized-pair diagnostic with counts at every
image-to-map-point boundary.

### Scope

Transport timing, decoded images, ORB extraction, stereo candidates, DS
epipolar checks, triangulation, depth/reprojection filters, and map-point count.

### Validation

- Run inside `orb-slam3-ros-dev`.
- Record commands, timestamps, rates, and per-stage counts.

### Completion condition

The range experiment reports extracted, eligible, ratio-match, triangulation,
and map-point counts and confirms or rejects the empty-range diagnosis.

### Decisions and risks

The user approved changing only the DS overlap classification to the complete image as a diagnostic experiment. Do not change thresholds or calibration.

### Closeout

- **What:** Classified the full DS image as stereo-eligible and reported extraction, matching, triangulation, and map-point counts.
- **Why:** `[0, -1]` put every feature in the mono-only prefix and left stereo descriptor ranges empty.
- **How:** `[0, image_width - 1]` makes both mono-prefix counts zero while preserving existing extraction, matching, DS geometry, calibration, and thresholds.
- **Where:** `third_party/ORB-SLAM3/src/Frame.cc` in vendor commit `f4153e9`; coordinating package commit `171b16b`.
- **Evidence:** DS CTest passed 3/3. Live 10x replay reported 1,011/1,007 eligible features, 110 ratio matches, 84 triangulations, and `New Map created with 84 points`.
- **Known limits:** The requested final 1x replay remains pending. The second pair produced 73 triangulations and then aborted with heap corruption; safe continued tracking is not established.

## M5 — Isolate second-frame heap corruption

State: `completed`
Revision: 2
Depends on: M1

### Deliverable

An instrumentation-backed report locating the original invalid memory access
that manifests as `double free or corruption (out)` after the second DS pair.

### Scope

AddressSanitizer reproduction and the narrow diagnostics needed to distinguish
stereo index misuse, object lifetime, and tracking/map/viewer concurrency. No
production correction belongs in M5.

### Validation

- Build the TASK-0003 vendor library, g2o, and ROS stereo executable with ASan.
- Replay the supplied data at `playback_rate:=1.0` until the first finding.
- Rebuild g2o with the matching C++ standard and repeat to test the ABI finding.

### Completion condition

Identify the first invalid operation, owning code path, affected object or
index, and actionable stack trace; define the minimal correction boundary for
M2.

### Decisions and risks

Approved by the user on 2026-08-04. Per protocol this uses the next unused ID
M5 rather than inserting M1.1.

### Closeout

- **What:** ASan identified an Eigen allocator ABI mismatch. ORB-SLAM3's C++14
  code allocated `g2o::VertexSE3Expmap` with Eigen's aligned allocator, while
  compiler-default C++17 g2o destroyed the interior pointer with global sized
  `delete`. A diagnostic C++14 g2o rebuild removed that bad-free and exposed a
  second defect: `FrameDrawer::Update()` read right-camera features through the
  left-only `mvCurrentKeys` vector.
- **Why:** Restoring DS stereo matches made second-frame pose optimization and
  tracked-feature visualization reachable. Both defects prevent safe tracking.
- **How:** The first ASan trace tied the address 16 bytes inside an Eigen-aligned
  allocation in `Optimizer::PoseOptimization()` to deletion in
  `g2o::HyperGraph::clear()`. Generated flags proved C++14/C++17 disagreement.
  With both sides at C++14, the next run instead reported a heap-buffer-overflow
  because the combined `Nleft + Nright` loop used `mvCurrentKeys[i]` for right
  indices.
- **Where:** `Thirdparty/g2o/CMakeLists.txt`,
  `Thirdparty/g2o/g2o/types/types_six_dof_expmap.h:61`, `src/Optimizer.cc:829`,
  `Thirdparty/g2o/g2o/core/hyper_graph.cpp:154`, and
  `src/FrameDrawer.cc:413-430`. The package wrapper is only the synchronous
  caller; `System::TrackStereo()` clones both images before tracking.
- **Evidence:** Fully instrumented 1x replay first reported an invalid free at
  g2o teardown with its allocation origin in Eigen aligned allocation. After
  configuring g2o with `CMAKE_CXX_STANDARD=14`, the same pairs produced 110/84
  and 106/73 match/triangulation counts without that bad-free, then ASan reported
  a read 252 bytes beyond the left-keypoint vector at `FrameDrawer.cc:425`.
- **Known limits:** M5 made no production correction. Continued tracking,
  release behavior, and a full 772-frame replay remain unverified.

## M2 — Determine root cause and approve correction

State: `completed`
Revision: 3
Depends on: M5

### Deliverable

An evidence-backed root-cause explanation and minimal correction proposal.

### Scope

1. Require C++14 in `Thirdparty/g2o/CMakeLists.txt`, matching ORB-SLAM3's
   existing standard and Eigen allocator ABI.
2. In `src/FrameDrawer.cc`, select combined indices below `Nleft` from
   `mvCurrentKeys`; select right indices from
   `mvCurrentKeysRight[i - Nleft]`. Reuse the selected keypoint for matched and
   outlier recording.
3. Add focused regression coverage for left and right tracked/outlier entries
   and verify matching C++ standards at build time.

Do not change ROS message ownership, DS calibration, matching thresholds,
geometry checks, viewer threading, or the full-image overlap correction.

### Validation

- Rebuild standalone g2o and ORB-SLAM3 with matching C++14 flags under ASan.
- Exercise `FrameDrawer::Update()` with left and right map-point/outlier indices.
- Repeat the two-frame 1x replay with no ASan finding through the former boundary.

### Completion condition

The two corrections, regression boundary, and runtime validation are explicit
and approved.

### Decisions and risks

Pinning g2o to C++14 is smaller than upgrading the legacy ORB-SLAM3 tree to
C++17. The keypoint fix must preserve the combined `mvpMapPoints` and
`mvbOutlier` indexing already used by right-frame drawing. The two changes form
one M3 safety slice because the second failure is reached only after correcting
the first.

## M3 — Implement focused fix and regression test

State: `completed`
Revision: 2
Depends on: M2

### Deliverable

The approved minimal fix with a regression test.

### Scope

- Require C++14 for standalone g2o in `Thirdparty/g2o/CMakeLists.txt`.
- Correct combined left/right coordinate selection in `src/FrameDrawer.cc`.
- Add focused regression coverage for both camera sides and outlier states.
- Do not alter DS geometry, calibration, thresholds, ROS APIs, or threading.

### Validation

- Focused dual-camera index regression test.
- Existing Double Sphere CTests.
- ASan build of g2o, ORB-SLAM3, and the ROS stereo executable.
- 1x replay through the former second-frame failure boundary.

### Completion condition

The verified defect is corrected without regressing existing DS geometry.

### Decisions and risks

Use the recorded task branches in the canonical checkouts. Preserve combined
map-point/outlier indexing and translate only the keypoint coordinate source.

### Closeout

- **What:** Required C++14 for standalone g2o and made `FrameDrawer` translate
  combined indices to left/right keypoints with bounds-checked access.
- **Why:** Eigen allocator semantics differed across C++14/C++17, and the
  viewer preparation loop read right-camera indices from the left vector.
- **How:** g2o now declares the same standard as ORB-SLAM3. `FrameDrawer`
  centralizes combined-index translation and reuses the selected keypoint for
  matched and outlier paths.
- **Where:** Vendor commit `4da5914`; `Thirdparty/g2o/CMakeLists.txt`,
  `include/FrameDrawer.h`, `src/FrameDrawer.cc`, and
  `test/frame_drawer_stereo_index_test.cpp`.
- **Evidence:** ASan CTest passed 4/4; the ROS ASan build completed; 1x replay
  passed the former second-frame bad-free and viewer-overflow boundaries.
- **Known limits:** A later relocalization path exposed a separate combined-index
  overflow at `src/ORBmatcher.cc:1973`, now owned by M6. Full replay is pending.

## M6 — Correct relocalization stereo indexing

State: `completed`
Revision: 1
Depends on: M3

### Deliverable

A bounds-safe orientation check for combined left/right keyframe feature
indices during projection-based relocalization, with focused regression.

### Scope

- Translate keyframe index `i` through `NLeft` before reading its orientation.
- Keep current-frame projection search on the left camera and preserve descriptor,
  map-point, threshold, and histogram behavior.
- Add a focused test for left and right keyframe orientation lookup.

### Validation

- Focused combined-index regression test and existing 4 DS tests.
- ASan rebuild and 1x replay beyond the former fourth-pair failure.

### Completion condition

Relocalization no longer reads either keypoint vector out of bounds, and ASan
passes the previously failing path.

### Decisions and risks

This is the same dual-camera representation boundary but an independently
verified call path. The user's instruction to execute all TASK-0003 milestones
authorizes sequential execution; M4 remains gated until M6 passes.

### Closeout

- **What:** Relocalization now resolves combined keyframe indices through
  `NLeft` before reading feature orientation.
- **Why:** The map-point loop includes right-camera entries, while `mvKeysUn`
  contains only left-camera keypoints in the dual-camera representation.
- **How:** A bounds-checked helper selects mono/left or right keypoints without
  changing projection search, descriptor thresholds, or rotation histograms.
- **Where:** Vendor commit `28ecb3e`; `include/ORBmatcher.h`,
  `src/ORBmatcher.cc`, and `test/orbmatcher_stereo_index_test.cpp`.
- **Evidence:** ASan CTest passed 5/5. The 1x replay completed the formerly
  failing relocalization path and printed `Relocalized!!` without an
  `ORBmatcher` report.
- **Known limits:** ASan next reported a separate local-mapping overflow at
  `src/LocalMapping.cc:500`, now owned by M7. Full replay remains pending.

## M7 — Correct local-mapping rectified-depth indexing

State: `completed`
Revision: 1
Depends on: M6

### Deliverable

Prevent dual-camera triangulation matches from indexing the left-only
rectified-stereo coordinate and depth vectors with right-camera indices.

### Scope

- Read `mvuRight` and `mvDepth` only for rectified stereo keyframes without a
  second camera.
- Preserve dual-camera left/right keypoint selection, camera poses,
  triangulation, reprojection checks, and thresholds.
- Add focused regression coverage proving that dual-camera access does not
  touch an empty rectified-stereo vector.

### Validation

- Focused rectified-versus-dual-camera access regression and existing 5 tests.
- ASan rebuild and 1x replay beyond the former local-mapping failure.

### Completion condition

Local mapping no longer reads `mvuRight` or `mvDepth` out of bounds for a
right-camera match, and ASan passes the previously failing path.

### Decisions and risks

`mvuRight` and `mvDepth` represent classic rectified stereo and have `NLeft`
entries in dual-camera frames. The correction must short-circuit those reads;
it must not reinterpret a right-camera combined index as a rectified match.

### Closeout

- **What:** Local mapping no longer reads classic rectified-stereo coordinates
  for dual-camera features.
- **Why:** A combined right-camera index is valid for `mvKeysRight` but outside
  the left-only `mvuRight` and `mvDepth` arrays.
- **How:** A focused helper returns no rectified observation without touching
  the coordinate vector when a second camera exists; rectified stereo keeps
  bounds-checked access and its existing validity rule.
- **Where:** Vendor commit `161b12a`; `include/StereoFeatureAccess.h`,
  `src/LocalMapping.cc`, and `test/stereo_feature_access_test.cpp`.
- **Evidence:** ASan CTest passed 6/6. Replay passed the former
  `LocalMapping.cc:500` overflow and entered local bundle adjustment.
- **Known limits:** ASan next found a separate Eigen expression lifetime error
  at `src/OptimizableTypes.cpp:152`, now owned by M8.

## M8 — Materialize optimizer projection Jacobian

State: `completed`
Revision: 1
Depends on: M7

### Deliverable

Eliminate the dangling Eigen expression used by
`EdgeSE3ProjectXYZ::linearizeOplus()` during local bundle adjustment.

### Scope

- Materialize the negated camera projection Jacobian as an explicit
  `Eigen::Matrix<double, 2, 3>` before using it twice.
- Preserve Jacobian mathematics, optimizer configuration, and camera models.

### Validation

- Existing 6 ASan CTests.
- ASan 1x replay through local bundle adjustment beyond the former
  `OptimizableTypes.cpp:152` failure.

### Completion condition

The optimizer no longer reads a destroyed projection-Jacobian temporary, and
ASan passes the previously failing bundle-adjustment path.

### Decisions and risks

`auto projectJac = -pCamera->projectJac(xyz_trans)` stores an Eigen lazy
expression referring to the returned temporary, which expires at the
semicolon. Explicit matrix materialization is the minimal lifetime correction.

### Closeout

- **What:** Materialized the negated projection Jacobian before reuse.
- **Why:** Eigen's lazy `auto` expression referenced a returned temporary after
  its lifetime ended.
- **How:** Replaced the deduced expression with an explicit constant
  `Eigen::Matrix<double, 2, 3>` without changing the formula.
- **Where:** Vendor commit `f5cf12e`; `src/OptimizableTypes.cpp`.
- **Evidence:** ASan CTest passed 6/6. Replay passed local bundle adjustment
  without the former stack-use-after-scope report.
- **Known limits:** ASan next reported a combined-index depth overflow in
  keyframe culling at `src/LocalMapping.cc:968`, now owned by M9.

## M9 — Correct keyframe-culling stereo indexing

State: `completed`
Revision: 1
Depends on: M8

### Deliverable

Make keyframe redundancy culling respect left-only depth storage and the
right-camera keypoint offset in dual-camera keyframes.

### Scope

- Apply close-depth filtering only to left/rectified feature slots; skip the
  duplicated right-camera observation without indexing `mvDepth`.
- Subtract `NLeft` before selecting a right keypoint octave.
- Preserve redundancy thresholds and observation counting.

### Validation

- Extend focused stereo feature-access coverage and pass all ASan CTests.
- ASan 1x replay beyond the former `LocalMapping.cc:968` failure.

### Completion condition

Keyframe culling performs no out-of-bounds depth or right-keypoint access for
combined dual-camera indices, and ASan passes the prior boundary.

### Decisions and risks

Dual-camera stereo map points are recorded in both left and right feature
slots. Culling should evaluate their close depth once through the left slot,
not reinterpret the duplicated right slot as a depth-vector index.

### Closeout

- **What:** Keyframe culling now evaluates dual-camera depth through left
  observations only and translates right keypoint indices by `NLeft`.
- **Why:** The combined map-point vector duplicates stereo observations, while
  `mvDepth` is left-only and `mvKeysRight` is zero-based on the right camera.
- **How:** A bounds-checked close-depth helper skips combined right slots, and
  right octave lookup subtracts the left count.
- **Where:** Vendor commit `5ebad2f`; `include/StereoFeatureAccess.h`,
  `src/LocalMapping.cc`, and `test/stereo_feature_access_test.cpp`.
- **Evidence:** ASan CTest passed 6/6. The boundary replay processed multiple
  maps, relocalizations, bundle adjustments, and culling cycles with no ASan
  report through the former `LocalMapping.cc:968` failure.
- **Known limits:** The complete 772-frame M4 replay remains to be run.

## M4 — Validate live replay and hand back to TASK-0002 M5

State: `completed`
Revision: 6
Depends on: M9

### Deliverable

Docker-based live replay evidence and an explicit TASK-0002 M5 resumption
recommendation.

### Scope

M5 replay and evidence closeout only.

### Validation

- Run inside `orb-slam3-ros-dev`.
- Record CameraInfo validation, synchronization, map points, and tracking.

### Completion condition

The child is integrated and post-merge validation satisfies TASK-0002 M5's
recorded resumption condition.

### Decisions and risks

Resolved supporting evidence moves to `.agent-workspace/archive/evidence/`;
the permanent task and plan remain.

### Closeout

- **What:** Rebuilt g2o, ORB-SLAM3, and the ROS package consistently in Release
  mode, passed all six focused CTests, and replayed every supplied stereo pair
  at 1x.
- **Why:** A prior Release attempt mixed a Release ORB-SLAM3 library with an
  ASan g2o library. Rebuilding the complete dependency chain removed that
  invalid diagnostic configuration before measuring tracking behavior.
- **How:** The replay processed all 772 synchronized pairs. Left extraction
  ranged from 960-1,014 features, right extraction from 995-1,014, ratio
  matches from 23-165, and triangulations from 2-113. It initialized six
  non-empty maps with 84, 63, 68, 52, 39, and 63 points.
- **Evidence:** All 6/6 Release CTests passed; `colcon build --packages-select
  orbslam3 --cmake-force-configure` passed; the replay publisher finished all
  772 streams; the tracking node processed 772 diagnostic pairs and produced
  no heap-corruption, allocation, sanitizer, segmentation, or abort report.
- **Post-integration evidence:** Vendor integration fast-forwarded to
  `5ebad2f`; package integration commit `e53cd1d` merged the child into the
  TASK-0002 branch. The integrated state passed 6/6 CTests, the ROS package
  build, workspace validation, and another 772/772-pair 1x replay. That replay
  created four non-empty maps (84, 40, 68, and 74 points), logged no active-map
  reset or memory failure, and still logged 128 local-map tracking failures.
- **Known limits:** Tracking is not stable. TASK-0002 M5 owns that honest
  evaluation result; stable-tracking correction requires separately approved
  scope if it is pursued.

## Plan change log

| Date | Milestone | Change | Reason | Approval |
| --- | --- | --- | --- | --- |
| 2026-08-04 | Plan, M1-M4 | Proposed | TASK-0002 M5 produced zero map points | approved for tracking; execution pending |
| 2026-08-04 | M1 | Started | User approved TASK-0003 contract and M1; separate package and vendor branches/worktree recorded | approved |
| 2026-08-04 | M1 | Revision 2: full-image range experiment | Confirm the empty stereo range while counting each boundary | approved by user |
| 2026-08-04 | M1, M5, M2 | Closed M1; added M5 and revised M2 dependency | Full-image matching restored 84 map points but exposed second-frame heap corruption | approved by user |
| 2026-08-04 | M5, M2 | Closed M5 revision 2; promoted M2 revision 3 for approval | ASan proved a C++14/C++17 Eigen allocator ABI mismatch, then exposed combined-index misuse in `FrameDrawer::Update()` | M5 evidence complete; M2 execution pending user approval |
| 2026-08-04 | M2, M3 | Closed M2; started M3 revision 2 | User approved the proposed two-part correction and asked to proceed | approved by user |
| 2026-08-04 | M3, M6, M4 | Closed M3; added and started M6; revised M4 dependency | M3 passed its former boundary, then ASan exposed a later relocalization combined-index overflow | approved by user's execute-all-milestones instruction |
| 2026-08-04 | M6, M7, M4 | Closed M6; added and started M7; revised M4 dependency | M6 passed relocalization, then ASan exposed left-only `mvuRight` access in dual-camera local mapping | approved by user's execute-all-milestones instruction |
| 2026-08-04 | M7, M8, M4 | Closed M7; added and started M8; revised M4 dependency | M7 passed its local-mapping overflow, then ASan exposed a dangling Eigen lazy expression in bundle adjustment | approved by user's execute-all-milestones instruction |
| 2026-08-04 | M8, M9, M4 | Closed M8; added and started M9; revised M4 dependency | M8 passed bundle adjustment, then ASan exposed combined-index depth access in keyframe culling | approved by user's execute-all-milestones instruction |
| 2026-08-04 | M9, M4 | Closed M9; started M4 revision 5 | M9 passed repeated culling and mapping cycles with no ASan report; full replay is now unblocked | approved by user's execute-all-milestones instruction |
| 2026-08-04 | M4 | Revision 6: branch validation complete; ready for integration approval | Consistent Release tests/build passed and all 772 pairs produced stereo points without a crash, but tracking remained unstable | verified; integration and post-merge validation pending |
| 2026-08-04 | M4 | Completed and archived TASK-0003 | Child commits were integrated into both TASK-0002 branches and the integrated 772-pair replay passed without a memory failure | verified under the user's execute-all-milestones instruction |
