# Active task index

Status: active
Updated: 2026-07-27
Project scope: canonical `orb_slam3_ros` repository

## Repository topology

| Repository | Mainline | Notes |
| --- | --- | --- |
| `.` | `main` | Canonical ROS package repository; active task branch is `task/TASK-0001-self-contained-orbslam3-ros2-package` at `129d771` (`fix: use pinned local ORB-SLAM3 dependencies`). |
| `third_party/ORB-SLAM3/` | pinned submodule | Pinned at `d7d179e5b711b855fcfbcd20bd272ed549ffbf00`. |
| `third_party/Pangolin/` | pinned submodule | Pinned at `f55cb3e5e81cb7d58511fbc3ebadcf0610cae245`. |

## Open tasks

| Task | Status | Owner | Repositories | Parallel-safe |
| --- | --- | --- | --- | --- |
| `TASK-0001` | in-progress | unassigned | `.` | no — dependency, CMake, Docker, and documentation work overlap |
