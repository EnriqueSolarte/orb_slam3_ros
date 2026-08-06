# TASK-0002 plan — Native Kalibr Double Sphere stereo support

Record schema: 2
Task: TASK-0002
Status: completed
Owner: Codex
Dependencies: writable ORB-SLAM3 submodule before M2; `camera_dataset_replay` is input-only; TASK-0003 integrated
Plan revision: 11
Current milestone: M6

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
| M2 | Double Sphere mathematical model | `completed` | 2 | M1 | Vendor commit `42cc916` and post-commit CTest passed. |
| M3 | Native ORB-SLAM3 stereo integration | `completed` | 2 | M2 | Vendor commit `d6d9b18` and post-commit CTest/ROS build passed. |
| M4 | ROS metadata and topic integration | `completed` | 3 | M3 | Root commit `18b62ac`; package CTest and build passed. |
| M5 | Raw dataset evaluation | `completed` | 7 | M3, M4 | Integrated 772-pair replay documented non-empty maps and unstable tracking. |
| M6 | Preserve user-validated stereo-test tuning | `completed` | 1 | M5 | Exact working YAML checked, documented, and accepted by the user. |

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

State: `completed`
Revision: 2
Depends on: M1

### Deliverable

`DoubleSphere.h/.cpp` implements every `GeometricCamera` operation required by
DS stereo using the Kalibr DS equations for projection, unprojection, validity,
Jacobian, reprojection, and ray operations. `ReconstructWithTwoViews` remains
an explicitly unsupported safe fallback; M3 will reject DS monocular settings
before tracking begins.

### Scope

The pinned `third_party/ORB-SLAM3` camera-model headers/sources and focused native numerical tests.

### Validation

- Kalibr-equation fixed projection reference, projection/unprojection round
  trip, Jacobian finite-difference comparison, and valid-domain edge test.
- Synthetic two-DS-camera geometry: epipolar acceptance and rejection,
  known-point triangulation, mismatched-pair rejection, and zero-parallax
  rejection.

### Completion condition

The DS-stereo model is mathematically compatible with Kalibr without linking
Kalibr. The native test is registered with CTest and passes, the required
closeout is recorded, and dedicated child/root commits are validated.

### Decisions and risks

A recorded submodule task branch was created from pinned commit `d7d179e` on
2026-07-31. Git access requires a per-command safe-directory override because
the nested repository has different ownership. On 2026-07-31,
`docker exec orb-slam3-ros-dev cmake --build .../ORB-SLAM3/build -j2` rebuilt
the vendor core successfully with the in-progress `DoubleSphere.cpp` included.
The existing build emits upstream deprecation and clock-skew warnings. On
2026-07-31, the focused `test/double_sphere_test.cpp` was compiled, linked to
the Docker-built `libORB_SLAM3.so`, and passed all projection, Jacobian,
valid-domain, epipolar, and triangulation cases. The remaining completion
question is contractual: `ReconstructWithTwoViews` is intentionally unsupported
for DS monocular operation, but the task acceptance criterion currently says
“complete GeometricCamera contract.” Do not mark M2 completed until the user
approves an explicit resolution. On 2026-07-31, the user approved the
DS-stereo-only resolution: keep the safe `false` fallback and add M3's early
monocular-DS configuration error. The model was reformatted with named
intermediates and comments, and `double_sphere_test` is now a CTest target. An
initial refactor reversed the second closest-ray distance; the new CTest target
rejected a valid pair, exposing the defect before commit. The corrected target
then passed.

### Closeout (pre-commit)

**What.** Adds `CAM_DOUBLE_SPHERE` and a native six-parameter DS camera model
using `[xi, alpha, fx, fy, cx, cy]`. It provides DS projection/unprojection,
analytical projection Jacobian, calibration-matrix accessors, bearing-plane
epipolar gating, closest-ray triangulation, reprojection checks, and explicit
NaN results for invalid projected/unprojected pixels. It also registers the
focused native test with CTest.

**Why.** Raw Kalibr DS fisheye images cannot be represented correctly by the
vendor's existing pinhole or Kannala-Brandt models. Native bearing geometry is
required before later settings and frame integration can support an arbitrary
calibrated DS stereo pair without rectification.

**How.** Projection follows Kalibr's two-sphere normalization and rejects its
rear-domain boundary. Unprojection returns a camera-frame bearing ray. The
epipolar check tests a ray against the plane defined by relative translation and
the transformed other-camera ray. Triangulation transforms both rays into the
world frame, rejects insufficient parallax and negative depths, finds their
closest points, then requires low reprojection error in both DS images.

**Where.** Vendor changes are confined to
`include/CameraModels/GeometricCamera.h`,
`include/CameraModels/DoubleSphere.h`,
`src/CameraModels/DoubleSphere.cpp`, `test/double_sphere_test.cpp`, and
`CMakeLists.txt`. The public addition is camera type `CAM_DOUBLE_SPHERE` and
class `DoubleSphere`; no ROS API or settings schema changes occur in M2.

**Evidence.** Before commit, inside `orb-slam3-ros-dev`, CMake was configured
with `cmake -S .../ORB-SLAM3 -B .../ORB-SLAM3/build`; then
`cmake --build .../build --target double_sphere_test -j2` and
`ctest --test-dir .../build --output-on-failure -R ^double_sphere_test$` passed
one test. It covers a fixed projection value, bearing round trip, analytical
versus numerical Jacobian, invalid-domain NaNs, valid and invalid epipolar
pairs, known-point triangulation, mismatched correspondence rejection, and
zero-parallax rejection. The build reports existing g2o/Eigen deprecation,
CMake-minimum-version, and mount clock-skew warnings.

**Known limits.** The fixed reference is a hand-recorded value from the Kalibr
equation, not a runtime comparison against Kalibr. DS settings parsing,
construction, Frame integration, Atlas serialization, ROS topics/CameraInfo,
and raw replay remain later milestones. DS monocular initialization is not
implemented: `ReconstructWithTwoViews` returns `false`; M3 must fail that
configuration early with an actionable error.

**Commit and post-commit evidence.** Vendor commit `42cc916` (`feat(M2): add
native Double Sphere camera model`) contains exactly the five listed vendor
paths. After committing, `ctest --test-dir .../ORB-SLAM3/build
--output-on-failure -R ^double_sphere_test$` passed one of one test; `git diff
--check HEAD^ HEAD` also passed. The coordinating root commit records the
submodule pin and milestone state. After the coordinating root commit
`chore(M2): record Double Sphere model completion`, the same CTest command and
the agent-workspace validator passed; `git diff --check HEAD^ HEAD` passed for
the root commit. The vendor worktree was clean after the commit; the root
worktree retained only the unrelated, unstaged `docker/docker_run.sh` edit.

## M3 — Native ORB-SLAM3 stereo integration

State: `completed`
Revision: 2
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

### Closeout

**What.** Adds the versioned-settings `Camera.type: "DoubleSphere"` path for
two calibrated DS cameras and their `Stereo.T_c1_c2` transform. It integrates
the model into tracking, Frame's stereo matching/triangulation path, and the
Atlas camera registry/serialization registration. A native settings test covers
construction, supported and rejected sensor modes, and Atlas de-duplication.

**Why.** M2's mathematically correct camera model could not be used by a real
ORB-SLAM3 session until YAML parsing constructed it, tracking used its actual
intrinsics, and Frame called virtual DS geometry instead of assuming a
Kannala-Brandt camera. The integration must retain all valid raw fisheye image
regions for an arbitrary calibrated pair.

**How.** Settings parses the DS parameter order `[xi, alpha, fx, fy, cx, cy]`,
uses `toK()` rather than fixed parameter indices for focal-dependent values,
and scales the correct DS intrinsics on image resizing. It rejects DS
monocular/RGB-D configuration before tracking, because M2 intentionally does
not implement DS two-view monocular initialization. Frame preserves KB's
configured rectangular overlap shortcut only for KB; DS uses the complete
image, then calls the polymorphic `matchAndtriangulate` ray geometry for each
candidate correspondence. Atlas registers `DoubleSphere` for serialization and
uses its equality operation to avoid duplicate camera entries.

**Where.** Vendor commit `d6d9b18` changes `include/Settings.h`,
`src/Settings.cc`, `src/Tracking.cc`, `src/Frame.cc`, `include/Atlas.h`,
`src/Atlas.cc`, and the DS serialization declaration in
`include/CameraModels/DoubleSphere.h`. It adds the CTest wiring, a minimal DS
stereo settings fixture, and settings/negative-test sources under `test/`.
No ROS-wrapper source or topic behavior changes in this milestone.

**Evidence.** Against exact vendor commit `d6d9b18`, inside
`orb-slam3-ros-dev`, `ctest --test-dir build --output-on-failure -R
"double_sphere"` passed all three tests: model geometry, DS stereo settings
plus Atlas de-duplication, and expected DS-monocular rejection. The settings
test also loaded the project-generated
`config/stereo/multi_cam_ds_cam0_cam2.yaml` successfully. After sourcing
`/opt/ros/jazzy/setup.bash`, `colcon build --packages-select orbslam3` passed.
`git diff --check HEAD^ HEAD` passed in the vendor repository. The build
reports pre-existing g2o/Eigen deprecation and Docker mount clock-skew
warnings; no M3 compile or test failure occurred.

**Known limits.** Full-image DS matching is deliberately less selective than
KB's overlap rectangle and can cost more descriptor matching work. It does not
claim that every raw fisheye correspondence is geometrically valid; the DS
ray-based matcher rejects invalid candidates. DS monocular, RGB-D, and
visual-inertial use remain unsupported and DS settings fail early for the
first two. This closes core integration only: CameraInfo/topic validation and
a live raw-dataset tracking evaluation remain M4 and M5.

**Commit and post-commit evidence.** The dedicated vendor commit is `d6d9b18`
(`feat(M3): integrate Double Sphere stereo settings`) and contains only the
eleven listed vendor/test paths. The vendor worktree was clean after commit;
the package root retained only the unrelated, unstaged `docker/docker_run.sh`
edit before the coordinating record commit.

## M4 — ROS metadata and topic integration

State: `completed`
Revision: 3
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

### Closeout (pre-commit)

**What.** Parameterized image/CameraInfo topics and one-time DS CameraInfo
validation were added to the stereo wrapper, with a focused test and README
usage documentation.

**Why.** An arbitrary calibrated pair cannot use hard-coded RealSense topics;
CameraInfo must check, not replace, YAML DS calibration.

**How.** The new validator compares YAML dimensions and `fx/fy/cx/cy` to
CameraInfo width/height and K `[0,4,2,5]`, gates tracking until both pass, and
blocks after a mismatch. It never reads CameraInfo distortion or `xi/alpha`.
DS `do_rectify=true` fails early; legacy settings retain prior behavior.

**Where.** `src/stereo/stereo-slam-node.*`, new validator header/source,
CMake/test fixture/test source, and README in the root repository.

**Evidence.** After sourcing `/opt/ros/jazzy/setup.bash` in
`orb-slam3-ros-dev`, `colcon build --packages-select orbslam3
--cmake-force-configure` and `ctest --test-dir build/orbslam3
--output-on-failure -R stereo_camera_info_validator_test` passed. Existing
compiler deprecations and mount clock-skew warnings remain.

**Known limits.** This validates comparison behavior, not live publisher QoS,
synchronization, or tracking; raw replay is M5.

**Commit and post-commit evidence.** Dedicated root commit
`feat(M4): validate DS CameraInfo before tracking` contains only M4 code,
test, README, and records. Its focused CTest, `git diff --check HEAD^ HEAD`,
and the agent-workspace validator passed; the only remaining worktree edit is
the unrelated `docker/docker_run.sh`.

## M5 — Raw dataset evaluation

State: `completed`
Revision: 7
Depends on: M3, M4

### Deliverable

Replay raw synchronized images from a selected fisheye/DS camera pair, run DS stereo with `do_rectify=false`, and record tracking evidence.

### Scope

A selected synchronized fisheye/DS pair from the supplied replay data, or an equivalent recorded input, recorded evaluation evidence, and the user-facing runbook `how-to-use-stereo-fish-eye-setting.md`.

### Execution environment

Run the M5 build, DS stereo process, and runtime evaluation inside the active
`orb-slam3-ros-dev` Docker container. Source `/opt/ros/jazzy/setup.bash` and
the mounted workspace overlay there, and use the mounted
`/workspace/orbslam3_ros_ws` paths for the vocabulary and generated DS YAML.
Host-side topic publishers are permitted through Docker host networking, but
host-only builds, logs, or static checks are not M5 runtime evidence.

### Validation

- Clean build inside `orb-slam3-ros-dev` after sourcing the ROS environment.
- Selected-pair timestamp synchronization and calibration check.
- Feature-match, triangulation, and tracking runtime evidence observed from
  the DS stereo process inside `orb-slam3-ros-dev`.

### Completion condition

The evaluation result is documented honestly, including a failed initialization if that is what the evidence shows.

### Decisions and risks

The evaluation depends on M3 and M4 and does not authorize modifications to
`camera_dataset_replay`. TASK-0003 was the blocking child dependency and did
not execute in parallel with M5; its integrated post-merge evidence satisfied
the recorded resumption condition.
The container mounts the workspace but not necessarily the raw recording; this
is acceptable when the replay publisher runs on the host and exposes topics
through host networking.

### Observed runtime failure

On 2026-08-04, `stereo-test` replay at `playback_rate:=10.0` reached stereo
initialization inside `orb-slam3-ros-dev`, but ORB-SLAM3 reported `New Map
created with 0 points`. Fewer than 15 reference-keyframe matches, tracking
failure, and the map reset are downstream effects.

The absent green viewer markers do not prove zero ORB keypoints. Extraction,
stereo matching, DS geometric rejection, calibration/topic consistency, and
10x synchronization remain open hypotheses. Evidence and the diagnostic
sequence are in `.agent-workspace/archive/evidence/TASK-0003-task-0002-m5-zero-map-points-diagnostic.md`.

### Diagnostic sequence

1. Repeat at `playback_rate:=1.0`; record topic rates and paired timestamp deltas.
2. If zero points persist, send one synchronized pair through production ORB/DS paths.
3. Record counts at extraction, matching, epipolar, triangulation, depth,
   reprojection, and final map-point boundaries.
4. Revise implementation only after locating the first failing boundary.

### Closeout

- **What:** Integrated TASK-0003 and repeated the complete selected-pair replay
  at 1x on the integrated package/vendor state.
- **Why:** The child proved that an empty DS stereo-eligible range caused zero
  map points and corrected every downstream memory defect reached by the data.
- **Evidence:** Vendor CTest passed 6/6, the ROS package build and workspace
  validation passed, and all 772 pairs were processed. Four maps initialized
  with 84, 40, 68, and 74 points; no memory failure or crash occurred.
- **Result:** Tracking was unstable, with 128 local-map tracking failures. M5's
  completion condition requires an honest evaluation result, not a successful
  trajectory, so the milestone is complete with that limitation recorded.

## M6 — Preserve user-validated stereo-test tuning

State: `completed`
Revision: 1
Depends on: M5

### Deliverable

Preserve the exact `cam0`/`cam1` DS settings that the user confirmed improve
live tracking, without altering the calibrated camera model or transform.

### Scope

The checked-in stereo-test YAML, its runbook provenance, and validation record.
No DS geometry, matcher, tracking, or calibration changes.

### Validation

- Compare the file against deterministic converter output.
- Load the exact file through the native Double Sphere settings test.
- Retain the user live confirmation as acceptance evidence.

### Completion condition

The validated tuning is versioned, reproducible, loadable, and distinguished
from calibration data and converter defaults.

### Closeout

- **What:** Preserved 2,000 ORB features, a 1.5 pyramid scale factor, and 6
  pyramid levels for `stereo_test_cam0_cam1.yaml`.
- **Why:** The user reported that these settings track better and confirmed
  the current implementation works.
- **Evidence:** Comparison against fresh converter output proved those are the
  only semantic differences. The exact YAML passed
  `settings_double_sphere_test`; all three converter unit tests passed.
- **Known limits:** The improvement is user-confirmed but no trajectory accuracy
  metric was supplied. Regenerating the YAML restores converter defaults unless
  the tuning is reapplied.

### Decisions and risks

The preserved values are extractor tuning rather than calibration: `xi`,
`alpha`, intrinsics, image dimensions, and `Stereo.T_c1_c2` must remain the
deterministic converter output. The user-confirmed improvement is not a
trajectory-accuracy measurement.

## Plan change log

- Revision 4 (2026-07-31): completed M3 after exact-commit vendor CTest,
  generated-settings load, and sourced ROS-package build validation. Recorded
  the DS full-image rationale, explicit unsupported-mode error, Atlas coverage,
  commit `d6d9b18`, warnings, and remaining M4/M5 limits.
- Revision 5 (2026-07-31): opened M4 under the user's previously approved
  sequential-milestone authority after M3 completion.
- Revision 6 (2026-07-31): user required M5 runtime evaluation evidence to be
  produced inside `orb-slam3-ros-dev`; host checks alone are insufficient.
- Revision 7 (2026-08-04): recorded the M5 zero-map-point failure, linked the
  durable diagnostic, and defined a staged transport-to-geometry investigation.
- Revision 8 (2026-08-04): extracted the zero-map-point diagnosis into
  proposed TASK-0003 and blocked M5 pending its integrated result.

| Date | Milestone | Change | Reason | Approval |
| --- | --- | --- | --- | --- |
| 2026-07-30 | Plan | Revision 1 created | Architecture and milestones defined | approved |
| 2026-07-31 | Plan | Revision 2, schema-2 migration | Preserve milestones while adding permanent IDs, revisions, dependencies, and indexes | approved by user migration request |
| 2026-07-31 | M1, M5 | Generalized selected camera pair; revisions 2 | DS/fisheye stereo must support arbitrary calibrated pairs rather than a fixed `cam_2`/`cam_3` input | approved by user |
| 2026-07-31 | M1 | State changed to `in-progress` | User approved execution; package task branch created from `0f7a9b2` | approved by user |
| 2026-07-31 | M1 | State changed to `completed` | Converter tests, real camchain conversion, and OpenCV FileStorage validation passed | verified |
| 2026-07-31 | M2 | State changed to `in-progress` | User approved remaining milestones; ORB-SLAM3 task branch created from pinned commit `d7d179e` | approved by user |
| 2026-07-31 | M2 | Container compile check recorded | `orb-slam3-ros-dev` rebuilt the vendor core including `DoubleSphere.cpp`; numerical tests remain | verified |
| 2026-07-31 | M2 | Focused DS geometry test recorded | Docker-built `double_sphere_test` passed projection, Jacobian, invalid-domain, epipolar, and ray-triangulation behavior | verified |
| 2026-07-31 | M2 | Revision 2: DS-stereo interface scope clarified | User approved safe unsupported monocular fallback; M3 must reject monocular DS settings before tracking | approved |
| 2026-07-31 | M2 | CTest registration and readable model implementation | Native test exposed and then verified a closest-ray refactor sign correction before commit | verified |
| 2026-07-31 | M2 | State changed to `completed` | Vendor commit `42cc916` passed post-commit CTest and committed-diff inspection | verified |
| 2026-07-31 | M3 | State changed to `in-progress` | M2 completed; user previously approved sequential milestone execution | approved |
| 2026-08-04 | M5 | Revision 5: zero-map-point failure and diagnostic sequence | Replay reached initialization but created no usable map points | user-reported evidence; diagnosis not yet approved for implementation |
| 2026-08-04 | M5 | Revision 6: blocked by TASK-0003 | Independently diagnosable failure extracted under the issue-task protocol | user approved task extraction; TASK-0003 execution pending |
| 2026-08-04 | M5 | Revision 7: completed after TASK-0003 integration | Integrated replay produced non-empty maps without memory failure and honestly recorded unstable tracking | verified |
| 2026-08-04 | M6 | Added and completed user-validated settings preservation | User confirmed improved behavior with an exact ORB extractor tuning and accepted task closure | approved and user-validated |
| 2026-08-06 | Plan | Revision 11: closeout metadata repair | Marked the completed plan/index with allowed lifecycle states, restored M6's required risk section, and retained TASK-0003 as an external dependency in narrative evidence rather than a milestone dependency | approved task closure |
