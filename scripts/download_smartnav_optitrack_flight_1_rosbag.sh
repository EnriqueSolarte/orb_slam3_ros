#!/usr/bin/env bash
# Download and unpack SMARTNav's optitrack_flight_1 ROS 2 bag.

set -euo pipefail

archive_url="https://saxion.data.surf.nl/s/RfQmLQZKFdqdX54/download"
output_dir="${1:-$(pwd)/bags}"
archive_path="${output_dir}/optitrack_flight_1.zip"

if ! command -v unzip >/dev/null 2>&1; then
  echo "Error: install unzip, then run this script again." >&2
  exit 1
fi

mkdir -p "${output_dir}"

if command -v curl >/dev/null 2>&1; then
  curl --fail --location --continue-at - --output "${archive_path}" "${archive_url}"
elif command -v wget >/dev/null 2>&1; then
  wget --continue --output-document="${archive_path}" "${archive_url}"
else
  echo "Error: install curl or wget, then run this script again." >&2
  exit 1
fi

unzip -o "${archive_path}" -d "${output_dir}"

echo "Downloaded and extracted SMARTNav rosbag into: ${output_dir}"
echo "Inspect it with: ros2 bag info <bag-directory>"
