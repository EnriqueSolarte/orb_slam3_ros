# TASK-0002 plan — Native Kalibr Double Sphere stereo support

Record schema: 2
Task: TASK-0002
Status: ready
Owner: Codex
Dependencies: writable ORB-SLAM3 submodule before M2; `camera_dataset_replay` is input-only
Plan revision: 3
Current milestone: M2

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
| M1 | Configuration contract and Kalibr converter | `completed` | 2 | none | Converter and validation completed 2026-07-31. |
| M2 | Double Sphere mathematical model | `pending` | 1 | M1 | Defined 2026-07-30; v2 mapping 2026-07-31. |
| M3 | Native ORB-SLAM3 stereo integration | `pending` | 1 | M2 | Defined 2026-07-30; v2 mapping 2026-07-31. |
| M4 | ROS metadata and topic integration | `pending` | 1 | M3 | Defined 2026-07-30; v2 mapping 2026-07-31. |
| M5 | Raw dataset evaluation | `pending` | 2 | M3, M4 | Generalized to a selected DS/fisheye pair 2026-07-31. |

## M1 — Configuration contract and Kalibr converter

State: `completed`
Revision: 2
Depends on: none

### Deliverable

A deterministic package-local converter reads a Kalibr camchain and writes an ORB-SLAM3 vendor-style DS stereo YAML for a selected ordered pair of fisheye/DS cameras. It preserves `[xi, alpha, fx, fy, cx, cy]` and derives `Stereo.T_c1_c2` (right-to-left) by correctly inverting and, where necessary, composing Kalibr transforms.

### Scope

`tools/kalibr_to_orbslam_ds.py`, converter tests, and a generated/example configuration under `config/stereo/`. Do not edit the ORB-SLAM3 submodule or ROS tracking node.

### Validation

- Converter tests using `multi-cam/_0-camchain.yaml`, including selected-pair coverage.
- Explicit transform-direction test.
- Generated YAML loadability through OpenCV `FileStorage`.

### Completion condition

The generated YAML precisely represents the selected DS/fisheye stereo-pair calibration in the vendor layout without changing the ORB-SLAM3 submodule or ROS node.

### Decisions and risks

Kalibr is the equation reference, not a runtime dependency. Completed on
2026-07-31: three focused unit tests passed; a `cam0`/`cam2` real-camchain
conversion produced an OpenCV-FileStorage-loadable YAML with the expected DS
fields and 4x4 transform.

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
Revision: 2
Depends on: M3, M4

### Deliverable

Replay raw synchronized images from a selected fisheye/DS camera pair, run DS stereo with `do_rectify=false`, and record tracking evidence.

### Scope

A selected synchronized fisheye/DS pair from the supplied replay data, or an equivalent recorded input, and recorded evaluation evidence.

### Validation

- Clean build.
- Selected-pair timestamp synchronization and calibration check.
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
| 2026-07-31 | M1, M5 | Generalized selected camera pair; revisions 2 | DS/fisheye stereo must support arbitrary calibrated pairs rather than a fixed `cam_2`/`cam_3` input | approved by user |
| 2026-07-31 | M1 | State changed to `in-progress` | User approved execution; package task branch created from `0f7a9b2` | approved by user |
| 2026-07-31 | M1 | State changed to `completed` | Converter tests, real camchain conversion, and OpenCV FileStorage validation passed | verified |
