#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
render_gid="$(getent group render | cut --delimiter=: --fields=3 || true)"

build_args=(
  --build-arg "USER_UID=$(id -u)"
  --build-arg "USER_GID=$(id -g)"
)

if [[ -n "${render_gid}" ]]; then
  build_args+=(--build-arg "RENDER_GID=${render_gid}")
fi

docker build \
  "${build_args[@]}" \
  --file "${script_dir}/Dockerfile.dev" \
  --tag orbslam3-ros2:dev \
  "${script_dir}"
