# Active task index

Protocol version: 2
Status: active
Updated: 2026-08-04
Project scope: canonical `orb_slam3_ros` repository

## Repository topology

| Repository | Mainline | Notes |
| --- | --- | --- |
| `.` | `dev` | Canonical ROS package repository; TASK-0001 was integrated into `dev` by merge commit `aa1ed59` on 2026-07-27. |
| `third_party/ORB-SLAM3/` | pinned submodule | Pinned at `d6d9b18`. |
| `third_party/Pangolin/` | pinned submodule | Pinned at `f55cb3e5e81cb7d58511fbc3ebadcf0610cae245`. |

## Open tasks

| Task | Status | Owner | Repositories | Parallel-safe |
| --- | --- | --- | --- | --- |
| TASK-0002 | blocked | Codex | `.`; `third_party/ORB-SLAM3` | no |
| TASK-0003 | in-progress | Codex | `.`; potentially `third_party/ORB-SLAM3` | no |
