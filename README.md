# ORB-SLAM3 ROS 2

ROS 2 Jazzy wrappers for ORB-SLAM3. This repository pins ORB-SLAM3 and
Pangolin as Git submodules under `third_party/` and uses a mounted-source
Docker development workflow.

## Supported workflow

The supported image is a development image. It bind-mounts the ROS workspace
so source changes are available immediately inside the container. A standalone
runtime image without a source mount is intentionally not provided.

### Prerequisites

- Docker with NVIDIA Container Toolkit support for `--gpus all`.
- An X11 session on the host (`DISPLAY`, `xhost`, and `/tmp/.X11-unix`).
- A host user permitted to access required camera/USB devices. The runner
  exposes `/dev/video*` and `/dev/bus/usb` when available.

### Clone and build

Create a ROS 2 workspace, clone recursively, and build the development image:

```bash
mkdir -p ~/orbslam3_ros_ws/src
git clone --recurse-submodules https://github.com/EnriqueSolarte/orb_slam3_ros.git \
  ~/orbslam3_ros_ws/src/orb_slam3_ros
cd ~/orbslam3_ros_ws/src/orb_slam3_ros
./docker/docker_build.sh
```

Build the mounted dependencies and ROS overlay:

```bash
./scripts/build.sh
```

The script builds Pangolin, ORB-SLAM3 and its third-party libraries from
`third_party/`, then creates the workspace overlay at `install/`.

### Run and verify

From the package root, start an interactive development shell:

```bash
./docker/docker_run.sh bash
```

Inside the container, source the overlay and confirm package discovery:

```bash
source /workspace/orbslam3_ros_ws/install/setup.bash
ros2 pkg list | grep -E '^orbslam3$'
```

`docker/docker_run.sh` enables Pangolin visualization and therefore requires
an X11 display. It forwards GPU access, network/IPC access, and available USB
and video devices. Do not run it on a host where granting those capabilities
is inappropriate.

### SMARTNav stereo bag

Run the helper from the package root. With no arguments it downloads the
SMARTNav bag to `bags/optitrack_flight_1` under the mounted workspace:

```bash
./scripts/run_smartnav_stereo.sh
```

Optional arguments are a ROS 2 bag directory, a ZED settings YAML file, and
the playback rate. Both supplied paths must be inside the workspace because
only that workspace is mounted into the container.

## Dependency pins

Initialize or update the pinned sources after an existing clone with:

```bash
git submodule update --init --recursive
```

The selected ORB-SLAM3 and Pangolin revisions are recorded by Git submodule
entries and documented in [ADR 0001](docs/adr/0001-pinned-dependencies-and-mounted-development.md).

## License and acknowledgments

See the upstream licenses in `third_party/ORB-SLAM3/License-gpl.txt` and
`third_party/Pangolin/LICENSE` before redistributing derived work. This package
builds on the upstream ORB-SLAM3 ROS 2 wrapper work.
