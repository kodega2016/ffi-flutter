#!/bin/bash
# Compiles our C file into a static archive for iOS (arm64 + simulator)

set -e

SRC="../../native/native_add.c"
OUT_DIR="$BUILT_PRODUCTS_DIR"

# Compile for the target architecture Xcode is currently building
clang \
  -arch $ARCHS \
  -isysroot $SDKROOT \
  -fvisibility=default \
  -c "$SRC" \
  -o "$OUT_DIR/native_add.o"

ar rcs "$OUT_DIR/libnative_add.a" "$OUT_DIR/native_add.o"