#!/usr/bin/env bash
# Downloads the Blender iOS source and its prebuilt libraries.
#   scripts/get-source.sh <destination folder>
#
# The source is Blender's iOS port (branch ios-new of salmazov/blender-ios), pinned to one
# commit. The libraries are Blender's own prebuilt ones for iOS (lib/ios_arm64) and for the
# Mac that builds it (lib/macos_arm64), at the revisions that commit pins.
set -euo pipefail

src="$1"
repo="${BLENDER_REPO:?}"
ref="${BLENDER_REF:?}"

GIT_LFS_SKIP_SMUDGE=1 git clone --filter=blob:none --no-checkout --depth 1 \
  --single-branch --branch "${BLENDER_BRANCH:-ios-new}" "$repo" "$src"
git -C "$src" fetch --no-tags --depth 1 origin "$ref"
test "$(git -C "$src" rev-parse FETCH_HEAD)" = "$ref"
GIT_LFS_SKIP_SMUDGE=1 git -C "$src" checkout --quiet --detach FETCH_HEAD
git -C "$src" lfs install --local --skip-smudge

# The large files are the same as in Blender's own repository: take them from there first,
# then from the fork for anything only it has.
git -C "$src" -c lfs.url=https://projects.blender.org/blender/blender.git/info/lfs lfs pull ||
  echo "::warning::some large files are not on projects.blender.org, trying the fork"
git -C "$src" lfs pull

# These submodules are marked "update = none": --checkout is needed.
GIT_LFS_SKIP_SMUDGE=0 git -C "$src" submodule update --init --checkout --depth 1 \
  lib/ios_arm64 lib/macos_arm64
for lib in ios_arm64 macos_arm64; do
  git -C "$src/lib/$lib" lfs pull
  echo "lib/$lib: $(git -C "$src/lib/$lib" rev-parse HEAD), $(du -sh "$src/lib/$lib" | cut -f1)"
done

# Git keeps a second copy of every large file: the checked-out one is enough.
rm -rf "$src/.git/lfs/objects" "$src/.git/modules/lib/ios_arm64/lfs/objects" \
  "$src/.git/modules/lib/macos_arm64/lfs/objects"

echo "Blender iOS source: $(git -C "$src" log -1 --format='%H %cd %s')"
grep -E '^#define BLENDER_VERSION(_PATCH|_CYCLE)? ' "$src/source/blender/blenkernel/BKE_blender_version.h"
