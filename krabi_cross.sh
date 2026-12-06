#!/bin/bash
# Cross-build the Krabi workspace for the Raspberry Pi 5 (Ubuntu 24.04 / ROS 2 Jazzy,
# aarch64) on this amd64 machine, and optionally upload it to the robot.
#
#   krabi_cross.sh sysroot          sync the target sysroot (headers/libs/ROS) from the Pi
#   krabi_cross.sh image            (re)build the docker build image
#   krabi_cross.sh build [ARGS]     cross-build; ARGS go to `colcon build` (e.g. --packages-select goal_strategy)
#   krabi_cross.sh upload           rsync install_aarch64/ to the Pi's ~/krabi_ws/install
#   krabi_cross.sh build-upload [ARGS]
#   krabi_cross.sh clean            remove build_aarch64/ install_aarch64/ log_aarch64/
#   krabi_cross.sh shell            shell inside the build container (debugging)
#
# Configuration (environment variables):
#   KRABI_RASPI5_HOST      user@host of the Pi                    (default ubuntu@172.16.14.82)
#   KRABI_PI_WS            workspace path on the Pi               (default /home/<user>/krabi_ws)
#   KRABI_BUILD_TYPE       CMAKE_BUILD_TYPE                       (default Release)
#   KRABI_CROSS_SKIP       packages not built                     (default "slam_gmapping openslam_gmapping")
#   KRABI_UPLOAD_DELETE=1  make the upload delete files on the Pi that are not in the build
#   KRABI_CROSS_CACHE      sysroot + ccache location              (default ~/.cache/krabi_cross)
set -eo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WS="$(dirname "$HERE")"                       # host workspace (contains src/)
PI_HOST="${KRABI_RASPI5_HOST:-ubuntu@172.16.14.82}"
PI_WS="${KRABI_PI_WS:-/home/${PI_HOST%%@*}/krabi_ws}"
CACHE="${KRABI_CROSS_CACHE:-$HOME/.cache/krabi_cross}"
SYSROOT="$CACHE/sysroot"
IMAGE="krabi-cross:noble"
SKIP="${KRABI_CROSS_SKIP-slam_gmapping openslam_gmapping}"
SSH_OPTS=(-o BatchMode=yes -o ConnectTimeout=5)

die() { echo "krabiCross: $*" >&2; exit 1; }
log() { echo -e "\033[1;34m[krabiCross]\033[0m $*"; }

sync_sysroot() {
    log "Syncing sysroot from $PI_HOST into $SYSROOT (first run: ~2 GB)"
    ssh "${SSH_OPTS[@]}" "$PI_HOST" true || die "cannot reach $PI_HOST"
    mkdir -p "$SYSROOT"
    # -R keeps the full source path below $SYSROOT. Only what is needed to compile & link.
    rsync -aR --delete --info=progress2 -e "ssh ${SSH_OPTS[*]}" \
        --exclude='/usr/lib/aarch64-linux-gnu/dri' \
        --exclude='/usr/lib/aarch64-linux-gnu/gstreamer-1.0' \
        --exclude='/usr/lib/aarch64-linux-gnu/perl*' \
        --exclude='/usr/lib/aarch64-linux-gnu/*.a' \
        "$PI_HOST":/opt/ros/jazzy \
        "$PI_HOST":/usr/include \
        "$PI_HOST":/usr/lib/aarch64-linux-gnu \
        "$PI_HOST":/usr/local/include \
        "$PI_HOST":/usr/local/lib \
        "$PI_HOST":/etc/alternatives \
        "$PI_HOST":/usr/share/pkgconfig \
        "$PI_HOST":/usr/share/eigen3 \
        "$PI_HOST":/usr/share/opencv4 \
        "$PI_HOST":/usr/share/cmake-3.28 \
        "$PI_HOST":/usr/lib/python3/dist-packages/numpy/core/include \
        "$SYSROOT"/ 2>&1 | tr '\r' '\n' | sed '/^\s*$/d' | tail -n 2
    # /lib -> usr/lib like on a real Ubuntu 24.04
    [ -e "$SYSROOT/lib" ] || ln -s usr/lib "$SYSROOT/lib"
    # Absolute symlinks (e.g. /usr/lib/foo.so -> /lib/aarch64-linux-gnu/foo.so.1) would point into the
    # HOST's filesystem when read by the cross-linker: make them relative.
    python3 -I - "$SYSROOT" <<'PY'
import os, sys
root = sys.argv[1]
fixed = 0
for dp, dns, fns in os.walk(root):
    for n in dns + fns:
        p = os.path.join(dp, n)
        if not os.path.islink(p):
            continue
        t = os.readlink(p)
        if os.path.isabs(t) and os.path.lexists(root + t):
            os.unlink(p)
            os.symlink(os.path.relpath(root + t, dp), p)
            fixed += 1
print(f"  fixed {fixed} absolute symlinks")
PY
    date > "$SYSROOT/.synced"
    log "Sysroot ready."
}

ensure_sysroot() { [ -f "$SYSROOT/.synced" ] || sync_sysroot; }

build_image() {
    command -v docker >/dev/null || die "docker not found"
    log "Building docker image $IMAGE"
    # docker's configured DNS servers (e.g. corporate ones, unreachable off-VPN) can make apt hang:
    # probe them, and fall back to public DNS (apt is then run in a plain container and committed).
    if timeout 15 docker run --rm ubuntu:24.04 getent hosts archive.ubuntu.com >/dev/null 2>&1; then
        docker build -t "$IMAGE" "$HERE"
    else
        log "docker's default DNS does not answer: installing build dependencies with --dns ${KRABI_DNS:-8.8.8.8}"
        local c=krabi-cross-base-tmp
        docker rm -f "$c" >/dev/null 2>&1 || true
        docker run --name "$c" --dns "${KRABI_DNS:-8.8.8.8}" -v "$HERE/install_deps.sh":/install_deps.sh:ro \
            ubuntu:24.04 /install_deps.sh
        docker commit "$c" krabi-cross-base >/dev/null
        docker rm "$c" >/dev/null
        docker build -t "$IMAGE" --build-arg BASE_IMAGE=krabi-cross-base --build-arg DEPS=0 "$HERE"
    fi
}

ensure_image() { docker image inspect "$IMAGE" >/dev/null 2>&1 || build_image; }

# Run a command in the build container. Paths mirror the Pi's layout, so that the
# generated setup scripts / rpaths are valid once uploaded.
run_container() {
    local user_args=()
    # rootless docker: container root == host user. Rootful docker: avoid root-owned files.
    if ! docker info --format '{{.SecurityOptions}}' 2>/dev/null | grep -q rootless; then
        user_args=(--user "$(id -u):$(id -g)" -e HOME=/tmp)
    fi
    mkdir -p "$WS"/{build,install,log}_aarch64 "$CACHE/ccache"
    local tty_args=(); [ -t 0 ] && tty_args=(-it)
    docker run --rm "${tty_args[@]}" "${user_args[@]}" \
        -e KRABI_TARGET_WS="$PI_WS" -e KRABI_BUILD_TYPE="${KRABI_BUILD_TYPE:-Release}" \
        -e PYTHONDONTWRITEBYTECODE=1 \
        -v "$SYSROOT":/sysroot:ro \
        -v "$WS/src":"$PI_WS/src":ro \
        -v "$WS/build_aarch64":"$PI_WS/build" \
        -v "$WS/install_aarch64":"$PI_WS/install" \
        -v "$WS/log_aarch64":"$PI_WS/log" \
        -v "$CACHE/ccache":/ccache \
        -w "$PI_WS" \
        "$IMAGE" "$@"
}

do_build() {
    ensure_sysroot; ensure_image
    local skip_args=()
    [ -n "$SKIP" ] && skip_args=(--packages-skip $SKIP)
    log "Cross-building (${KRABI_BUILD_TYPE:-Release}) for aarch64 — output in $WS/install_aarch64"
    run_container /opt/container_build.sh "${skip_args[@]}" "$@"
}

do_upload() {
    [ -f "$WS/install_aarch64/setup.bash" ] || die "nothing to upload: run krabiCrossBuild first"
    ssh "${SSH_OPTS[@]}" "$PI_HOST" true || die "cannot reach $PI_HOST"
    local del=(); [ "${KRABI_UPLOAD_DELETE:-0}" = 1 ] && del=(--delete)
    log "Uploading install_aarch64/ -> $PI_HOST:$PI_WS/install/"
    # --inplace: the Pi's SD card is nearly full, avoid temporary copies.
    rsync -rlptz --inplace --no-owner --no-group "${del[@]}" --info=progress2,stats1 \
        -e "ssh ${SSH_OPTS[*]}" "$WS/install_aarch64/" "$PI_HOST:$PI_WS/install/"
    log "Done. Restart the robot services (or the RESTART button) to run the new build."
}

cmd="${1:-}"; [ $# -gt 0 ] && shift
case "$cmd" in
    sysroot)      sync_sysroot ;;
    image)        build_image ;;
    build)        do_build "$@" ;;
    upload)       do_upload ;;
    build-upload) do_build "$@"; do_upload ;;
    clean)        rm -rf "$WS"/{build,install,log}_aarch64 ;;
    shell)        ensure_sysroot; ensure_image; run_container bash ;;
    *)            sed -n '2,20p' "${BASH_SOURCE[0]}" | sed 's/^# \?//'; [ -z "$cmd" ] || exit 1 ;;
esac
