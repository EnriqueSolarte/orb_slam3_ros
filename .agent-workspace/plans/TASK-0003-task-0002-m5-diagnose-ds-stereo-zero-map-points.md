# TASK-0003 plan — Diagnose TASK-0002 M5 DS stereo zero-map-point failure

Record schema: 2
Task: TASK-0003
Status: in-progress
Owner: Codex
Dependencies: TASK-0002 M5 reproduction evidence; TASK-0002 is blocked on this task
Plan revision: 3
Current milestone: M5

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
| M1 | Reproduce and measure the pipeline | `completed` | 2 | none | Empty range confirmed; 84-point map initialized |
| M5 | Isolate second-frame heap corruption | `in-progress` | 1 | M1 | Approved after M1 exposed allocator abort |
| M2 | Determine root cause and approve correction | `proposed` | 2 | M5 | Gated on memory-safety diagnosis |
| M3 | Implement focused fix and regression test | `proposed` | 1 | M2 | Created 2026-08-04 |
| M4 | Validate live replay and hand back to TASK-0002 M5 | `proposed` | 1 | M3 | Created 2026-08-04 |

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

State: `in-progress`
Revision: 1
Depends on: M1

### Deliverable

An instrumentation-backed report locating the original invalid memory access that manifests as `double free or corruption (out)` after the second DS pair.

### Scope

AddressSanitizer reproduction and only the narrow diagnostics needed to distinguish stereo index misuse, object lifetime, and tracking/map/viewer concurrency. No production correction belongs in M5.

### Validation

- Build the TASK-0003 vendor library and ROS stereo executable with AddressSanitizer.
- Replay the supplied pair until the first sanitizer finding.
- Compare viewer-enabled and viewer-disabled execution if the first trace leaves thread ownership ambiguous.

### Completion condition

Identify the first invalid operation, owning code path, affected object or index, and actionable stack trace; define the minimal correction boundary for M2.

### Decisions and risks

Approved by the user on 2026-08-04. Per protocol this uses the next unused ID M5 rather than inserting M1.1. Sanitizer timing can alter thread scheduling, so viewer comparison may be required.

## M2 — Determine root cause and approve correction

State: `proposed`
Revision: 2
Depends on: M5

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

Use the recorded task branches in the canonical checkouts; execute sequentially.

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
| 2026-08-04 | M1, M5, M2 | Closed M1; added M5 and revised M2 dependency | Full-image matching restored 84 map points but exposed second-frame heap corruption | approved by user |
