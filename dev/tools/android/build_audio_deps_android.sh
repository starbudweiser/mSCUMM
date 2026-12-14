#!/bin/zsh
# Cross-compile static libogg, libvorbis, libFLAC, libmad for Android arm64-v8a (API 31).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
DEPS="$ROOT/dev/work/android-deps"
SRC="$DEPS/src"
PREFIX="$DEPS/arm64-v8a"

export ANDROID_SDK_ROOT="${ANDROID_SDK_ROOT:-$HOME/Library/Android/sdk}"
export ANDROID_NDK_ROOT="${ANDROID_NDK_ROOT:-$ANDROID_SDK_ROOT/ndk/27.2.12479018}"
TOOLCHAIN_FILE="$ANDROID_NDK_ROOT/build/cmake/android.toolchain.cmake"
TOOLCHAIN_BIN="$ANDROID_NDK_ROOT/toolchains/llvm/prebuilt/darwin-x86_64/bin"

mkdir -p "$SRC" "$PREFIX"

cmake_build() {
  local name="$1"
  local url="$2"
  local dir="$3"
  shift 3
  local tarball="$SRC/${name}.tar.gz"
  if [ ! -f "$tarball" ]; then
    echo ">>> Téléchargement $name..."
    curl -fsSL -L "$url" -o "$tarball"
  fi
  if [ ! -d "$SRC/$dir" ]; then
    tar -xzf "$tarball" -C "$SRC"
  fi
  local bdir="$DEPS/build-$name"
  rm -rf "$bdir"
  cmake -S "$SRC/$dir" -B "$bdir" \
    -DCMAKE_TOOLCHAIN_FILE="$TOOLCHAIN_FILE" \
    -DANDROID_ABI=arm64-v8a \
    -DANDROID_PLATFORM=android-31 \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="$PREFIX" \
    -DCMAKE_PREFIX_PATH="$PREFIX" \
    -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
    -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
    -DBUILD_SHARED_LIBS=OFF \
    "$@"
  cmake --build "$bdir" -j8
  cmake --install "$bdir"
}

# 1. libogg 1.3.5
if [ ! -f "$PREFIX/lib/libogg.a" ]; then
  cmake_build "libogg-1.3.5" \
    "https://downloads.xiph.org/releases/ogg/libogg-1.3.5.tar.gz" \
    "libogg-1.3.5" \
    -DBUILD_TESTING=OFF -DINSTALL_DOCS=OFF -DINSTALL_PKG_CONFIG_MODULE=ON
fi

# 2. libvorbis 1.3.7
if [ ! -f "$PREFIX/lib/libvorbisfile.a" ]; then
  cmake_build "libvorbis-1.3.7" \
    "https://downloads.xiph.org/releases/vorbis/libvorbis-1.3.7.tar.gz" \
    "libvorbis-1.3.7" \
    -DOGG_INCLUDE_DIR="$PREFIX/include" \
    -DOGG_LIBRARY="$PREFIX/lib/libogg.a"
fi

# 3. flac 1.4.3
if [ ! -f "$PREFIX/lib/libFLAC.a" ]; then
  local_flac_tar="$SRC/flac-1.4.3.tar.xz"
  if [ ! -f "$local_flac_tar" ]; then
    echo ">>> Téléchargement flac-1.4.3..."
    curl -fsSL -L "https://downloads.xiph.org/releases/flac/flac-1.4.3.tar.xz" -o "$local_flac_tar"
  fi
  if [ ! -d "$SRC/flac-1.4.3" ]; then
    tar -xJf "$local_flac_tar" -C "$SRC"
  fi
  rm -rf "$DEPS/build-flac"
  cmake -S "$SRC/flac-1.4.3" -B "$DEPS/build-flac" \
    -DCMAKE_TOOLCHAIN_FILE="$TOOLCHAIN_FILE" \
    -DANDROID_ABI=arm64-v8a \
    -DANDROID_PLATFORM=android-31 \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="$PREFIX" \
    -DCMAKE_PREFIX_PATH="$PREFIX" \
    -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
    -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
    -DBUILD_SHARED_LIBS=OFF \
    -DBUILD_PROGRAMS=OFF \
    -DBUILD_EXAMPLES=OFF \
    -DBUILD_TESTING=OFF \
    -DBUILD_DOCS=OFF \
    -DINSTALL_MANPAGES=OFF \
    -DWITH_OGG=ON \
    -DOGG_INCLUDE_DIR="$PREFIX/include" \
    -DOGG_LIBRARY="$PREFIX/lib/libogg.a"
  cmake --build "$DEPS/build-flac" -j8
  cmake --install "$DEPS/build-flac"
fi

# 4. libmad 0.16.4 (Tenacity CMake fork, clean arm64 support)
if [ ! -f "$PREFIX/lib/libmad.a" ]; then
  cmake_build "libmad-0.16.4" \
    "https://codeberg.org/tenacityteam/libmad/archive/0.16.4.tar.gz" \
    "libmad" \
    -DFPM_64BIT=ON
fi

echo "OK Android audio deps in $PREFIX/lib:"
ls -lh "$PREFIX/lib"/*.a
