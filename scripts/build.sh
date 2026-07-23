#!/usr/bin/env bash
# Build the mounted ORB-SLAM3, Pangolin, and ROS 2 workspace dependencies in
# the development container. It can be invoked from either the host or the
# container.

set -euo pipefail

script_directory="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
package_root="$(cd -- "${script_directory}/.." && pwd)"
workspace_root="$(cd -- "${package_root}/../.." && pwd)"
project_root="$(cd -- "${workspace_root}/.." && pwd)"
container_project_root="/workspace/orbslam3_ros_jazzy_ws"

if [[ "${ORBSLAM3_CONTAINER:-}" != "1" ]]; then
  docker_runner="${project_root}/docker/docker_run.sh"
  if [[ ! -x "${docker_runner}" ]]; then
    echo "Error: Docker runtime script is unavailable: ${docker_runner}" >&2
    exit 1
  fi

  exec "${docker_runner}" \
    "${container_project_root}/orbslam3_ros_ws/src/orbslam3_ros2/scripts/build.sh"
fi

if [[ "${project_root}" != "${container_project_root}" ]]; then
  echo "Error: expected the project mount at ${container_project_root}, found ${project_root}." >&2
  exit 1
fi

build_directory() {
  local source_directory="$1"
  local binary_directory="$2"
  shift 2

  cmake -S "${source_directory}" -B "${binary_directory}" \
    -DCMAKE_BUILD_TYPE=Release "$@"
  cmake --build "${binary_directory}" --parallel "$(nproc)"
}

echo "Building Pangolin..."
build_directory "${project_root}/Pangolin" "${project_root}/Pangolin/build"

echo "Building ORB-SLAM3 third-party libraries..."
build_directory "${project_root}/ORB-SLAM3/Thirdparty/DBoW2" \
  "${project_root}/ORB-SLAM3/Thirdparty/DBoW2/build"
build_directory "${project_root}/ORB-SLAM3/Thirdparty/g2o" \
  "${project_root}/ORB-SLAM3/Thirdparty/g2o/build"
build_directory "${project_root}/ORB-SLAM3/Thirdparty/Sophus" \
  "${project_root}/ORB-SLAM3/Thirdparty/Sophus/build"

vocabulary_file="${project_root}/ORB-SLAM3/Vocabulary/ORBvoc.txt"
if [[ ! -f "${vocabulary_file}" ]]; then
  echo "Extracting the ORB-SLAM3 vocabulary..."
  tar -xf "${project_root}/ORB-SLAM3/Vocabulary/ORBvoc.txt.tar.gz" \
    -C "${project_root}/ORB-SLAM3/Vocabulary"
fi

echo "Building ORB-SLAM3..."
build_directory "${project_root}/ORB-SLAM3" "${project_root}/ORB-SLAM3/build" \
  -DPangolin_DIR="${project_root}/Pangolin/build"

# ROS setup scripts reference optional environment variables that may be unset.
set +u
source /opt/ros/jazzy/setup.bash
set -u

echo "Building the ROS 2 overlay..."
cd "${workspace_root}"
colcon --log-base log-container build --symlink-install \
  --build-base build-container \
  --install-base install-container \
  --packages-select orbslam3 bring_up \
  --cmake-clean-cache \
  --cmake-args \
    -DORB_SLAM3_ROOT_DIR="${project_root}/ORB-SLAM3" \
    -DPANGOLIN_ROOT_DIR="${project_root}/Pangolin"

echo "Build complete. Source ${workspace_root}/install-container/setup.bash before running ROS nodes."
