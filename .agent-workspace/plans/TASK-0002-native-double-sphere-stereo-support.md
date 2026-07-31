# TASK-0002 plan — Native Kalibr Double Sphere stereo support

## Goal

Process raw, full-field-of-view Kalibr Double Sphere stereo images in
ORB-SLAM3 without rectification or a virtual-pinhole approximation.

## Constraints

- Support only DS stereo for this task; DS monocular and visual-inertial modes
  are excluded.
- Follow the vendor `File.version: "1.0"` configuration layout.
- Keep Kalibr as the equation/reference implementation, not an ORB-SLAM3
  runtime dependency.
- The settings YAML is calibration authority. CameraInfo only validates the
  fields it can represent.
- The first runtime pair is `/cam_2/image_raw` and `/cam_3/image_raw` from
  `multi-cam/_0`; raw images remain unrectified.

## Milestone states

| State | Meaning | Required record |
| --- | --- | --- |
| `pending` | Valid future work whose prerequisites are not complete. | Dependency or prerequisite. |
| `ready-for-approval` | The next slice is defined and submitted for explicit implementation approval. | Proposed scope, validation, and approval request. |
| `in-progress` | The user approved this slice and its implementation is underway. | Approval date and current verified evidence. |
| `completed` | The slice met its completion condition with recorded validation. | Result and validation evidence. |
| `revised` | The milestone remains useful but its agreed scope, order, or validation changed. | Dated reason and the replacement text. |
| `superseded` | The milestone is no longer to be executed. | Dated reason and replacement milestone or decision. |

Only one milestone may be `in-progress`. “Submitted” is represented as
`ready-for-approval`, because approval—not submission—is the gate that permits
implementation.

| Milestone | State | Last state decision | Prerequisite / blocker |
| --- | --- | --- | --- |
| 1 — Configuration contract and Kalibr converter | `ready-for-approval` | Architecture and slice defined, 2026-07-30 | Explicit implementation approval. |
| 2 — Double Sphere mathematical model | `pending` | Initial plan, 2026-07-30 | Milestone 1 configuration contract and safe submodule branch/worktree. |
| 3 — Native ORB-SLAM3 stereo integration | `pending` | Initial plan, 2026-07-30 | Milestone 2 model and safe submodule branch/worktree. |
| 4 — ROS metadata and topic integration | `pending` | Initial plan, 2026-07-30 | Milestone 3 native DS stereo path. |
| 5 — Raw dataset evaluation | `pending` | Initial plan, 2026-07-30 | Milestones 3 and 4. |

## Milestone 1 — Configuration contract and Kalibr converter

Status: `ready-for-approval` — submitted for explicit implementation approval
on 2026-07-30; no implementation has started.

### Deliverable

A deterministic package-local converter reads the selected Kalibr camchain and
writes an ORB-SLAM3 vendor-style DS stereo YAML. It preserves `[xi, alpha, fx,
fy, cx, cy]`, chooses `cam0` / `cam1`, and inverts Kalibr `T_c1_c0` into
`Stereo.T_c1_c2`.

### Affected areas

`tools/kalibr_to_orbslam_ds.py`, converter tests, and a generated/example
configuration under `config/stereo/`.

### Validation

Converter tests using `multi-cam/_0-camchain.yaml`; explicit transform-direction
test; generated YAML loadability through OpenCV `FileStorage`.

### Completion condition

The generated YAML contains precise DS and stereo values in the vendor config
layout, without editing the ORB-SLAM3 submodule or ROS tracking node.

## Milestone 2 — Double Sphere mathematical model

Status: `pending`.

### Deliverable

`DoubleSphere.h/.cpp` implements ORB-SLAM3's `GeometricCamera` contract using
the Kalibr DS equations for projection, unprojection, validity, Jacobian,
reprojection, and ray operations.

### Affected areas

The pinned `third_party/ORB-SLAM3` camera-model headers/sources and focused
native numerical tests.

### Validation

Kalibr-derived fixed references, projection/unprojection round trips, and
valid-domain edge tests.

### Completion condition

The model is mathematically compatible with Kalibr without linking Kalibr.

## Milestone 3 — Native ORB-SLAM3 stereo integration

Status: `pending`.

### Deliverable

Vendor settings parsing constructs DS cameras; frame and stereo paths use
generic camera APIs rather than model-specific casts; full-image DS matching,
ray triangulation, and Atlas serialization are supported.

### Affected areas

`Settings.cc`, `Frame.cc`, `Atlas.h`, and related core tests/configuration.

### Validation

Vendor-core build, ROS package build, generated DS settings load, and model /
configuration tests.

### Completion condition

ORB-SLAM3 can construct and use two DS cameras without approximation or unsafe
casts.

## Milestone 4 — ROS metadata and topic integration

Status: `pending`.

### Deliverable

The stereo wrapper takes image and CameraInfo topic parameters and validates
both incoming CameraInfo streams once against selected YAML dimensions and
`fx/fy/cx/cy`, before tracking raw images.

### Affected areas

`src/stereo/`, wrapper tests where feasible, and launch/documentation assets.

### Validation

Matching and incompatible metadata paths, plus a replay smoke test.

### Completion condition

Live ROS streams are bound to their explicit YAML calibration without using
CameraInfo as a DS-calibration replacement.

## Milestone 5 — Raw dataset evaluation

Status: `pending`.

### Deliverable

Replay raw synchronized `cam_2` / `cam_3` images, run DS stereo with
`do_rectify=false`, and record tracking evidence.

### Validation

Clean build; replay timestamps and calibration check; feature-match,
triangulation, and tracking runtime evidence.

### Completion condition

The evaluation result is documented honestly, including a failed
initialization if that is what the evidence shows.
