# Active task index

Status: active
Updated: 2026-07-30
Project scope: canonical `orb_slam3_ros` repository

## Repository topology

| Repository | Mainline | Notes |
| --- | --- | --- |
| `.` | `dev` | Canonical ROS package repository; TASK-0001 was integrated into `dev` by merge commit `aa1ed59` on 2026-07-27. |
| `third_party/ORB-SLAM3/` | pinned submodule | Pinned at `d7d179e5b711b855fcfbcd20bd272ed549ffbf00`. |
| `third_party/Pangolin/` | pinned submodule | Pinned at `f55cb3e5e81cb7d58511fbc3ebadcf0610cae245`. |

## Open tasks

| Task | Status | Owner | Repositories | Parallel-safe |
| --- | --- | --- | --- | --- |
| TASK-0002 | ready — architecture defined; Milestone 1 awaits approval | Codex | `.`; `third_party/ORB-SLAM3` | no |
