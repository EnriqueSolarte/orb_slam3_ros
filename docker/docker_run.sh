#!/usr/bin/env bash
set -euo pipefail

image_name="orbslam3-ros2:dev"
container_name="orb-slam3-ros-dev"
container_workspace="/workspace/orbslam3_ros_ws"
script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
workspace_root="$(cd -- "${script_dir}/../../.." && pwd)"

if [[ -z "${DISPLAY:-}" ]]; then
  echo "DISPLAY must be set because this container always enables Pangolin visualization." >&2
  exit 1
fi

display_number="${DISPLAY#:}"
display_number="${display_number%%.*}"
if [[ ! -S "/tmp/.X11-unix/X${display_number}" ]]; then
  echo "X11 socket for DISPLAY=${DISPLAY} is unavailable." >&2
  exit 1
fi

if ! command -v xhost >/dev/null 2>&1; then
  echo "xhost is required to authorize the host user for X11 access." >&2
  exit 1
fi

# The image user is built with the host UID, so this authorizes that same user
# without opening the display server to every local account.
xhost +SI:localuser:"$(id -un)" >/dev/null

docker_args=(
  run
  --rm -itd
  --name "${container_name}"
  --gpus all
  --network host
  --ipc host
  --env "DISPLAY=${DISPLAY}"
  --env "ORBSLAM3_CONTAINER=1"
  --env "NVIDIA_VISIBLE_DEVICES=all"
  --env "NVIDIA_DRIVER_CAPABILITIES=graphics,utility"
  --env "QT_XCB_GL_INTEGRATION=xcb_eg˚"
  --volume "/tmp/.X11-unix:/tmp/.X11-unix:rw"
  --volume "${workspace_root}:${container_workspace}:rw"
  --volume "/home/kike/data/zed-multicam-data/:/data:rw"
  --volume="${DOCKER_UTILS}:/docker_utils:rw"
  --volume="${AGENT_SKILLS}:/agent-skills:rw"       
  --workdir "${container_workspace}"
)

if [[ -d /dev/bus/usb ]]; then
  docker_args+=(--device /dev/bus/usb)
fi

declare -A device_groups=()
for device in /dev/video* /dev/bus/usb/*/*; do
  [[ -c "${device}" ]] || continue
  device_groups["$(stat --format '%g' "${device}")"]=1
  if [[ "${device}" == /dev/video* ]]; then
    docker_args+=(--device "${device}")
  fi
done

for group_id in "${!device_groups[@]}"; do
  docker_args+=(--group-add "${group_id}")
done

if [[ -t 0 && -t 1 ]]; then
  docker_args+=(-it)
fi

docker "${docker_args[@]}" "${image_name}" "$@"
