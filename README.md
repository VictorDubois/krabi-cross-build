# Cross-build for the Raspberry Pi 5 (aarch64, Ubuntu 24.04, ROS 2 Jazzy)

    krabiCrossBuild [colcon args]        # e.g. krabiCrossBuild --packages-select goal_strategy
    krabiCrossBuildAndUpload [colcon args]
    krabiCrossUpload                      # rsync install_aarch64/ -> Pi:~/krabi_ws/install/
    krabiCrossSysroot                     # re-sync headers/libs from the Pi (after apt installs on it)

(aliases in `~/.bash_aliases`, all calling `krabi_cross.sh`; see its header for the env variables)

How it works: an amd64 docker image (`Dockerfile`) holds `aarch64-linux-gnu-g++` + colcon; the Pi's
`/opt/ros/jazzy`, `/usr/include`, `/usr/lib/aarch64-linux-gnu`... are rsynced to `~/.cache/krabi_cross/sysroot`
(first run only, ~1.6 GB, needs the Pi online). The container mirrors the Pi's paths
(`/home/ubuntu/krabi_ws/{src,build,install}`), so the generated setup scripts are valid on the robot.
Output goes to `build_aarch64/`, `install_aarch64/`, `log_aarch64/` (the native `build/ install/` are untouched).

Differences with `krabuild`: no `--symlink-install` (symlinks would point to the PC), `--merge-install`
(layout of the Pi's install), Release build, tests off, `slam_gmapping` skipped (not on the Pi).
After editing `toolchain-aarch64.cmake`: `krabi_cross.sh image && krabi_cross.sh clean`.
