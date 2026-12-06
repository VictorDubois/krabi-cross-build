#!/bin/bash
# Build-time dependencies of the cross-build image (run inside ubuntu:24.04).
set -eo pipefail
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends \
    build-essential cmake ninja-build ccache pkg-config git rsync \
    gcc-aarch64-linux-gnu g++-aarch64-linux-gnu \
    python3 python3-dev python3-pip python3-setuptools python3-wheel \
    python3-numpy python3-yaml python3-lark python3-empy python3-catkin-pkg \
    python3-packaging
pip3 install --break-system-packages --no-cache-dir colcon-common-extensions
rm -rf /var/lib/apt/lists/*
