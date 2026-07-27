#!/usr/bin/env bash
# Build the mounted ORB-SLAM3, Pangolin, and ROS 2 workspace dependencies in
# the development container. It can be invoked from either the host or the
# container.

set -euo pipefail

script_directory="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
package_root="$(cd -- "${script_directory}/.." && pwd)"
workspace_root="$(cd -- "${package_root}/../.." && pwd)"
container_workspace_root="/workspace/orbslam3_ros_ws"
orb_slam3_root="${package_root}/third_party/ORB-SLAM3"
pangolin_root="${package_root}/third_party/Pangolin"

if [[ "${ORBSLAM3_CONTAINER:-}" != "1" && ! -f /.dockerenv ]]; then
  docker_runner="${package_root}/docker/docker_run.sh"
  if [[ ! -x "${docker_runner}" ]]; then
    echo "Error: Docker runtime script is unavailable: ${docker_runner}" >&2
    exit 1
  fi

  exec "${docker_runner}" \
    "${container_workspace_root}/src/orb_slam3_ros/scripts/build.sh"
fi

if [[ -f /.dockerenv && "${workspace_root}" != "${container_workspace_root}" ]]; then
  echo "Error: expected the workspace mount at ${container_workspace_root}, found ${workspace_root}." >&2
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
build_directory "${pangolin_root}" "${pangolin_root}/build"

echo "Building ORB-SLAM3 third-party libraries..."
build_directory "${orb_slam3_root}/Thirdparty/DBoW2" \
  "${orb_slam3_root}/Thirdparty/DBoW2/build"
build_directory "${orb_slam3_root}/Thirdparty/g2o" \
  "${orb_slam3_root}/Thirdparty/g2o/build"
build_directory "${orb_slam3_root}/Thirdparty/Sophus" \
  "${orb_slam3_root}/Thirdparty/Sophus/build"

vocabulary_file="${orb_slam3_root}/Vocabulary/ORBvoc.txt"
if [[ ! -f "${vocabulary_file}" ]]; then
  echo "Extracting the ORB-SLAM3 vocabulary..."
  tar -xf "${orb_slam3_root}/Vocabulary/ORBvoc.txt.tar.gz" \
    -C "${orb_slam3_root}/Vocabulary"
fi

echo "Building ORB-SLAM3..."
build_directory "${orb_slam3_root}" "${orb_slam3_root}/build" \
  -DPangolin_DIR="${pangolin_root}/build"

# ROS setup scripts reference optional environment variables that may be unset.
set +u
source /opt/ros/jazzy/setup.bash
set -u

echo "Building the ROS 2 overlay..."
cd "${workspace_root}"
colcon --log-base log build --symlink-install \
  --build-base build \
  --install-base install \
  --packages-select orbslam3 \
  --cmake-clean-cache \
  --cmake-args \
    -DORB_SLAM3_ROOT_DIR="${orb_slam3_root}" \
    -DPANGOLIN_ROOT_DIR="${pangolin_root}"

echo "Build complete. Source ${workspace_root}/install/setup.bash before running ROS nodes."
