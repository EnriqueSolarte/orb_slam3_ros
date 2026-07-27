# Execution plan standard

Source records are preserved in `legacy/submodule-workspace-migration-plan.md` and `legacy/baked-image-stage-plan.md`.

## Milestone 1 — Establish and verify the canonical package workspace

Status: complete — the canonical Git repository is this package root, verified on `dev` and now developed on the recorded TASK-0001 branch.

### Deliverable

Use this repository, `dev-orbslam3-ros2-ws/src/orb_slam3_ros/`, as the canonical package path and maintain its repository identity, remote, branch policy, and clean baseline.

### Scope

In scope: verify the canonical repository baseline, workspace layout, and ROS package discovery.

Out of scope: adding submodules, relocating Docker assets, or changing CMake behavior.

### Validation

- `git status --short --branch` and `git remote -v` in the canonical package repository.
- `colcon list` from the parent `dev-orbslam3-ros2-ws/` workspace.
- File-layout review.

### Completion condition

The canonical package is a valid Git repository at the stated path with a documented baseline and repository policy.

### Decisions and risks

- The path was normalized from `orb_slam3_ros/` during protocol migration.
- Git recognition remains unresolved; do not activate implementation work there until it is verified.

## Milestone 2 — Pin ORB-SLAM3 and Pangolin source dependencies

### Deliverable

Add reviewed, remotely reachable `third_party/ORB-SLAM3` and `third_party/Pangolin` submodules at exact commits, with initialization and license/pin documentation.

### Validation

- Fresh recursive clone into a temporary directory.
- Confirm checked-out SHAs and package discovery behavior.

### Completion condition

The canonical repository reproduces both dependency sources from documented remote commits.

## Milestone 3 — Make the package self-contained

### Deliverable

Make CMake defaults and scripts use pinned `third_party` sources while preserving explicit developer overrides.

### Validation

- Build only from `dev-orbslam3-ros2-ws/`.
- Confirm `orbslam3` and `bring_up` resolve from its install overlay.

### Completion condition

No sibling checkout is required for the documented build path.

## Milestone 4 — Relocate and validate Docker development assets

### Deliverable

Move Docker assets into the canonical package, add a package-root `.dockerignore`, and preserve the mounted-source workflow.

### Validation

- Build the development image from package root.
- Confirm mounted-source build, X11/Pangolin visualization, NVIDIA passthrough, and USB/V4L exposure.

### Completion condition

The development container runs from the canonical workspace only.

## Milestone 5 — Build the baked runtime image

Status: deferred — TASK-0001 selected the mounted-source development image as
the supported workflow on 2026-07-27. A standalone runtime image is a future
deployment task if needed.

### Deliverable

Create a multi-stage runtime image containing built artifacts, vocabulary, defaults, and runtime dependencies without a source bind mount.

### Validation

- Launch with runtime data mounts only.
- Confirm ROS package discovery, shared-library resolution, visualization, camera visibility, and SMARTNav bag test.

### Completion condition

Normal deployment does not require the prior multi-repository project root.

## Milestone 6 — Define deployment interface and documentation

Status: complete — TASK-0001 documents the mounted-workspace build/run
contract in `README.md` and records its design decision in ADR 0001.

### Deliverable

Document build/run commands and bag, output/map, configuration, X11, GPU, and USB mount contracts.

### Validation

- Follow the documentation from a clean checkout.
- Complete the SMARTNav bag test with only bag data mounted.

### Completion condition

The documented deployment workflow is reproducible from a clean checkout.
