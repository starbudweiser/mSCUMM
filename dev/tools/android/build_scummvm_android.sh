#!/bin/zsh
# Cross-compile ScummVM 2026.4.0 en libscummvm.so (arm64-v8a) pour Huion Note E (Android 15, API 31+).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
BUILD="$ROOT/dev/work/build-android-arm64"

export ANDROID_SDK_ROOT="${ANDROID_SDK_ROOT:-$HOME/Library/Android/sdk}"
export ANDROID_NDK_ROOT="${ANDROID_NDK_ROOT:-$ANDROID_SDK_ROOT/ndk/27.2.12479018}"
TOOLCHAIN="$ANDROID_NDK_ROOT/toolchains/llvm/prebuilt/darwin-x86_64/bin"

if [ ! -x "$TOOLCHAIN/aarch64-linux-android31-clang++" ]; then
  echo "Erreur : toolchain NDK arm64 introuvable dans $TOOLCHAIN" >&2
  exit 1
fi

export PATH="$TOOLCHAIN:$PATH"
export CC="$TOOLCHAIN/aarch64-linux-android31-clang"
export CXX="$TOOLCHAIN/aarch64-linux-android31-clang++"
export AR="$TOOLCHAIN/llvm-ar"
export RANLIB="$TOOLCHAIN/llvm-ranlib"
export STRIP="$TOOLCHAIN/llvm-strip"

DEPS_REL="../android-deps/arm64-v8a"
mkdir -p "$BUILD"
cd "$BUILD"

if [ -d "$DEPS_REL/lib" ]; then
  export PKG_CONFIG_LIBDIR="$DEPS_REL/lib/pkgconfig"
  export CPPFLAGS="${CPPFLAGS:-} -I$DEPS_REL/include"
  export LDFLAGS="${LDFLAGS:-} -L$DEPS_REL/lib"
fi

if [ ! -f config.mk ] || [ "${RECONFIGURE:-0}" = "1" ]; then
  EXTRA_AUDIO=()
  if [ -d "$DEPS_REL/lib" ]; then
    EXTRA_AUDIO=(
      --with-ogg-prefix="$DEPS_REL"
      --with-vorbis-prefix="$DEPS_REL"
      --with-flac-prefix="$DEPS_REL"
      --with-mad-prefix="$DEPS_REL"
    )
  fi
  ../../../SCUMMVM/configure \
    --host=android-arm64-v8a \
    --enable-release \
    --disable-debug \
    --disable-Werror \
    --disable-cloud \
    --disable-discord \
    --disable-libcurl \
    --disable-sdlnet \
    "${EXTRA_AUDIO[@]}"
fi

if [ "${CONFIGURE_ONLY:-0}" = "1" ]; then
  exit 0
fi

make -j8 libscummvm.so

# Copie libscummvm.so et libc++_shared.so dans le projet Android
JNI_OUT="$ROOT/android/app/src/main/jniLibs/arm64-v8a"
mkdir -p "$JNI_OUT"
cp -f "$BUILD/libscummvm.so" "$JNI_OUT/libscummvm.so"
"$STRIP" --strip-unneeded "$JNI_OUT/libscummvm.so" || true

LIBCPP="$ANDROID_NDK_ROOT/toolchains/llvm/prebuilt/darwin-x86_64/sysroot/usr/lib/aarch64-linux-android/libc++_shared.so"
if [ -f "$LIBCPP" ]; then
  cp -f "$LIBCPP" "$JNI_OUT/libc++_shared.so"
fi

echo "OK : $JNI_OUT/libscummvm.so ($(du -h "$JNI_OUT/libscummvm.so" | awk '{print $1}'))"
