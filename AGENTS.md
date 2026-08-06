# Repository instructions

## Required context

- Read `.agent-workspace/active.md`, the relevant task, and `PLANS.md` before substantial work.
- Treat this repository as the authoritative coordination scope for active ORB-SLAM3 ROS 2 package work.

## Repository topology

- This repository is the canonical ROS package at `src/orb_slam3_ros/` in the `dev-orbslam3-ros2-ws` colcon workspace.
- `third_party/ORB-SLAM3/` and `third_party/Pangolin/` are pinned submodules. Do not edit their histories or source unless a task explicitly includes them.
- `docker/` contains the package-local development-container assets.

## Development

- Use a permanent `TASK-XXXX` record and the recorded task branch for implementation work.
- Until explicitly revised by the user, use the canonical checkout for one active task at a time. Switch task branches sequentially; do not create additional worktrees.
- Preserve explicit developer CMake overrides while keeping repository-local dependency defaults.
- Parallel task execution is disabled while the canonical-checkout-only rule is active.
- Record documentation and ADR changes with task ID, reason, and supporting evidence.

## Completion requirements

1. Run the task validation commands.
2. Update task state with verified facts only.
3. Request explicit user approval before every merge into `dev` or `main`.
4. Archive a task only after all affected repositories are integrated and post-merge validation is recorded.
