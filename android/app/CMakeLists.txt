cmake_minimum_required(VERSION 3.22.1)

# Name of the shared library (.so) that will be built
project(native_add)

# Add our C source file
add_library(
  native_add        # Library name → produces libnative_add.so
  SHARED            # Build as a shared library
  ../../native/native_add.c   # Path to our C file (relative to this CMakeLists.txt)
)
