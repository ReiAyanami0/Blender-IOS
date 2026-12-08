#!/usr/bin/env bash
# Gets the Blender source code the app is built from, and Blender's ready-made libraries.
#
# - Source: this repository's own copy, Blender-source.tar.xz on the "source" release
#   (made by .github/workflows/source.yml), checked against the SHA-256 in
#   scripts/source.sha256.
# - Libraries: lib/ios_arm64 (built for iPhone and iPad) and lib/macos_arm64 (used for
#   the helper programs that run on the Mac during the build), from Blender's server, at
#   the versions listed in the source's LIBRARIES.txt.
#
# Usage: get-source.sh <folder>
# SOURCE_URL can point to another copy of the archive.
set -euo pipefail

src="$1"
here="$(cd "$(dirname "$0")" && pwd)"
sha256="$(tr -d ' \n' < "$here/source.sha256")"
url="${SOURCE_URL:-https://github.com/ReiAyanami0/Blender-IOS/releases/download/source/Blender-source.tar.xz}"
archive="$(mktemp -d)/Blender-source.tar.xz"

curl -fL --retry 4 --no-progress-meter -o "$archive" "$url"
echo "$sha256  $archive" | shasum -a 256 -c -
mkdir -p "$src"
tar -xJf "$archive" -C "$src" --strip-components 1
rm -f "$archive"

while read -r name lib_url commit; do
  dir="$src/lib/$name"
  rm -rf "$dir"
  git init -q "$dir"
  git -C "$dir" remote add origin "$lib_url"
  git -C "$dir" fetch -q --no-tags --depth 1 origin "$commit"
  GIT_LFS_SKIP_SMUDGE=1 git -C "$dir" checkout -q --detach FETCH_HEAD
  git -C "$dir" lfs install --local --skip-smudge >/dev/null
  git -C "$dir" lfs pull
  rm -rf "$dir/.git/lfs/objects" # The files are checked out: Git's copy is not needed.
  echo "lib/$name: $(git -C "$dir" rev-parse --short HEAD), $(du -sh "$dir" | cut -f1)"
done < "$src/LIBRARIES.txt"

echo "Blender source: $(cat "$src/SOURCE_COMMIT.txt")"
grep -E '^#define BLENDER_VERSION(_PATCH|_CYCLE)? ' "$src/source/blender/blenkernel/BKE_blender_version.h"
