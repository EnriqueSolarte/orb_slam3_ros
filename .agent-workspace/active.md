# Active task index

Protocol version: 2
Status: completed-unmerged
Updated: 2026-08-12
Project scope: canonical `orb_slam3_ros` repository

## Repository topology

| Repository | Mainline | Notes |
| --- | --- | --- |
| `.` | `dev` | Canonical ROS package repository; TASK-0001 was integrated into `dev` by merge commit `aa1ed59` on 2026-07-27. |
| `third_party/ORB-SLAM3/` | pinned submodule | TASK-0002 currently pins integrated vendor commit `5ebad2f`. |
| `third_party/Pangolin/` | pinned submodule | Pinned at `f55cb3e5e81cb7d58511fbc3ebadcf0610cae245`. |

## Open tasks

| Task | Status | Owner | Repositories | Parallel-safe |
| --- | --- | --- | --- | --- |
| TASK-0005 | completed-unmerged | Codex | `.`, `third_party/ORB-SLAM3` | no |
