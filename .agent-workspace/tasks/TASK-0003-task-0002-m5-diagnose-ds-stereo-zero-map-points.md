# TASK-0003 — Diagnose TASK-0002 M5 Double Sphere stereo zero-map-point failure

Record schema: 2
Status: proposed
Owner: Codex
Parallel-safe: no
Parallel approval: not-approved
Plan source: `.agent-workspace/plans/TASK-0003-task-0002-m5-diagnose-ds-stereo-zero-map-points.md`
Current milestone: M1
Last verified commit: not-yet-verified
Definition approval: pending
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
  M5 remains blocked and no TASK-0003 implementation may use TASK-0002's
  branch/worktree.

## Repository scope

| Repository | Target branch | Task branch | Worktree | Baseline / validation |
| --- | --- | --- | --- | --- |
| `.` | TASK-0002 integration result, then `dev` | not-created | not-created | proposed; resolve baseline before readiness |
| `third_party/ORB-SLAM3` | TASK-0002 integration result, then pinned submodule | not-created | not-created | include only if diagnosis locates the defect in vendor code |

## Plan

`.agent-workspace/plans/TASK-0003-task-0002-m5-diagnose-ds-stereo-zero-map-points.md`; current milestone M1.

## Documentation and ADR traceability

- Changed path: `.agent-workspace/evidence/TASK-0003-task-0002-m5-zero-map-points-diagnostic.md`
- Reason and supporting evidence: preserves the originating TASK-0002 M5
  reproduction and staged diagnostic while TASK-0003 remains open.

## Current verified state

TASK-0002 M5 replay reached stereo initialization but produced
`New Map created with 0 points`. Fewer than 15 reference-keyframe matches,
tracking failure, and active-map reset followed. The first failing pipeline
stage is unknown.

## Validation

- Current evidence is user-reported runtime output captured in the linked
  evidence record.
- No TASK-0003 diagnostic or fix validation has run.

## Next action

Discuss and approve the TASK-0003 execution contract and M1 diagnostic plan
before creating any child branches or worktrees.

## Closure

| Repository | Source branch | Target branch | Integration commit | Post-merge validation |
| --- | --- | --- | --- | --- |
| `.` | not merged | not resolved | not merged | not run |
| `third_party/ORB-SLAM3` | not merged | not resolved | not merged | not run |

- Deviations from plan: none.
