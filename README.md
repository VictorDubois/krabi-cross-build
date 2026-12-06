# Cross-build for the Raspberry Pi 5

From a amd64 machine to aarch64, Ubuntu 24.04, ROS 2 Jazzy, and optionally upload it to the robot.

  - `krabi_cross.sh sysroot`          sync the target sysroot (headers/libs/ROS) from the Pi
  - `krabi_cross.sh image`            (re)build the docker build image
  - `krabi_cross.sh build [ARGS]`     cross-build; ARGS go to `colcon build` (e.g. --packages-select goal_strategy)
  - `krabi_cross.sh upload`           rsync install_aarch64/ to the Pi's ~/krabi_ws/install
  - `krabi_cross.sh build-upload [ARGS]`
  - `krabi_cross.sh clean`            remove build_aarch64/ install_aarch64/ log_aarch64/
  - `krabi_cross.sh shell`            shell inside the build container (debugging)

Configuration (environment variables):
  - KRABI_RASPI5_HOST      user@host of the Pi                    (default ubuntu@172.16.14.82)
  - KRABI_PI_WS            workspace path on the Pi               (default /home/<user>/krabi_ws)
  - KRABI_BUILD_TYPE       CMAKE_BUILD_TYPE                       (default Release)
  - KRABI_CROSS_SKIP       packages not built                     (default "slam_gmapping openslam_gmapping")
  - KRABI_UPLOAD_DELETE=1  make the upload delete files on the Pi that are not in the build
  - KRABI_CROSS_CACHE      sysroot + ccache location              (default ~/.cache/krabi_cross)


How it works: an amd64 docker image (`Dockerfile`) holds `aarch64-linux-gnu-g++` + colcon; the Pi's
`/opt/ros/jazzy`, `/usr/include`, `/usr/lib/aarch64-linux-gnu`... are rsynced to `~/.cache/krabi_cross/sysroot`
(first run only, ~1.6 GB, needs the Pi online). The container mirrors the Pi's paths
(`/home/ubuntu/krabi_ws/{src,build,install}`), so the generated setup scripts are valid on the robot.
Output goes to `build_aarch64/`, `install_aarch64/`, `log_aarch64/` (the native `build/ install/` are untouched).

Differences with `krabuild`: no `--symlink-install` (symlinks would point to the PC), `--merge-install`
(layout of the Pi's install), Release build, tests off, `slam_gmapping` skipped (not on the Pi).
After editing `toolchain-aarch64.cmake`: `krabi_cross.sh image && krabi_cross.sh clean`.

# How to setup

- Clone to the root of your Krabi workspace (along with src, install and build folders)
- `krabi_cross.sh sysroot`
- `krabi_cross.sh image` (steps 2 and 3 might be the other way around)
- `krabi_cross.sh build`
- `krabi_cross.sh upload`
