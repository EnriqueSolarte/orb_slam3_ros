# ADR 0001: Pin dependencies and use mounted-source development

- Status: accepted
- Date: 2026-07-27
- Task: TASK-0001

## Context

The ROS 2 package previously depended on ORB-SLAM3 and Pangolin checkouts
outside the repository. That made builds sensitive to local directory layouts
and made a clean clone incomplete. Developers also need to edit source code
while using the Docker environment.

## Decision

Pin ORB-SLAM3 and Pangolin as recursive Git submodules in `third_party/`.
CMake and helper scripts default to those paths while retaining explicit
developer overrides. Use `orbslam3-ros2:dev` as a mounted-source development
image: it bind-mounts the ROS workspace at `/workspace/orbslam3_ros_ws`.

TASK-0001 deliberately does not provide a baked runtime image without the
source mount. The mounted workspace is the supported workflow because it lets
developers edit and rebuild in place.

## Consequences

- A recursive clone contains the exact dependency source revisions needed by
  the documented build path.
- Developers must initialize submodules after a non-recursive clone.
- X11, GPU, USB, and camera access remain host-dependent Docker capabilities.
- A standalone deployment image can be introduced later as a separate task if
  deployment requirements change.

## Evidence

TASK-0001 records the pinned submodule SHAs, successful in-container build,
user-verified fresh recursive-clone build, and user-verified in-container ROS
package discovery on 2026-07-27.
