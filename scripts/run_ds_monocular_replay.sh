#!/usr/bin/env bash
# Run raw Double Sphere monocular SLAM and camera_dataset_replay as a single,
# supervised job.  Each command owns a process group, so cleanup also reaches
# ROS launcher descendants if either program stops or this script is interrupted.
# Usage: ./run_ds_monocular_replay.sh [recording-directory] [calibration-path]
#        [settings-file] [image-topic] [playback-rate]

set -euo pipefail

if [[ $# -gt 5 ]]; then
  echo "Usage: $0 [recording-directory] [calibration-path] [settings-file] [image-topic] [playback-rate]" >&2
  exit 2
fi

script_directory="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
package_root="$(cd -- "${script_directory}/.." && pwd)"
workspace_root="$(cd -- "${package_root}/../.." && pwd)"
recording_argument="${1:-/data/stereo-test/_0}"
calibration_argument="${2:-/data/stereo-test/_0-camchain.yaml}"
settings_argument="${3:-${package_root}/config/monocular/double_sphere_cam0.yaml}"
image_topic="${4:-/cam_2/image_raw}"
playback_rate="${5:-1.0}"
vocabulary_file="${package_root}/third_party/ORB-SLAM3/Vocabulary/ORBvoc.txt"
ros_command="${ORBSLAM3_ROS2_COMMAND:-ros2}"

for required_path in "${recording_argument}" "${calibration_argument}" "${settings_argument}" "${vocabulary_file}"; do
  if [[ ! -e "${required_path}" ]]; then
    echo "Error: required path does not exist: ${required_path}" >&2
    exit 1
  fi
done
if [[ ! -d "${recording_argument}" ]]; then
  echo "Error: recording directory is not a directory: ${recording_argument}" >&2
  exit 1
fi

recording_directory="$(realpath -e "${recording_argument}")"
calibration_path="$(realpath -e "${calibration_argument}")"
settings_file="$(realpath -e "${settings_argument}")"

# ROS and colcon setup scripts reference optional environment variables.
set +u
source /opt/ros/jazzy/setup.bash
overlay_setup="${workspace_root}/install/setup.bash"
if [[ ! -f "${overlay_setup}" ]]; then
  echo "Error: run scripts/build.sh before starting DS replay." >&2
  exit 1
fi
source "${overlay_setup}"
set -u

slam_pid=""
replay_pid=""
cleanup_done=0

process_group_alive() {
  kill -0 -- "-$1" 2>/dev/null
}

stop_process_group() {
  local pid="$1"
  local label="$2"
  local signal
  local attempts

  [[ -n "${pid}" ]] || return 0
  process_group_alive "${pid}" || return 0
  echo "Stopping ${label} process group (${pid})..." >&2

  for signal in INT TERM KILL; do
    kill "-${signal}" -- "-${pid}" 2>/dev/null || true
    for attempts in {1..30}; do
      process_group_alive "${pid}" || return 0
      sleep 0.1
    done
  done
}

cleanup() {
  (( cleanup_done == 0 )) || return 0
  cleanup_done=1
  trap - EXIT INT TERM
  stop_process_group "${replay_pid}" "dataset replay"
  stop_process_group "${slam_pid}" "ORB-SLAM3"
}

on_signal() {
  cleanup
  exit 130
}

trap cleanup EXIT
trap on_signal INT TERM

# setsid makes $! the process-group leader.  Group-level signals therefore
# reach ros2 and every descendant it launches, without touching other nodes.
setsid "${ros_command}" run orbslam3 mono "${vocabulary_file}" "${settings_file}" \
  --ros-args -r "camera:=${image_topic}" &
slam_pid=$!

# Let subscriptions come up before the first image is published.
sleep 2

setsid "${ros_command}" run camera_dataset_replay replay_camera --ros-args \
  -p "recording_directory:=${recording_directory}" \
  -p "calibration_path:=${calibration_path}" \
  -p "playback_rate:=${playback_rate}" &
replay_pid=$!

# End the complete job if either process group terminates.  This closes the
# previous orphan path where the replay or a terminal interruption left mono
# reparented to PID 1.
while process_group_alive "${slam_pid}" && process_group_alive "${replay_pid}"; do
  sleep 0.2
done

if ! process_group_alive "${slam_pid}"; then
  slam_status=0
  wait "${slam_pid}" || slam_status=$?
  echo "ORB-SLAM3 exited first (status ${slam_status}); stopping replay." >&2
  stop_process_group "${replay_pid}" "dataset replay"
  replay_pid=""
  exit "${slam_status}"
fi

replay_status=0
wait "${replay_pid}" || replay_status=$?
echo "Dataset replay exited (status ${replay_status}); stopping ORB-SLAM3." >&2
stop_process_group "${slam_pid}" "ORB-SLAM3"
slam_pid=""
exit "${replay_status}"
