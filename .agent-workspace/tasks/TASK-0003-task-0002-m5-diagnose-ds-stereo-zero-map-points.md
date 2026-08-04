# TASK-0003 — Diagnose TASK-0002 M5 Double Sphere stereo zero-map-point failure

Record schema: 2
Status: in-progress
Owner: Codex
Parallel-safe: no
Parallel approval: not-required
Plan source: `.agent-workspace/plans/TASK-0003-task-0002-m5-diagnose-ds-stereo-zero-map-points.md`
Current milestone: M5
Last verified commit: `20812c9`; vendor `f4153e9`
Definition approval: approved 2026-08-04
Parent task: TASK-0002
Parent milestone: M5

## Objective

Identify the first pipeline stage causing native Double Sphere stereo
initialization to create zero map points, implement only the evidence-supported
correction, and return validated runtime evidence to TASK-0002 M5.

## Acceptance criteria

- [ ] Reproduce the zero-map-point failure at `playback_rate:=1.0` inside
  `orb-slam3-ros-dev`.
- [ ] Record synchronized-pair timing and counts from decoded images through
  ORB extraction, stereo candidates, epipolar filtering, triangulation,
  depth/reprojection filtering, and final map-point creation.
- [ ] Identify the first failing boundary with reproducible evidence.
- [ ] Add a focused regression test for the verified defect.
- [ ] Implement the smallest evidence-supported fix without rectification,
  calibration substitution, or speculative threshold weakening.
- [ ] Pass focused regression tests and the existing Double Sphere tests.
- [ ] Rerun Docker-based M5 replay and record the tracking result.
- [ ] Supply evidence sufficient to decide whether TASK-0002 M5 can resume.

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
- These areas overlap TASK-0002, so TASK-0003 is not parallel-safe. TASK-0002
  M5 remains blocked. Per the user-approved temporary workflow, the canonical
  checkout switches sequentially between the distinct TASK-0002 and TASK-0003
  branches; they must never execute concurrently.

## Repository scope

| Repository | Target branch | Task branch | Worktree | Baseline / validation |
| --- | --- | --- | --- | --- |
| `.` | TASK-0002 integration result, then `dev` | `task/TASK-0003-task-0002-m5-diagnose-ds-stereo-zero-map-points` | `/workspace/orbslam3_ros_ws/src/orb_slam3_ros` | `8e16548`; canonical checkout migrated at `171b16b` |
| `third_party/ORB-SLAM3` | TASK-0002 integration result, then pinned submodule | `task/TASK-0003-task-0002-m5-diagnose-ds-stereo-zero-map-points` | `/workspace/orbslam3_ros_ws/src/orb_slam3_ros/third_party/ORB-SLAM3` | `d6d9b18`; diagnostic commit `f4153e9` |

## Plan

`.agent-workspace/plans/TASK-0003-task-0002-m5-diagnose-ds-stereo-zero-map-points.md`; current milestone M5.

## Documentation and ADR traceability

- Changed path: `.agent-workspace/evidence/TASK-0003-task-0002-m5-zero-map-points-diagnostic.md`
- Reason and supporting evidence: preserves the originating TASK-0002 M5
  reproduction and staged diagnostic while TASK-0003 remains open.

## Current verified state

M1 confirmed the first failing boundary: DS overlap `[0, -1]` classified all features as mono-only and supplied empty descriptor ranges to stereo matching. Full-image classification produced 110 ratio matches, 84 triangulated points, and initialized a map with 84 points. The second pair then exposed `double free or corruption (out)`, now owned by M5.

## Validation

- Focused Double Sphere CTest passed 3/3 on vendor commit `f4153e9`.
- Direct in-container replay confirmed non-zero map initialization and reproduced the second-pair allocator abort.

## Next action

Execute M5 with AddressSanitizer and identify the first invalid memory access.

## Closure

| Repository | Source branch | Target branch | Integration commit | Post-merge validation |
| --- | --- | --- | --- | --- |
| `.` | not merged | not resolved | not merged | not run |
| `third_party/ORB-SLAM3` | not merged | not resolved | not merged | not run |

- Deviations from plan: none.
