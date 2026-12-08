#!/usr/bin/env bash
# Lets an Intel Mac build Blender for iOS.
#
# Besides the app itself, the build compiles a few helper programs that run on the Mac
# during the build (makesdna, makesrna, msgfmt, datatoc, shader_tool). They are built
# against Blender's Mac libraries, and Blender 5 only has those for Apple chips
# (lib/macos_arm64). So on an Intel Mac this script:
#
#   1. builds, for Intel, the libraries these programs link with (fmt, zstd, TBB), at the
#      versions Blender uses, from the same source archives;
#   2. makes lib/macos_x64, the folder the Intel build looks in: those three point to the
#      Intel builds, and every other folder points to lib/macos_arm64, whose headers are
#      the same on both kinds of Mac;
#   3. replaces lib/macos_arm64's Python, which only runs on Apple chips, with a launcher
#      of an Intel Python of the same version: the build runs it to write a few files.
#
# Usage: intel-host-libs.sh <Blender source> <folder for the Intel libraries> <python>
set -euo pipefail

src="$1"
out="$2"
python="$3"
arm="$src/lib/macos_arm64"
x64="$src/lib/macos_x64"
jobs="$(sysctl -n hw.ncpu)"
work="$(mktemp -d)"
mkdir -p "$out"

test -d "$arm/python" || { echo "::error::$arm is missing"; exit 1; }

common=(
  -DCMAKE_BUILD_TYPE=Release
  -DCMAKE_OSX_ARCHITECTURES=x86_64
  -DCMAKE_OSX_DEPLOYMENT_TARGET=11.2
  -DCMAKE_POSITION_INDEPENDENT_CODE=ON
  -DCMAKE_INSTALL_LIBDIR=lib
  -DBUILD_SHARED_LIBS=OFF
)

# fetch <name> <url> <sha256|md5> <hash>: downloads and unpacks into $work/<name>.
fetch() {
  local file="$work/$1.tar.gz"
  local sum
  curl -fsSL --retry 4 -o "$file" "$2"
  if [ "$3" = md5 ]; then
    sum="$(md5 -q "$file")"
  else
    sum="$(shasum -a 256 "$file" | cut -d' ' -f1)"
  fi
  [ "$sum" = "$4" ] || { echo "::error::$1: the download does not match its checksum"; exit 1; }
  mkdir -p "$work/$1"
  tar -xzf "$file" -C "$work/$1" --strip-components 1
}

# build <name> <cmake source folder> <cmake options...>: installs into $out/<name>.
build() {
  local name="$1" dir="$2"
  shift 2
  cmake -S "$dir" -B "$work/$name-build" "${common[@]}" \
    -DCMAKE_INSTALL_PREFIX="$out/$name" "$@" >"$work/$name.log" 2>&1 &&
    cmake --build "$work/$name-build" -j "$jobs" >>"$work/$name.log" 2>&1 &&
    cmake --install "$work/$name-build" >>"$work/$name.log" 2>&1 ||
    { tail -n 60 "$work/$name.log"; echo "::error::building $name for Intel failed"; exit 1; }
  touch "$out/$name/.done"
}

# Same versions and archives as build_files/build_environment/cmake/versions.cmake.
if [ ! -e "$out/fmt/.done" ]; then
  fetch fmt https://github.com/fmtlib/fmt/archive/refs/tags/12.1.0.tar.gz \
    sha256 ea7de4299689e12b6dddd392f9896f08fb0777ac7168897a244a6d6085043fea
  build fmt "$work/fmt" -DFMT_TEST=OFF -DFMT_DOC=OFF
fi
if [ ! -e "$out/zstd/.done" ]; then
  fetch zstd https://github.com/facebook/zstd/releases/download/v1.5.7/zstd-1.5.7.tar.gz \
    sha256 eb33e51f49a15e023950cd7825ca74a4a2b43db8354825ac24fc1b7ee09e6fa3
  build zstd "$work/zstd/build/cmake" -DZSTD_BUILD_PROGRAMS=OFF -DZSTD_BUILD_TESTS=OFF \
    -DZSTD_BUILD_SHARED=OFF -DZSTD_BUILD_STATIC=ON
fi
if [ ! -e "$out/tbb/.done" ]; then
  fetch tbb https://github.com/uxlfoundation/oneTBB/archive/refs/tags/v2022.3.0.tar.gz \
    md5 2b242c465b194ac8e1451ea1354873ae
  # Static, so the helper programs do not need to find a TBB library when they run.
  build tbb "$work/tbb" -DTBB_TEST=OFF -DTBB_STRICT=OFF -DTBB_DISABLE_HWLOC_AUTOMATIC_SEARCH=ON \
    -DTBBMALLOC_PROXY_BUILD=OFF
fi
for lib in "$out"/fmt/lib/libfmt.a "$out"/zstd/lib/libzstd.a "$out"/tbb/lib/libtbb.a; do
  echo "$(basename "$lib"): $(lipo -archs "$lib")"
done

# lib/macos_x64: the Intel libraries, and lib/macos_arm64 for everything else.
rm -rf "$x64"
mkdir -p "$x64"
for path in "$arm"/*; do
  ln -s "../macos_arm64/$(basename "$path")" "$x64/$(basename "$path")"
done
for name in fmt zstd tbb; do
  ln -sfn "$out/$name" "$x64/$name"
done
echo "lib/macos_x64: $(find "$x64" -maxdepth 1 -type l | wc -l | tr -d ' ') folders"

# Python: an Intel one of the same version, in place of the Apple-chip one.
version="$("$python" -c 'import sys; print("%d.%d" % sys.version_info[:2])')"
found=0
for exe in "$arm"/python/bin/python3.*; do
  case "$exe" in *-config) continue ;; esac
  if [ "$(basename "$exe")" != "python$version" ]; then
    echo "::warning::$(basename "$exe") is launched with Python $version"
  fi
  rm -f "$exe"
  printf '#!/bin/sh\nexec "%s" "$@"\n' "$python" >"$exe"
  chmod +x "$exe"
  found=1
  echo "$(basename "$exe") now runs: $("$exe" --version)"
done
test "$found" = 1 || { echo "::error::no Python found in $arm/python/bin"; exit 1; }
rm -rf "$work"
