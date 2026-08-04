# TASK-0003 — Diagnose TASK-0002 M5 Double Sphere stereo zero-map-point failure

Record schema: 2
Status: archived
Owner: Codex
Parallel-safe: no
Parallel approval: not-required
Plan source: `.agent-workspace/plans/TASK-0003-task-0002-m5-diagnose-ds-stereo-zero-map-points.md`
Current milestone: M4
Last verified commit: package integration `e53cd1d`; vendor integration `5ebad2f`
Definition approval: approved 2026-08-04
Parent task: TASK-0002
Parent milestone: M5

## Objective

Identify the first pipeline stage causing native Double Sphere stereo
initialization to create zero map points, implement only the evidence-supported
correction, and return validated runtime evidence to TASK-0002 M5.

## Acceptance criteria

- [x] Resolve the proposed 1x zero-point reproduction: approved M1 revision 2
  accepted the decisive range experiment after the original 10x failure; all
  corrected validation then ran at 1x.
- [x] Record the counts needed to locate the first failing boundary: approved
  M1 revision 2 stopped at the empty descriptor range, while corrected 1x
  replay recorded extraction, candidates, ratio matches, triangulation, final
  map creation, and tracking. Fine-grained downstream rejection counts were
  superseded once the earlier zero-input boundary was proven.
- [x] Identify the first failing boundary with reproducible evidence.
- [x] Add focused regression coverage for the verified defects.
- [x] Implement the smallest evidence-supported fixes without rectification,
  calibration substitution, or speculative threshold weakening.
- [x] Pass focused regression tests and the existing Double Sphere tests.
- [x] Rerun Docker-based M5 replay and record the tracking result.
- [x] Supply evidence sufficient to decide whether TASK-0002 M5 can resume.

## Scope

In scope: replay timing and synchronization diagnosis, a known synchronized
image-pair diagnostic, ORB extraction and stereo association counts, DS
epipolar/triangulation/reprojection behavior, a focused correction, regression
coverage, and Docker-based replay validation.

Out of scope: modifying `camera_dataset_replay`, rectifying or converting raw
images to virtual pinhole images, weakening geometry checks without evidence,
changing calibration to conceal the failure, monocular DS, and TASK-0002
integration.

## Affected areas and conflict assessment

- Potentially `src/stereo/`, package tests/tools, and
  `third_party/ORB-SLAM3` stereo/DS paths.
- These areas overlap TASK-0002, so TASK-0003 was not parallel-safe. TASK-0002
  M5 remained blocked during child execution. Per the user-approved temporary workflow, the canonical
  checkout switches sequentially between the distinct TASK-0002 and TASK-0003
  branches; they must never execute concurrently.

## Repository scope

| Repository | Target branch | Task branch | Worktree | Baseline / validation |
| --- | --- | --- | --- | --- |
| `.` | TASK-0002 integration result, then `dev` | `task/TASK-0003-task-0002-m5-diagnose-ds-stereo-zero-map-points` | `/workspace/orbslam3_ros_ws/src/orb_slam3_ros` | `8e16548`; canonical checkout migrated at `171b16b` |
| `third_party/ORB-SLAM3` | TASK-0002 integration result, then pinned submodule | `task/TASK-0003-task-0002-m5-diagnose-ds-stereo-zero-map-points` | `/workspace/orbslam3_ros_ws/src/orb_slam3_ros/third_party/ORB-SLAM3` | `d6d9b18`; diagnostic commit `f4153e9` |

## Plan

`.agent-workspace/plans/TASK-0003-task-0002-m5-diagnose-ds-stereo-zero-map-points.md`; current milestone M4.

## Documentation and ADR traceability

- Changed path: `.agent-workspace/archive/evidence/TASK-0003-task-0002-m5-zero-map-points-diagnostic.md`
- Reason and supporting evidence: preserves the originating TASK-0002 M5
  reproduction and staged diagnostic while TASK-0003 remains open.

## Current verified state

M1 confirmed the first failing boundary: DS overlap `[0, -1]` classified all
features as mono-only and supplied empty descriptor ranges to stereo matching.
Full-image classification produced 110 ratio matches, 84 triangulated points,
and initialized a map with 84 points.

M5 identified two memory defects. ORB-SLAM3 was compiled as C++14 while
standalone g2o used compiler-default C++17; Eigen therefore allocated
`VertexSE3Expmap` with its C++14 aligned allocator, but g2o destroyed the
interior pointer with global `delete`. Rebuilding g2o as C++14 removed that
bad-free and exposed a `FrameDrawer::Update()` out-of-bounds read: its combined
left-plus-right loop indexed right-camera entries through `mvCurrentKeys`, the
left-only vector. The ROS wrapper is not the owning fault path because
`System::TrackStereo()` clones both images before synchronous tracking.

M3 aligned g2o and ORB-SLAM3 on C++14 and corrected `FrameDrawer`'s combined
left/right keypoint selection. ASan replay passed the former second-frame
boundary, then exposed a later relocalization overflow in
`ORBmatcher::SearchByProjection()` when a combined keyframe map-point index was
used against the left-only `mvKeysUn` vector.

M6 corrected that relocalization keypoint lookup and passed its former ASan
boundary. The next report occurs in `LocalMapping::CreateNewMapPoints()`:
dual-camera match index `idx2` may address `mvKeysRight`, but the code also uses
it unconditionally against left-only `mvuRight`. M7 owns this distinct
rectified-stereo versus dual-camera representation boundary.

M7 short-circuited those rectified coordinate/depth reads and passed its former
ASan boundary. Local bundle adjustment then exposed a separate stack-use-after-
scope: `auto` retained a lazy negation expression referencing a projection-
Jacobian temporary after the temporary had been destroyed. M8 owns explicit
matrix materialization at that boundary.

M8 materialized the Jacobian and passed local bundle adjustment. The next ASan
report occurs in keyframe culling, where its combined map-point loop indexes
left-only `mvDepth` with a duplicated right-camera observation. The adjacent
right-keypoint octave lookup also omits the `NLeft` offset. M9 owns both
representation corrections within that one culling path.

M9 corrected both keyframe-culling accesses. Its boundary replay continued
through multiple maps, local bundle adjustments, relocalizations, and culling
cycles without an ASan report. M4 now owns the complete dataset replay and
parent-task handoff.

M4 branch validation processed all 772 synchronized pairs from
`/data/stereo-test/_0` at `playback_rate:=1.0` in a consistent Release build.
Every pair produced non-empty left/right feature sets and stereo
triangulations, and the node completed without heap corruption, an ASan-style
memory failure, or a crash. This resolves the original zero-map-point and
memory-safety failures. It does not establish stable tracking: the replay
created six non-empty maps, logged 213 local-map tracking failures, and reset
the active map three times. Stable-tracking diagnosis is therefore a distinct
follow-up concern for TASK-0002 M5 after this child is integrated.

## Validation

- Focused Double Sphere CTest passed 3/3 on vendor commit `f4153e9`.
- Direct in-container replay confirmed non-zero map initialization and reproduced the second-pair allocator abort.

- A fully instrumented ORB-SLAM3/g2o replay at `playback_rate:=1.0` located the
  bad-free at `g2o::HyperGraph::clear()` and its aligned allocation at
  `Optimizer::PoseOptimization()`.
- Rebuilding instrumented g2o with `CMAKE_CXX_STANDARD=14` removed the
  allocator mismatch; the same replay then reported the first downstream
  failure as a heap-buffer-overflow at `FrameDrawer.cc:425`.
- M3 focused ASan CTest passed 4/4, and the ROS ASan build completed.
- M3 replay processed four stereo pairs without either prior memory error, then
  ASan reported the new relocalization overflow at `ORBmatcher.cc:1973`.
- M6 focused ASan CTest passed 5/5. Replay completed relocalization, then ASan
  reported the next overflow at `LocalMapping.cc:500` in the mapping thread.
- M7 focused ASan CTest passed 6/6. Replay entered local bundle adjustment,
  where ASan reported stack-use-after-scope at `OptimizableTypes.cpp:152`.
- M8 retained the 6/6 ASan CTest result and passed bundle adjustment; ASan then
  reported the next overflow at `LocalMapping.cc:968` in keyframe culling.
- M9 retained the 6/6 ASan CTest result and ran repeated mapping/culling cycles
  beyond the former overflow with no ASan log produced.
- A consistent Release rebuild passed all 6 CTests and the ROS package build.
- The Release 1x replay processed all 772 pairs. Extraction ranged from
  960-1,014 left and 995-1,014 right features; ratio matches ranged from
  23-165 and triangulations from 2-113 per pair. It created non-empty maps with
  84, 63, 68, 52, 39, and 63 points and did not crash.
- The same replay recorded 213 `Fail to track local map!` messages and three
  active-map resets, so memory safety passed but stable tracking did not.

## Next action

None. TASK-0003 is integrated and archived; TASK-0002 M5 owns the recorded
tracking-quality result and mainline review.

## Closure

| Repository | Source branch | Target branch | Integration commit | Post-merge validation |
| --- | --- | --- | --- | --- |
| `.` | `task/TASK-0003-task-0002-m5-diagnose-ds-stereo-zero-map-points` | `task/TASK-0002-native-double-sphere-stereo-support` | `e53cd1d` | 772/772 replay pairs processed; ROS build and workspace validation passed |
| `third_party/ORB-SLAM3` | `task/TASK-0003-task-0002-m5-diagnose-ds-stereo-zero-map-points` | `task/TASK-0002-native-double-sphere-stereo-support` | `5ebad2f` (fast-forward) | 6/6 CTests passed; complete replay produced no memory failure |

- Deviations from the original acceptance wording: the uncorrected zero-point
  behavior was recorded at 10x rather than repeated at 1x, and downstream
  epipolar/depth/reprojection rejection counts were not split individually.
  Approved M1 revision 2 stopped at the earlier, decisive empty-descriptor
  boundary; corrected 1x runs subsequently measured extraction, ratio matches,
  triangulation, final map creation, and tracking across all 772 pairs.
