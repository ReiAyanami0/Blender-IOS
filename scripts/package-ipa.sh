#!/usr/bin/env bash
# Puts the built Blender.app in an unsigned .ipa, after checking that it is complete.
#   scripts/package-ipa.sh <build folder> <output .ipa>
#
# iOS installs only signed apps: the .ipa is signed while installing it (Sideloadly,
# AltStore…), which signs the app and everything inside it.
set -euo pipefail

build="$1"
mkdir -p "$(dirname "$2")"
ipa="$(cd "$(dirname "$2")" && pwd)/$(basename "$2")"

app="$(find "$build" -type d -name Blender.app -path '*iphoneos*' -prune | head -n 1)"
[[ -n "$app" ]] || app="$(find "$build" -type d -name Blender.app -prune | head -n 1)"
[[ -n "$app" ]] || { echo "::error::no Blender.app in $build"; exit 1; }
echo "App: $app ($(du -sh "$app" | cut -f1))"

binary="$app/$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$app/Info.plist")"
[[ -f "$binary" ]] || { echo "::error::the app has no executable ($binary)"; exit 1; }
lipo -info "$binary"
lipo -archs "$binary" | grep -qw arm64 || { echo "::error::the executable is not arm64"; exit 1; }
# Built for iOS devices: LC_BUILD_VERSION platform 2 (IOS).
otool -l "$binary" | grep -A4 LC_BUILD_VERSION | grep -q 'platform 2' ||
  { echo "::error::the executable is not built for iOS devices"; otool -l "$binary" | grep -A4 LC_BUILD_VERSION; exit 1; }

for key in CFBundleIdentifier CFBundleDisplayName CFBundleShortVersionString MinimumOSVersion UIDeviceFamily; do
  printf '%s: %s\n' "$key" "$(/usr/libexec/PlistBuddy -c "Print :$key" "$app/Info.plist" 2>/dev/null | tr -s ' \n' ' ')"
done

# Every library the executable loads must be in the app or in iOS itself.
rpaths=()
while read -r path; do path="${path//@executable_path/$app}"; rpaths+=("${path//@loader_path/$app}"); done < <(
  otool -l "$binary" | awk '/cmd LC_RPATH/{getline; getline; print $2}')
missing=0
while read -r dep; do
  case "$dep" in
    /System/* | /usr/lib/*) ;;
    @rpath/*)
      found=0
      for dir in ${rpaths[@]+"${rpaths[@]}"}; do
        [[ -e "$dir/${dep#@rpath/}" ]] && found=1 && break
      done
      ((found)) || { echo "::error::$dep is loaded but not in the app"; missing=1; }
      ;;
    @executable_path/*) [[ -e "$app/${dep#@executable_path/}" ]] || { echo "::error::$dep is missing"; missing=1; } ;;
    *) echo "::error::$dep is loaded from outside the app"; missing=1 ;;
  esac
done < <(otool -L "$binary" | tail -n +2 | awk '{print $1}')
((missing == 0)) || exit 1
echo "Libraries: $(otool -L "$binary" | tail -n +2 | wc -l | tr -d ' ') loaded, all found"

# Blender's own files: the Python scripts that make its interface, and its fonts.
for wanted in '*/scripts/startup/bl_ui' '*/scripts/modules/bpy' '*/datafiles/fonts'; do
  found="$(find "$app" -type d -path "$wanted" -print -quit)"
  [[ -n "$found" ]] || { echo "::error::${wanted#\*/} is not in the app"; exit 1; }
  echo "Found ${found#$app/}"
done

stage="$(mktemp -d)"
mkdir -p "$stage/Payload"
ditto "$app" "$stage/Payload/Blender.app"
rm -f "$ipa"
(cd "$stage" && zip -qry "$ipa" Payload)
rm -rf "$stage"
ls -l "$ipa"
