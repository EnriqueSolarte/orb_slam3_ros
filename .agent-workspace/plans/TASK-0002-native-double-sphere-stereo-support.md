# TASK-0002 plan — Native Kalibr Double Sphere stereo support

Record schema: 2
Task: TASK-0002
Status: ready
Owner: Codex
Dependencies: writable ORB-SLAM3 submodule before M2; `camera_dataset_replay` is input-only
Plan revision: 2
Current milestone: M1

The task is the durable goal and integration contract. This plan is the permanent evolving execution strategy.

## Milestone states

| State | Meaning |
| --- | --- |
| `proposed` | Recorded discovery with no execution authority. |
| `pending` | Approved future work with incomplete prerequisites. |
| `ready-for-approval` | Defined next slice awaiting approval. |
| `in-progress` | Explicitly approved slice currently executing. |
| `blocked` | Approved work stopped by a recorded condition. |
| `completed` | Completion condition met with validation evidence. |
| `deferred` | Valid work intentionally postponed. |
| `superseded` | Work replaced by another milestone or decision. |

## Milestone index

| ID | Milestone | State | Revision | Depends on | Last change |
| --- | --- | --- | --- | --- | --- |
| M1 | Configuration contract and Kalibr converter | `ready-for-approval` | 1 | none | Defined 2026-07-30; v2 mapping 2026-07-31. |
| M2 | Double Sphere mathematical model | `pending` | 1 | M1 | Defined 2026-07-30; v2 mapping 2026-07-31. |
| M3 | Native ORB-SLAM3 stereo integration | `pending` | 1 | M2 | Defined 2026-07-30; v2 mapping 2026-07-31. |
| M4 | ROS metadata and topic integration | `pending` | 1 | M3 | Defined 2026-07-30; v2 mapping 2026-07-31. |
| M5 | Raw dataset evaluation | `pending` | 1 | M3, M4 | Defined 2026-07-30; v2 mapping 2026-07-31. |

## M1 — Configuration contract and Kalibr converter

State: `ready-for-approval`
Revision: 1
Depends on: none

### Deliverable

A deterministic package-local converter reads the selected Kalibr camchain and writes an ORB-SLAM3 vendor-style DS stereo YAML. It preserves `[xi, alpha, fx, fy, cx, cy]`, chooses `cam0` / `cam1`, and inverts Kalibr `T_c1_c0` into `Stereo.T_c1_c2`.

### Scope

`tools/kalibr_to_orbslam_ds.py`, converter tests, and a generated/example configuration under `config/stereo/`. Do not edit the ORB-SLAM3 submodule or ROS tracking node.

### Validation

- Converter tests using `multi-cam/_0-camchain.yaml`.
- Explicit transform-direction test.
- Generated YAML loadability through OpenCV `FileStorage`.

### Completion condition

The generated YAML precisely represents the selected DS stereo calibration in the vendor layout without changing the ORB-SLAM3 submodule or ROS node.

### Decisions and risks

Architecture and this slice were defined on 2026-07-30, but implementation has not been approved. Kalibr is the equation reference, not a runtime dependency.

## M2 — Double Sphere mathematical model

State: `pending`
Revision: 1
Depends on: M1

### Deliverable

`DoubleSphere.h/.cpp` implements ORB-SLAM3's `GeometricCamera` contract using the Kalibr DS equations for projection, unprojection, validity, Jacobian, reprojection, and ray operations.

### Scope

The pinned `third_party/ORB-SLAM3` camera-model headers/sources and focused native numerical tests.

### Validation

- Kalibr-derived fixed references.
- Projection/unprojection round trips and valid-domain edge tests.

### Completion condition

The model is mathematically compatible with Kalibr without linking Kalibr.

### Decisions and risks

A safely writable submodule with a recorded task branch/worktree is required before this milestone. The current submodule Git inspection is blocked by dubious-ownership protection.

## M3 — Native ORB-SLAM3 stereo integration

State: `pending`
Revision: 1
Depends on: M2

### Deliverable

Vendor settings parsing constructs DS cameras; frame and stereo paths use generic camera APIs rather than model-specific casts; full-image DS matching, ray triangulation, and Atlas serialization are supported.

### Scope

`Settings.cc`, `Frame.cc`, `Atlas.h`, and related core tests/configuration.

### Validation

- Vendor-core build and ROS package build.
- Generated DS settings load and model/configuration tests.

### Completion condition

ORB-SLAM3 can construct and use two DS cameras without approximation or unsafe casts.

### Decisions and risks

Full-field-of-view matching and ray triangulation must not silently introduce a rectangular-overlap restriction.

## M4 — ROS metadata and topic integration

State: `pending`
Revision: 1
Depends on: M3

### Deliverable

The stereo wrapper takes image and CameraInfo topic parameters and validates both incoming CameraInfo streams once against YAML dimensions and `fx/fy/cx/cy` before tracking raw images.

### Scope

`src/stereo/`, wrapper tests where feasible, and launch/documentation assets.

### Validation

- Matching and incompatible metadata paths.
- Replay smoke test.

### Completion condition

Live ROS streams are bound to explicit YAML calibration without using CameraInfo as a DS-calibration replacement.

### Decisions and risks

CameraInfo cannot authoritatively carry DS `xi` and `alpha`; raw images remain unrectified.

## M5 — Raw dataset evaluation

State: `pending`
Revision: 1
Depends on: M3, M4

### Deliverable

Replay raw synchronized `cam_2` / `cam_3` images, run DS stereo with `do_rectify=false`, and record tracking evidence.

### Scope

The selected `multi-cam/_0` dataset pair and recorded evaluation evidence.

### Validation

- Clean build.
- Replay timestamps and calibration check.
- Feature-match, triangulation, and tracking runtime evidence.

### Completion condition

The evaluation result is documented honestly, including a failed initialization if that is what the evidence shows.

### Decisions and risks

The evaluation depends on M3 and M4 and does not authorize modifications to `camera_dataset_replay`.

## Plan change log

| Date | Milestone | Change | Reason | Approval |
| --- | --- | --- | --- | --- |
| 2026-07-30 | Plan | Revision 1 created | Architecture and milestones defined | approved |
| 2026-07-31 | Plan | Revision 2, schema-2 migration | Preserve milestones while adding permanent IDs, revisions, dependencies, and indexes | approved by user migration request |
