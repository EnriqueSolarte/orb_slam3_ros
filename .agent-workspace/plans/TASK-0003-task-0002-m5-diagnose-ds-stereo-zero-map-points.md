# TASK-0003 plan — Diagnose TASK-0002 M5 DS stereo zero-map-point failure

Record schema: 2
Task: TASK-0003
Status: in-progress
Owner: Codex
Dependencies: TASK-0002 M5 reproduction evidence; TASK-0002 is blocked on this task
Plan revision: 2
Current milestone: M1

The task is the durable diagnostic/fix contract. This plan is the evolving
execution strategy. No milestone has execution authority yet.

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
| M1 | Reproduce and measure the pipeline | `in-progress` | 2 | none | Full-image DS diagnostic experiment approved 2026-08-04 |
| M2 | Determine root cause and approve correction | `proposed` | 1 | M1 | Created 2026-08-04 |
| M3 | Implement focused fix and regression test | `proposed` | 1 | M2 | Created 2026-08-04 |
| M4 | Validate live replay and hand back to TASK-0002 M5 | `proposed` | 1 | M3 | Created 2026-08-04 |

## M1 — Reproduce and measure the pipeline

State: `in-progress`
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

The user approved changing only the DS overlap classification to the complete
image as a diagnostic experiment. Do not change thresholds or calibration.

## M2 — Determine root cause and approve correction

State: `proposed`
Revision: 1
Depends on: M1

### Deliverable

An evidence-backed root-cause explanation and minimal correction proposal.

### Scope

Only the first verified failing boundary and directly necessary code/tests.

### Validation

- Map the proposal to M1 evidence and existing DS behavior.

### Completion condition

The correction scope and validation are explicit and approved.

### Decisions and risks

Do not conflate absent viewer overlays with zero extracted keypoints.

## M3 — Implement focused fix and regression test

State: `proposed`
Revision: 1
Depends on: M2

### Deliverable

The approved minimal fix with a regression test.

### Scope

Only repositories and paths confirmed during M2.

### Validation

- Focused regression test.
- Existing Double Sphere CTests.
- Relevant package build/tests.

### Completion condition

The verified defect is corrected without regressing existing DS geometry.

### Decisions and risks

Separate branches/worktrees are mandatory before execution.

## M4 — Validate live replay and hand back to TASK-0002 M5

State: `proposed`
Revision: 1
Depends on: M3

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

## Plan change log

| Date | Milestone | Change | Reason | Approval |
| --- | --- | --- | --- | --- |
| 2026-08-04 | Plan, M1-M4 | Proposed | TASK-0002 M5 produced zero map points | approved for tracking; execution pending |
| 2026-08-04 | M1 | Started | User approved TASK-0003 contract and M1; separate package and vendor branches/worktree recorded | approved |
| 2026-08-04 | M1 | Revision 2: full-image range experiment | Confirm the empty stereo range while counting each boundary | approved by user |
