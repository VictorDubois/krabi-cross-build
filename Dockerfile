# Build environment for cross-compiling the Krabi ROS 2 Jazzy workspace
# (amd64 host -> Raspberry Pi 5, Ubuntu 24.04, aarch64).
#
# The target libraries/headers (ROS 2 Jazzy, OpenCV, ...) come from a sysroot
# synced from the Pi and mounted at /sysroot at run time. Only the compilers and
# the (architecture independent) build tools live in this image.
ARG BASE_IMAGE=ubuntu:24.04
FROM ${BASE_IMAGE}

# DEPS=0: the dependencies are already in BASE_IMAGE (see krabi_cross.sh image)
ARG DEPS=1
COPY install_deps.sh /opt/install_deps.sh
RUN [ "$DEPS" = 0 ] || /opt/install_deps.sh

# The sysroot ships ROS under /sysroot/opt/ros/jazzy; expose it at its usual
# location so that absolute paths inside ROS' setup/cmake files resolve.
RUN mkdir -p /opt/ros && ln -sfn /sysroot/opt/ros/jazzy /opt/ros/jazzy

COPY toolchain-aarch64.cmake /opt/toolchain-aarch64.cmake
COPY container_build.sh /opt/container_build.sh
RUN chmod +x /opt/container_build.sh
