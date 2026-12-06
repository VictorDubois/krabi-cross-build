#!/bin/bash
# Runs INSIDE the container. Mirrors the Pi's layout (/home/ubuntu/krabi_ws/{src,build,install,log}).
set -eo pipefail
cd "${KRABI_TARGET_WS}"

export AMENT_PREFIX_PATH=/opt/ros/jazzy
export CMAKE_PREFIX_PATH=/opt/ros/jazzy
export PYTHONPATH=/opt/ros/jazzy/lib/python3.12/site-packages${PYTHONPATH:+:$PYTHONPATH}
export PATH=/opt/ros/jazzy/bin:$PATH
export LD_LIBRARY_PATH=/opt/ros/jazzy/lib:/sysroot/usr/lib/aarch64-linux-gnu
export ROS_DISTRO=jazzy ROS_VERSION=2 ROS_PYTHON_VERSION=3
export COLCON_DEFAULTS_FILE=/dev/null
export CCACHE_DIR=/ccache CCACHE_MAXSIZE=5G
export CMAKE_C_COMPILER_LAUNCHER=ccache CMAKE_CXX_COMPILER_LAUNCHER=ccache

# --merge-install: same layout as the install already on the Pi.
exec colcon build --merge-install \
    --cmake-args \
        -DCMAKE_TOOLCHAIN_FILE=/opt/toolchain-aarch64.cmake \
        -DCMAKE_BUILD_TYPE="${KRABI_BUILD_TYPE:-Release}" \
        -DBUILD_TESTING=OFF \
        -DCMAKE_C_COMPILER_LAUNCHER=ccache -DCMAKE_CXX_COMPILER_LAUNCHER=ccache \
    "$@"
