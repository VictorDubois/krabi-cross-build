# CMake toolchain file: cross-compile for Raspberry Pi 5 (aarch64, Ubuntu 24.04)
# using a sysroot rsynced from the robot (mounted at /sysroot).
set(CMAKE_SYSTEM_NAME Linux)
set(CMAKE_SYSTEM_PROCESSOR aarch64)

set(CMAKE_SYSROOT /sysroot)
set(CMAKE_C_COMPILER   aarch64-linux-gnu-gcc)
set(CMAKE_CXX_COMPILER aarch64-linux-gnu-g++)

# Search target things (libs, headers, cmake packages) in the sysroot only,
# but run build tools (python, protoc, ...) from the host.
# (+ the workspace's own install prefix: it is a *target* prefix that does not live under /sysroot)
set(CMAKE_FIND_ROOT_PATH /sysroot $ENV{KRABI_TARGET_WS}/install)
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)

# Let the linker resolve the transitive shared-library deps of the sysroot libs
# (their DT_NEEDED entries) from the sysroot itself.
# --allow-shlib-undefined: a transitive dependency of a sysroot lib may be absent from the
# sysroot (e.g. libgdal -> libarmadillo, pulled in by OpenCV); it is resolved on the robot at run time.
set(CMAKE_EXE_LINKER_FLAGS_INIT    "-Wl,--allow-shlib-undefined -Wl,-rpath-link,/sysroot/opt/ros/jazzy/lib -Wl,-rpath-link,/sysroot/usr/lib/aarch64-linux-gnu -Wl,-rpath-link,/sysroot/usr/local/lib/aarch64-linux-gnu")
set(CMAKE_SHARED_LINKER_FLAGS_INIT "${CMAKE_EXE_LINKER_FLAGS_INIT}")
set(CMAKE_MODULE_LINKER_FLAGS_INIT "${CMAKE_EXE_LINKER_FLAGS_INIT}")

# Python extensions (rosidl_generator_py, ...) are built for the target
set(PYTHON_SOABI cpython-312-aarch64-linux-gnu CACHE STRING "")
set(Python3_INCLUDE_DIR /sysroot/usr/include/python3.12 CACHE PATH "")
set(Python3_LIBRARY /sysroot/usr/lib/aarch64-linux-gnu/libpython3.12.so CACHE FILEPATH "")

# Pi 5 = Cortex-A76 (armv8.2-a). Tuned, but still runs on any Pi 4/5.
set(CMAKE_C_FLAGS_INIT   "-mcpu=cortex-a76")
set(CMAKE_CXX_FLAGS_INIT "-mcpu=cortex-a76")
