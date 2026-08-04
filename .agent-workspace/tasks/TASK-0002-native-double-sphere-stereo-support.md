# TASK-0002 — Native Kalibr Double Sphere stereo support

Record schema: 2
Status: ready-to-merge
Owner: Codex
Parallel-safe: no
Parallel approval: not-required
Plan source: `.agent-workspace/plans/TASK-0002-native-double-sphere-stereo-support.md`
Current milestone: M6
Last verified commit: `ec804fa`; vendor `5ebad2f`; validated settings pending closeout commit
Definition approval: approved 2026-07-30

M5 runtime evidence must be produced inside the active `orb-slam3-ros-dev`
Docker container; host-side topic publication is allowed through host
networking, but host-only checks do not complete the evaluation.

Architecture and milestones were approved on 2026-07-30. The user approved
Milestone 1 execution on 2026-07-31.

## Objective

Add native full-field-of-view Double Sphere (DS) support to the vendored
ORB-SLAM3 C++ core for stereo operation. Use Kalibr's `ds-none` calibration as
the mathematical reference and run raw, unrectified images from an arbitrary
calibrated stereo pair of fisheye/DS cameras.

## Authority, source-of-truth, and architecture decisions

This task record is the authoritative contract, decision ledger, and evidence
log for TASK-0002. The detailed schedule and per-milestone state belong in the
linked plan. As implementation proceeds, this record must capture approved
architecture changes, class/module connections, submodule changes, validation
evidence, and their authority; it must not present unapproved design ideas as
settled facts.

| Subject | Authority / source of truth | Confirmed rule |
| --- | --- | --- |
| Product scope | User approval on 2026-07-31 | Native, raw, full-FOV DS stereo for an arbitrary calibrated fisheye/DS camera pair; no rectification or monocular DS. |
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
- A run selects an ordered left/right pair from the available calibrated
  fisheye/DS cameras. The converter derives `Stereo.T_c1_c2` as the transform
  from the selected right camera into the selected left camera; it must account
  for Kalibr camchain transform direction and composition.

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
- Raw DS stereo evaluation using a selected synchronized fisheye/DS camera
  pair from the supplied replay data or an equivalent recorded input.

Out of scope:

- Image rectification or a virtual pinhole approximation.
- Monocular or visual-inertial DS support.
- Use of `CameraInfo` as a replacement for the DS settings YAML.
- Changing Kalibr, its output files, or the dataset.
- Using all three cameras in one ORB-SLAM3 instance.

## Acceptance criteria

- [x] A `DoubleSphere` model implements every ORB-SLAM3 `GeometricCamera`
  operation required for DS stereo using Kalibr-compatible `[xi, alpha, fx, fy,
  cx, cy]` parameters. `ReconstructWithTwoViews` is intentionally unsupported:
  M3 must reject a DS monocular configuration before tracking starts.
- [x] Fixed projection/unprojection and round-trip tests agree with reference
  values derived from Kalibr's DS equations.
- [x] A vendor-style `File.version: "1.0"` stereo YAML selects the DS model
  and represents both cameras and their extrinsic transform.
- [x] The Kalibr converter generates that YAML deterministically and inverts
  the camera-pair transform correctly.
- [x] Full-width, raw-image DS stereo feature matching and ray triangulation
  make no unsafe `Pinhole` or `KannalaBrandt8` casts.
- [x] The ROS node accepts parameterized stereo image and CameraInfo topics,
  validates compatible live metadata against YAML once before tracking, and
  does not rectify images.
- [x] Raw replay of a selected synchronized fisheye/DS camera pair produces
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
| `.` | `dev` | `task/TASK-0002-native-double-sphere-stereo-support` | `/workspace/orbslam3_ros_ws/src/orb_slam3_ros` | Created from `0f7a9b2`; ready-to-merge at `e53cd1d` plus closeout records. |
| `third_party/ORB-SLAM3` | `master` at pinned `d7d179e` | `task/TASK-0002-native-double-sphere-stereo-support` | `/workspace/orbslam3_ros_ws/src/orb_slam3_ros/third_party/ORB-SLAM3` | Ready-to-merge at integrated vendor commit `5ebad2f`; 6/6 CTests passed. |

## Dependencies, risks, and conflict assessment

- The parent package explicitly permits submodule source changes only when the
  task includes them; this task does include them. Its dedicated branch was
  created from the pinned commit before Milestone 2.
- `camera_dataset_replay` has an independent active task and is read-only input
  here. No parallel modification is authorized.
- This task is not parallel-safe: core camera abstractions, frame behavior,
  serialized maps, configuration format, and ROS integration are coupled.
- The DS stereo overlap/matching representation must be validated carefully;
  a rectangular overlap shortcut must not silently discard the desired FOV.
- Monocular DS initialization is intentionally deferred rather than
  approximated with a pinhole conversion.

## Plan

`.agent-workspace/plans/TASK-0002-native-double-sphere-stereo-support.md`; current milestone `M6` (completed).
The plan is authoritative for milestone state, deliverables, validation,
dependencies, revisions, and change history.

## Documentation and ADR traceability

- Changed path: `.agent-workspace/archive/evidence/TASK-0003-task-0002-m5-zero-map-points-diagnostic.md`
  Reason and supporting evidence: preserves the 2026-08-04 M5 reproduction,
  separates observations from hypotheses, and defines the staged diagnostic
  needed to locate why stereo initialization creates zero map points.

- Changed path: `how-to-use-stereo-fish-eye-setting.md`
  Reason and supporting evidence: M5 user-requested runbook documents the
  current Docker-only DS stereo workflow, Kalibr-to-physical-topic mapping,
  CameraInfo validation contract, raw-image requirement, exact commands, and
  failure interpretation without changing calibration at runtime.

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
- Changed path: `.agent-workspace/active.md`
  Reason and supporting evidence: v2 migration on 2026-07-31 adds the protocol
  declaration and rebuilds this derived index from the authoritative task.
- Changed paths: `.agent-workspace/tasks/TASK-0002-native-double-sphere-stereo-support.md`,
  `.agent-workspace/plans/TASK-0002-native-double-sphere-stereo-support.md`, and
  `.agent-workspace/active.md`
  Reason and supporting evidence: user approved the generalized fisheye/DS-pair
  contract and Milestone 1 execution on 2026-07-31; the package task branch was
  created from `0f7a9b2` before implementation.
- Changed paths: `tools/kalibr_to_orbslam_ds.py`,
  `test/test_kalibr_to_orbslam_ds.py`, and
  `config/stereo/multi_cam_ds_cam0_cam2.yaml`
  Reason and supporting evidence: M1 adds the deterministic selected-pair
  Kalibr converter, focused transform and FileStorage tests, and an example
  generated from the selected multi-camera camchain on 2026-07-31.
- Changed path: `README.md`
  Reason and supporting evidence: user-requested TASK-0002 usage guidance
  documents the M1 converter CLI, ordered-pair transform semantics, generated
  example, and the fact that native DS tracking remains a later milestone.
- ADR candidate: native full-FOV DS geometry, YAML-authoritative calibration,
  CameraInfo validation-only semantics, and no rectification are architectural
  decisions. Create the ADR only in the approved documentation slice.
- This task record is the requested initial agreement record. It records user
  decisions and local inspection evidence; it is not runtime validation.

## Current verified state

- The selected `multi-cam/_0-camchain.yaml` is an example input: it declares
  three `ds` cameras; its first two publish `/cam_2/image_raw` and
  `/cam_3/image_raw`, have 1920x1200 images, and their 137 JPEG timestamps
  match exactly. This verifies one candidate pair but does not limit the task
  to that pair.
- Kalibr encodes DS intrinsics as `[xi, alpha, fx, fy, cx, cy]`; each
  `T_cn_cnm1` maps the preceding camera coordinates into the current camera
  coordinates, so a non-adjacent selected pair requires transform composition.
- The vendor ORB-SLAM3 configuration convention uses `File.version: "1.0"`,
  `Camera.type`, `Camera1.*`, `Camera2.*`, and `Stereo.T_c1_c2`.
- Existing ORB-SLAM3 supports only `PinHole` and `KannalaBrandt8`; its stereo
  frame path has explicit `KannalaBrandt8` casts, so a YAML-only DS addition
  cannot work.
- Existing ROS stereo subscriptions are hard-coded and the wrappers do not
  consume `CameraInfo`.
- M1 added the package-local converter, its focused tests, and a generated
  `cam0`/`cam2` example YAML. The package branch
  `task/TASK-0002-native-double-sphere-stereo-support` was created from
  `0f7a9b2` on 2026-07-31.
- M1 tests passed: `python3 -m unittest discover -s test -v` ran three tests
  covering selected non-adjacent pair composition, OpenCV FileStorage loading,
  and rejection of a non-DS camera. The converter generated
  `config/stereo/multi_cam_ds_cam0_cam2.yaml` from the supplied camchain, and
  an OpenCV FileStorage assertion verified its required DS fields and 4x4
  transform.
- M1 through M5 are completed. TASK-0003 is integrated and archived.
- M2 currently adds `DoubleSphere.h/.cpp` and the DS camera type to the vendor
  core. The in-container vendor build and focused native test passed on
  2026-07-31. The test verifies Kalibr-equation projection/unprojection and
  Jacobian checks, explicit invalid-projection NaNs, epipolar acceptance and
  rejection, known-point DS ray triangulation, and rejection of mismatched and
  zero-parallax pairs.
- The user approved the DS-stereo-only interpretation of the camera interface
  on 2026-07-31: `ReconstructWithTwoViews` remains a safe `false` fallback and
  M3 will instead emit an early, actionable configuration error for monocular
  DS use.
- M2 completed in vendor commit `42cc916` (`feat(M2): add native Double Sphere
  camera model`). Its exact committed state passed the registered
  `double_sphere_test` CTest target in `orb-slam3-ros-dev`; the committed diff
  also passed `git diff --check`.
- M3 completed in vendor commit `d6d9b18` (`feat(M3): integrate Double Sphere
  stereo settings`). The versioned YAML loader now constructs both DS cameras,
  correctly uses the DS `[xi, alpha, fx, fy, cx, cy]` order for scaling and
  focal values, registers DS with Atlas, and uses generic ray triangulation in
  Frame. DS uses full-image candidate matching because a KB rectangular overlap
  is not safe for an arbitrary fisheye pair; each candidate is still subject to
  DS geometric validation. Monocular and RGB-D DS settings fail early with an
  explicit message because DS two-view initialization is out of scope. Against
  the committed vendor state, all three `double_sphere` CTests, the real
  generated `cam0`/`cam2` settings load, and sourced `colcon build
  --packages-select orbslam3` passed. The build retained only existing
  deprecation and Docker mount clock-skew warnings.

- M4 completed in root commit `18b62ac` (`feat(M4): validate DS CameraInfo
  before tracking`). The wrapper, focused validator test, package build, and
  workspace validation passed as recorded in the plan.
- During M5 replay on 2026-08-04, ORB-SLAM3 reached stereo initialization but
  reported `New Map created with 0 points`, then fewer than 15 reference
  keyframe matches, tracking failure, and an active-map reset. This is runtime
  failure evidence, but it does not yet identify extraction, correspondence,
  DS geometry, synchronization, or calibration consistency as the first
  failing stage. TASK-0003 subsequently identified and corrected the empty DS
  stereo range and downstream memory defects. See
  `.agent-workspace/archive/evidence/TASK-0003-task-0002-m5-zero-map-points-diagnostic.md`.
- Post-integration replay processed all 772 pairs at 1x without a crash or
  memory failure and created four non-empty maps. It also logged 128 local-map
  tracking failures, so M5 records successful native DS stereo point creation
  and memory safety but unstable tracking quality.
- On 2026-08-04, the user validated improved live behavior after tuning the
  checked-in `stereo_test_cam0_cam1.yaml` from 1,000 to 2,000 ORB features,
  from a 1.2 to 1.5 scale factor, and from 8 to 6 pyramid levels. Calibration,
  DS geometry, thresholds, and camera transforms were unchanged. The exact
  settings file passed the native Double Sphere settings loader; this is
  user-confirmed tracking evidence rather than a quantified trajectory result.

## Validation

M1 validation passed: focused unit tests, a real-camchain conversion, OpenCV
FileStorage assertions, `git diff --check`, and the agent-workspace validator.
For M2, the vendor core build and registered `double_sphere_test` passed inside
`orb-slam3-ros-dev` both before and after vendor commit `42cc916`; the full
build emitted only existing upstream Eigen/g2o deprecation and clock-skew
warnings. The validator retains its compatible schema-1 TASK-0001 archive
warning. TASK-0003 post-integration validation passed 6/6 vendor CTests, the
ROS build, workspace validation, and a complete 772-pair replay. The replay
created non-empty maps without memory failure but logged 128 local-map tracking
failures; this is the honest M5 evaluation result. The final tuned settings
also passed the native settings loader and the three package converter tests;
the user confirmed that live tracking works better and accepted the result.

## Next action

Review the TASK-0002 package and vendor commit ranges and obtain explicit
approval before merging either task branch into its recorded mainline.

## Closure

| Repository | Source branch | Target branch | Integration commit | Post-merge validation |
| --- | --- | --- | --- | --- |
| `.` | not merged | `dev` | not merged | not run |
| `third_party/ORB-SLAM3` | not merged | pinned submodule | not merged | not run |

- Deviations from plan: none.
