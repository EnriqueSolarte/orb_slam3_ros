# TASK-0001 — Establish a self-contained ORB-SLAM3 ROS 2 package

## Status

In progress

## Objective

Transform the mounted-source ORB-SLAM3 ROS 2 development setup into a self-contained, reproducible ROS 2 Jazzy package. This repository is the canonical implementation location.

## Current verified state

- Its dedicated task branch is `task/TASK-0001-self-contained-orbslam3-ros2-package`, created from the clean `dev` baseline at commit `db01ac1` and currently at `129d771` (`fix: use pinned local ORB-SLAM3 dependencies`).
- `third_party/ORB-SLAM3` is committed as a submodule at `d7d179e5b711b855fcfbcd20bd272ed549ffbf00` from `https://github.com/EnriqueSolarte/ORB_SLAM3.git`.
- `third_party/Pangolin` is committed as a submodule at `f55cb3e5e81cb7d58511fbc3ebadcf0610cae245` from `https://github.com/stevenlovegrove/Pangolin`.
- CMake now defaults `ORB_SLAM3_ROOT_DIR` and `PANGOLIN_ROOT_DIR` to the pinned `third_party/` sources. Explicit cache or environment root overrides remain supported; Pangolin package discovery is restricted to the selected build directory.
- Docker assets are staged under `docker/`. They mount only `dev-orbslam3-ros2-ws/` at `/workspace/orbslam3_ros_ws` and source `${WORKSPACE_ROOT}/install/setup.bash`; no data directory is created or mounted.
- The canonical Docker development image `orbslam3-ros2:dev` is built locally (`sha256:ecd2fe58742a1dfa726ea1484eecbf9a59590ac8b404ee9ac6bf73eb97f47b0a`). Its mounted canonical sources produced the required Pangolin, DBoW2, g2o, and ORB-SLAM3 libraries.
- Active coordination records now live in this repository so in-container development can read the same task, plan, and repository rules. The former top-level coordination scope is idle and preserves only historical legacy records.
- The Docker image maps the host `render` group GID at build time. This prevents `groups: cannot find name for group ID 992` while preserving supplementary GPU/device group access.
- User acceptance report: the implemented development workflow was run and behaved as expected on 2026-07-27. The exact invocation and runtime environment were not captured, so this complements, but does not replace, the reproducibility validations below.

## Repository scope

| Repository | Branch/worktree | Role | Current state |
| --- | --- | --- | --- |
| `.` | `task/TASK-0001-self-contained-orbslam3-ros2-package` from `dev`; current worktree | Canonical implementation repository | Baseline at `db01ac1`; dependency/CMake implementation commit `129d771`. |

## Scope

In scope:

- Make the canonical repository buildable from a fresh recursive clone.
- Pin ORB-SLAM3 and Pangolin in `third_party/` with documented commits and licenses.
- Make CMake and helper scripts use repository-local dependencies by default while retaining explicit developer overrides.
- Include ROS configuration, vocabulary, launch support, SMARTNav helpers, and Docker assets in the canonical repository.
- Validate the mounted-source development container and deliver a source-independent runtime-image path.
- Document clean-clone build, run, bag, X11, GPU, and camera/USB contracts.

Out of scope:

- Changing ORB-SLAM3 algorithms or SLAM-node behavior.
- Supporting additional ROS distributions or new sensor types.

## Acceptance criteria

- A fresh recursive clone builds `orbslam3` and its camera-launch support without sibling ORB-SLAM3 or Pangolin checkouts.
- The installed colcon overlay discovers and runs the ROS 2 packages.
- Docker development runs from the canonical repository, with documented X11, NVIDIA, and USB/V4L requirements.
- A runtime image can run the SMARTNav stereo demonstration without a source bind mount; only documented runtime data mounts are required.
- Dependency pins and the full build/run workflow are documented and validated from a clean checkout.

## Plan provenance

`PLANS.md`, Milestones 1–6: canonical workspace, pinned dependencies, self-contained build, Docker relocation, baked runtime image, and deployment documentation.

## Validation

- Repository baseline: `git status --short --branch` and `git remote -v` in the canonical repository.
- Clean recursive-clone and colcon build validation.
- `colcon list` and ROS package-discovery checks from the canonical workspace.
- Docker build/run validation including visualization, GPU, camera/USB, and SMARTNav bag playback.
- Runtime-image validation with only runtime data mounts.
- Dependency-pin slice: `git submodule status` reports the approved ORB-SLAM3 and Pangolin SHAs; `git diff --cached --check` passed on 2026-07-27.
- CMake-relocation slice: a fresh configuration populated `PANGOLIN_ROOT_DIR` with the canonical `third_party/Pangolin` path and did not use the previously discovered sibling Pangolin installation. Configuration stopped as expected because `third_party/Pangolin/build/PangolinConfig.cmake` has not been generated yet.
- Sophus-resolution slice: on 2026-07-27, `cmake -P` loaded `FindORB_SLAM3.cmake`, found the repository-local ORB-SLAM3 library, and resolved `Sophus_DIR` to `third_party/ORB-SLAM3/Thirdparty/Sophus/build/SophusConfig.cmake`. After sourcing `/opt/ros/jazzy/setup.bash` in the development container, a clean configure completed successfully and its cache confirmed the repository-local Sophus and ORB-SLAM3 paths.
- Docker-layout slice: `bash -n` passed for `docker_build.sh`, `docker_run.sh`, and `entrypoint.sh`; the derived host mount root is `dev-orbslam3-ros2-ws/`, and no stale `install-container` or legacy-root references remain in the copied Docker assets.
- Docker dependency-build slice: Pangolin `pango_display`, DBoW2, g2o, Sophus, and ORB-SLAM3 completed inside `orbslam3-ros2:dev`. Verified artifacts include `third_party/Pangolin/build/libpango_display.so.0.9.2`, `third_party/ORB-SLAM3/Thirdparty/DBoW2/lib/libDBoW2.so`, `third_party/ORB-SLAM3/Thirdparty/g2o/lib/libg2o.so`, and `third_party/ORB-SLAM3/lib/libORB_SLAM3.so`. Upstream compiler warnings and container/host clock-skew warnings were emitted, but the build exited successfully.
- Docker group-resolution slice: rebuilt `orbslam3-ros2:dev` with the host `render` group GID (`992` on this host). `docker run --group-add 992 orbslam3-ros2:dev groups` returned `ros render` on 2026-07-27.
- SMARTNav downloader dependency slice: `docker/Dockerfile.dev` now installs `unzip`, which is required by `scripts/download_smartnav_optitrack_flight_1_rosbag.sh`. The current running container cannot be modified because `sudo` requires a password; rebuild and restart the development image to validate the downloader end-to-end.
- SMARTNav runner layout slice: `scripts/run_smartnav_stereo.sh` now uses the canonical `/workspace/orbslam3_ros_ws` mount, repository-local `third_party/ORB-SLAM3` vocabulary, `install/setup.bash` overlay, and package-local Docker runner. `bash -n` passed on 2026-07-27; end-to-end bag playback remains pending the rebuilt image with `unzip`.
- Canonical build-helper slice: `scripts/build.sh` now builds the pinned `third_party/Pangolin` and `third_party/ORB-SLAM3` sources, then runs colcon for `orbslam3` with standard workspace `build/`, `install/`, and `log/` directories. On 2026-07-27, the complete in-container build finished successfully; source `/workspace/orbslam3_ros_ws/install/setup.bash` to use the overlay. Host/container clock-skew warnings were emitted by `gmake`, but no build step failed.
- User runtime smoke test: user reported on 2026-07-27 that the implementation ran as expected. No command log was supplied.

## Documentation and ADR traceability

- Update durable build/run documentation during the implementation task.
- Record the canonical repository layout and dependency-pinning decision in an ADR before it becomes an implemented architectural decision.
- TASK-0001 migrated `AGENTS.md`, `active.md`, `PLANS.md`, and its task record into the canonical repository on 2026-07-27. Reason: make the authoritative task context available to development sessions using the canonical container workspace. Evidence: canonical coordination inventory and `git diff --cached --check` passed after migration.

## Parallel-work assessment

Not parallel-safe. Repository layout, dependency pins, CMake paths, Docker build contexts, scripts, and documentation are coupled. No parallel implementation is authorized by this record.

## Next action

Perform a fresh recursive-clone build and package-discovery validation using only the canonical repository and its pinned submodules.
