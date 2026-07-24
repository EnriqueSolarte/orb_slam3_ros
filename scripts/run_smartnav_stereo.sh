#!/usr/bin/env bash
# Run ORB-SLAM3 base stereo mode on a SMARTNav ROS 2 bag inside the Docker
# runtime. With no arguments, it downloads and uses SMARTNav's
# optitrack_flight_1 bag at orbslam3_ros_ws/bags/. The bag and optional
# settings file must be under this project root so docker/docker_run.sh can
# expose them through its project bind mount.
# Usage: ./run_smartnav_stereo.sh [bag-directory] [zed-settings.yaml] [playback-rate]

set -euo pipefail

if [[ $# -gt 3 ]]; then
  echo "Usage: $0 [bag-directory] [zed-settings.yaml] [playback-rate]" >&2
  exit 2
fi

script_directory="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
package_root="$(cd -- "${script_directory}/.." && pwd)"
workspace_root="$(cd -- "${package_root}/../.." && pwd)"
project_root="$(cd -- "${workspace_root}/.." && pwd)"
container_project_root="/workspace/orbslam3_ros_jazzy_ws"
default_bag_directory="${workspace_root}/bags/optitrack_flight_1"
bag_argument="${1:-${default_bag_directory}}"
settings_argument="${2:-${package_root}/config/stereo-inertial/SMARTNav_ZED2.yaml}"
playback_rate="${3:-1.0}"
vocabulary_file="${project_root}/ORB-SLAM3/Vocabulary/ORBvoc.txt"

if [[ "${bag_argument}" == "${default_bag_directory}" && ! -f "${default_bag_directory}/metadata.yaml" ]]; then
  downloader="${script_directory}/download_smartnav_optitrack_flight_1_rosbag.sh"
  if [[ ! -x "${downloader}" ]]; then
    echo "Error: SMARTNav bag downloader is unavailable: ${downloader}" >&2
    exit 1
  fi

  echo "SMARTNav bag is missing; downloading it into ${workspace_root}/bags..."
  "${downloader}" "${workspace_root}/bags"
fi

for required_path in "${bag_argument}" "${settings_argument}" "${vocabulary_file}"; do
  if [[ ! -e "${required_path}" ]]; then
    echo "Error: required path does not exist: ${required_path}" >&2
    exit 1
  fi
done

bag_directory="$(realpath -e "${bag_argument}")"
settings_file="$(realpath -e "${settings_argument}")"

if [[ ! -f "${bag_directory}/metadata.yaml" ]]; then
  echo "Error: '${bag_directory}' is not a ROS 2 bag directory (metadata.yaml not found)." >&2
  exit 1
fi

to_container_path() {
  local host_path="$1"
  case "${host_path}" in
    "${project_root}"/*)
      printf '%s%s\n' "${container_project_root}" "${host_path#"${project_root}"}"
      ;;
    *)
      echo "Error: '${host_path}' is outside the project bind mount: ${project_root}" >&2
      exit 1
      ;;
  esac
}

if [[ "${ORBSLAM3_CONTAINER:-}" != "1" ]]; then
  docker_runner="${project_root}/docker/docker_run.sh"
  if [[ ! -x "${docker_runner}" ]]; then
    echo "Error: Docker runtime script is unavailable: ${docker_runner}" >&2
    exit 1
  fi

  exec "${docker_runner}" \
    "$(to_container_path "${script_directory}")/run_smartnav_stereo.sh" \
    "$(to_container_path "${bag_directory}")" \
    "$(to_container_path "${settings_file}")" \
    "${playback_rate}"
fi

# ROS setup scripts reference optional environment variables that may be unset.
set +u
source /opt/ros/jazzy/setup.bash
set -u

overlay_setup="${workspace_root}/install-container/setup.bash"
if [[ ! -f "${overlay_setup}" ]]; then
  echo "Error: run scripts/build.sh before starting SMARTNav playback." >&2
  exit 1
fi
# Colcon setup scripts also reference optional variables that may be unset.
set +u
source "${overlay_setup}"
set -u

cleanup() {
  if [[ -n "${slam_pid:-}" ]] && kill -0 "${slam_pid}" 2>/dev/null; then
    kill -INT "${slam_pid}" 2>/dev/null || true
    wait "${slam_pid}" 2>/dev/null || true
  fi
}
trap cleanup EXIT INT TERM

# `true` asks the node to rectify the raw ZED grayscale streams using the
# LEFT/RIGHT calibration matrices in the supplied settings file.
ros2 run orbslam3 stereo "${vocabulary_file}" "${settings_file}" true &
slam_pid=$!

# Allow the subscriptions to be created before playback begins.
sleep 2

ros2 bag play "${bag_directory}" --rate "${playback_rate}" --remap \
  /zed/zed_node/left_raw_gray/image_raw_gray:=/camera/realsense/infra1/image_rect_raw \
  /zed/zed_node/right_raw_gray/image_raw_gray:=/camera/realsense/infra2/image_rect_raw
