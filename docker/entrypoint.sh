#!/usr/bin/env bash
set -e

source /opt/ros/jazzy/setup.bash

overlay_setup="${WORKSPACE_ROOT}/install/setup.bash"
if [[ -f "${overlay_setup}" ]]; then
  source "${overlay_setup}"
fi

exec "$@"
