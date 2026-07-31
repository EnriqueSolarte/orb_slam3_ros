# TASK-0002 — Native Kalibr Double Sphere stereo support

Status: ready
Owner: Codex
Parallel-safe: no
Parallel approval: not-required
Plan source: `.agent-workspace/plans/TASK-0002-native-double-sphere-stereo-support.md`
Last verified commit: `f52662c`

Architecture and milestones were approved on 2026-07-30. No implementation
slice is approved yet.

## Objective

Add native full-field-of-view Double Sphere (DS) support to the vendored
ORB-SLAM3 C++ core for stereo operation. Use Kalibr's `ds-none` calibration as
the mathematical reference and run raw, unrectified `cam_2` and `cam_3` images
from the selected multi-camera recording.

## Authority, source-of-truth, and architecture decisions

This task record is the authoritative contract, decision ledger, and evidence
log for TASK-0002. The detailed schedule and per-milestone state belong in the
linked plan. As implementation proceeds, this record must capture approved
architecture changes, class/module connections, submodule changes, validation
evidence, and their authority; it must not present unapproved design ideas as
settled facts.

| Subject | Authority / source of truth | Confirmed rule |
| --- | --- | --- |
| Product scope | User approval on 2026-07-30 | Native, raw, full-FOV DS stereo only; no rectification or monocular DS. |
| DS mathematics | Kalibr `DoubleSphereProjection` source | Kalibr equations and parameter order define compatible geometry. |
| Calibration import | Kalibr camchain | The converter reads its intrinsics and transform chain. |
| Runtime calibration | Generated ORB-SLAM3 settings YAML | The YAML is authoritative and reproducible. |
| Live ROS metadata | `CameraInfo` | Validate shared fields only; never infer `xi` / `alpha`. |
| Core geometry implementation | `third_party/ORB-SLAM3` | DS model and SLAM geometry live in the vendor C++ core. |
| Package integration | `orb_slam3_ros` | Kalibr conversion, topic parameters, and CameraInfo validation live here. |
| Execution state | Task-specific plan | Milestone state, revisions, approval gates, and replacements are recorded there. |

### Confirmed current architecture

- DS geometry—projection, unprojection, projection Jacobian, reprojection
  checks, and ray triangulation—belongs in ORB-SLAM3's C++ camera-model layer,
  not in the ROS wrapper.
- The implementation will add a native `DoubleSphere` model beside the vendor
  `Pinhole` and `KannalaBrandt8` models. Kalibr's
  `DoubleSphereProjection` is the equation and behavior reference; Kalibr is
  not a runtime/link dependency of ORB-SLAM3.
- The system supports DS stereo only. Native DS monocular operation, including
  a bearing-vector two-view initializer, is out of scope.
- Images remain raw and unrectified. No virtual pinhole projection or
  field-of-view-reducing preprocessing is permitted.
- The ORB-SLAM3 settings file is the complete, reproducible calibration
  authority. It follows the vendor `File.version: "1.0"` stereo convention and
  will define `Camera.type: "DoubleSphere"`, `Camera1.xi`,
  `Camera1.alpha`, `Camera1.fx`, `Camera1.fy`, `Camera1.cx`, `Camera1.cy`,
  the analogous `Camera2.*` fields, `Stereo.T_c1_c2`, image dimensions, and
  ordinary ORB-SLAM3 settings.
- ROS `CameraInfo` is a startup validation source only. It verifies image
  dimensions and the shared `fx`, `fy`, `cx`, and `cy` fields; it cannot
  authoritatively transport DS `xi` and `alpha` and must not overload its
  distortion vector for that purpose.
- A converter will parse a Kalibr camchain and write the vendor-style
  ORB-SLAM3 DS settings YAML. It belongs in this ROS package—for example
  `tools/kalibr_to_orbslam_ds.py`—rather than inside the reusable vendor
  ORB-SLAM3 core.
- The initial evaluation pair is Kalibr `cam0` (`/cam_2/image_raw`) and
  `cam1` (`/cam_3/image_raw`) from
  `/media/v1-data/multi-cam-rig-system/2026-07-29/multi-cam/_0`. Their
  timestamps are aligned. Kalibr's `cam1.T_cn_cnm1` maps `cam_2` into
  `cam_3`; conversion must invert it to produce ORB-SLAM3's
  `Stereo.T_c1_c2` (right-to-left, `cam_3` into `cam_2`).

## Scope

In scope:

- Native DS C++ camera-model implementation in `third_party/ORB-SLAM3/`.
- Vendor-style DS settings parsing and a generated settings file.
- Removal of camera-type-specific casts where they prevent generic DS use.
- DS stereo ray matching and triangulation over the full sensor image.
- Map/Atlas support for the additional camera model.
- A Kalibr-camchain conversion tool in `src/orb_slam3_ros/tools/`.
- Parameterized ROS stereo image and CameraInfo integration, with
  startup-time calibration validation.
- Raw DS stereo evaluation with the supplied replay dataset.

Out of scope:

- Image rectification or a virtual pinhole approximation.
- Monocular or visual-inertial DS support.
- Use of `CameraInfo` as a replacement for the DS settings YAML.
- Changing Kalibr, its output files, or the dataset.
- Using all three cameras in one ORB-SLAM3 instance.

## Acceptance criteria

- [ ] A `DoubleSphere` model implements the complete ORB-SLAM3
  `GeometricCamera` contract using Kalibr-compatible `[xi, alpha, fx, fy, cx,
  cy]` parameters.
- [ ] Fixed projection/unprojection and round-trip tests agree with reference
  values derived from Kalibr's DS equations.
- [ ] A vendor-style `File.version: "1.0"` stereo YAML selects the DS model
  and represents both cameras and their extrinsic transform.
- [ ] The Kalibr converter generates that YAML deterministically and inverts
  the camera-pair transform correctly.
- [ ] Full-width, raw-image DS stereo feature matching and ray triangulation
  make no unsafe `Pinhole` or `KannalaBrandt8` casts.
- [ ] The ROS node accepts parameterized stereo image and CameraInfo topics,
  validates compatible live metadata against YAML once before tracking, and
  does not rectify images.
- [ ] Raw `cam_2`/`cam_3` replay runs with matching timestamps and produces
  recorded DS stereo tracking evidence.

## Affected areas and conflict assessment

| Area | Intended change | Rationale |
| --- | --- | --- |
| `third_party/ORB-SLAM3/include/CameraModels/` and `src/CameraModels/` | Add DS model | Geometry must be native to SLAM. |
| `third_party/ORB-SLAM3/src/Settings.cc` | Parse `DoubleSphere` in the current vendor config schema | Align with current vendor camera-model configuration. |
| `third_party/ORB-SLAM3/src/Frame.cc` | Remove DS-blocking static casts and use generic camera operations | Allow native DS projection and ray triangulation. |
| `third_party/ORB-SLAM3/include/Atlas.h` | Register DS serialization type | Preserve DS models in saved maps. |
| `tools/kalibr_to_orbslam_ds.py` | Convert camchain to ORB-SLAM3 YAML | Keep calibration import at package-integration level. |
| `src/stereo/` | Parameterize topics and validate CameraInfo | Bind reproducible YAML calibration to live ROS data. |
| `config/stereo/` | Store generated/example DS settings | Make the evaluated setup explicit and repeatable. |

## Repository scope

| Repository | Target branch | Task branch | Worktree | Baseline / validation |
| --- | --- | --- | --- | --- |
| `.` | `dev` | not created | package root | `f52662c`; clean at task creation. |
| `third_party/ORB-SLAM3` | pinned submodule | unresolved | shared nested worktree | Pinned by parent at `d7d179e`; Git inspection is currently blocked by Git's dubious-ownership protection. |

## Dependencies, risks, and conflict assessment

- The parent package explicitly permits submodule source changes only when the
  task includes them; this task does include them. The submodule's branch and
  ownership must be resolved before Milestone 2.
- `camera_dataset_replay` has an independent active task and is read-only input
  here. No parallel modification is authorized.
- This task is not parallel-safe: core camera abstractions, frame behavior,
  serialized maps, configuration format, and ROS integration are coupled.
- The DS stereo overlap/matching representation must be validated carefully;
  a rectangular overlap shortcut must not silently discard the desired FOV.
- Monocular DS initialization is intentionally deferred rather than
  approximated with a pinhole conversion.

## Plan provenance

Index: `.agent-workspace/PLANS.md`.

Detailed plan: `.agent-workspace/plans/TASK-0002-native-double-sphere-stereo-support.md`.

Current milestone: Milestone 1 — Configuration contract and Kalibr converter.

- State: `ready-for-approval`; its implementation has not been approved.
- Deliverable: a deterministic package-local converter that reads the selected
  Kalibr camchain and writes vendor-style DS stereo YAML, preserving DS
  intrinsics and inverting `T_c1_c0` into `Stereo.T_c1_c2`.
- Validation: converter tests using `multi-cam/_0-camchain.yaml`, an explicit
  transform-direction test, and generated-YAML loading through OpenCV
  `FileStorage`.
- Completion condition: the generated YAML precisely represents the selected
  DS stereo calibration without editing the ORB-SLAM3 submodule or ROS node.

Future milestones are authoritative only in the detailed plan. After an
approved milestone completes, update this section with its verified result and
the newly current milestone; do not copy the whole schedule into this file.

## Documentation and ADR traceability

- Changed path: `.agent-workspace/PLANS.md`
  Reason and supporting evidence: user-approved cleanup on 2026-07-30 keeps
  this file as the active-plan index required by the workspace contract. The
  completed TASK-0001 history remains unchanged in `archive/`; no evidence was
  deleted or moved.
- Changed path: `.agent-workspace/plans/TASK-0002-native-double-sphere-stereo-support.md`
  Reason and supporting evidence: user-approved plan-state labels distinguish
  pending work, a submitted approval request, active work, verified completion,
  revisions, and superseded work without duplicating the task contract.
- Changed path: `.agent-workspace/tasks/TASK-0002-native-double-sphere-stereo-support.md`
  Reason and supporting evidence: user-approved separation makes this record
  the authority, architecture, and evidence ledger rather than a duplicate
  execution plan.
- ADR candidate: native full-FOV DS geometry, YAML-authoritative calibration,
  CameraInfo validation-only semantics, and no rectification are architectural
  decisions. Create the ADR only in the approved documentation slice.
- This task record is the requested initial agreement record. It records user
  decisions and local inspection evidence; it is not runtime validation.

## Current verified state

- The selected `multi-cam/_0-camchain.yaml` declares three `ds` cameras. The
  first two publish `/cam_2/image_raw` and `/cam_3/image_raw`, have 1920x1200
  images, and their 137 JPEG timestamps match exactly.
- Kalibr encodes DS intrinsics as `[xi, alpha, fx, fy, cx, cy]` and its
  `cam1.T_cn_cnm1` maps the preceding camera coordinates into the current
  camera coordinates.
- The vendor ORB-SLAM3 configuration convention uses `File.version: "1.0"`,
  `Camera.type`, `Camera1.*`, `Camera2.*`, and `Stereo.T_c1_c2`.
- Existing ORB-SLAM3 supports only `PinHole` and `KannalaBrandt8`; its stereo
  frame path has explicit `KannalaBrandt8` casts, so a YAML-only DS addition
  cannot work.
- Existing ROS stereo subscriptions are hard-coded and the wrappers do not
  consume `CameraInfo`.
- No implementation files, converter, generated YAML, branch, or map have
  been created or changed by TASK-0002.
- `.agent-workspace/PLANS.md` now indexes active plans only; its completed
  TASK-0001 milestones were removed from the index after confirming the full
  archived task record remains in place.
- TASK-0002 is `ready`, not `in-progress`: its architecture is approved but no
  implementation milestone has been approved. Milestone 1 is submitted for
  implementation approval in the detailed plan.

## Validation

No TASK-0002 implementation validation has run. The facts above come from
read-only inspection of the local source, Kalibr checkout, and dataset.

## Next action

Obtain explicit approval for Milestone 1 only: define and implement the
Kalibr-camchain-to-vendor-style DS settings converter and its tests, without
editing the ORB-SLAM3 submodule or ROS tracking node.

## Closure

| Repository | Source branch | Target branch | Integration commit | Post-merge validation |
| --- | --- | --- | --- | --- |
| `.` | not merged | `dev` | not merged | not run |
| `third_party/ORB-SLAM3` | not merged | pinned submodule | not merged | not run |

- Deviations from plan: none.
