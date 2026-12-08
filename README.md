# Blender for iPhone and iPad

[![Build](https://github.com/ReiAyanami0/Blender-IOS/actions/workflows/build.yml/badge.svg)](https://github.com/ReiAyanami0/Blender-IOS/actions/workflows/build.yml)

Blender itself, built as a native iOS app. It has the same interface as Blender on a
computer, so everything you already know still works: the same menus, editors,
shortcuts and Python add-ons. This is not a web page in an app and not a "lite"
version.

This is an unofficial build. It is not made or supported by the Blender Foundation.

## Download

**[Download Blender.ipa](../../releases/latest/download/Blender.ipa)** from the
[latest release](../../releases/latest).

- Requires **iOS 26 or later** (iPhone or iPad).
- The file is unsigned: you install it yourself with your own Apple ID (see below).
- An iPad, or a recent iPhone with 8 GB of memory, is recommended for real scenes.

## Install

Apple only lets you run apps from the App Store or apps you sign yourself. Any free
Apple ID can sign an app for your own device.

1. On a computer, install [Sideloadly](https://sideloadly.io) (Windows or Mac) or
   [AltStore](https://altstore.io).
2. Connect your iPhone or iPad with a cable and open the downloaded `Blender.ipa` in it.
3. Sign in with your Apple ID when asked, and start the install.
4. On the device, open **Settings → General → VPN & Device Management**, tap your
   Apple ID and tap **Trust**.
5. If iOS asks for it, turn on **Settings → Privacy & Security → Developer Mode** and
   restart the device.

With a free Apple ID the app stops opening after 7 days: install it again the same
way (your files are kept). A paid Apple developer account makes it last a year.

### If it does not open

- **"Untrusted Developer"**: trust your Apple ID in **Settings → General → VPN & Device
  Management** (step 4).
- **"Developer Mode Required"**: turn it on in **Settings → Privacy & Security**, then
  restart the device.
- **It opened before, and now it closes right away**: the 7 days of a free Apple ID are
  over. Install it again; your files are kept.
- **"This app cannot be installed because its integrity could not be verified"**: the
  download was cut short. Download `Blender.ipa` again.

### If it closes while rendering a heavy scene

iOS stops an app that uses more memory than it allows. The app asks iOS for its higher
memory limit, but iOS only grants it if the Apple ID that signed the app has it turned on
for this app, and Sideloadly does not do that.

1. To see your limit, open the **Files** app, **On My iPhone → Blender → Blender-memory.txt**.
   Each time Blender starts, or iOS warns it about memory, it writes a line there. A
   `limit` of about 3,000 MB means the higher limit is not on.
2. To turn it on with a free Apple ID: install the app with
   [AltStore](https://altstore.io) 2.2 or later, which can ask Apple for it. Or keep the
   install you have and use [GetMoreRam](https://github.com/LiveContainer/LiveContainer/discussions/388)
   with the same Apple ID: **App IDs → Refresh →** pick Blender **→ Add Increased Memory
   Limit**, then install Blender again.
3. Meanwhile, a scene uses less memory with a smaller render size (**Output → Format →
   %**) and smaller textures (**Render → Simplify → Texture Limit**).

To tell a memory stop from a bug, look in **Settings → Privacy & Security → Analytics &
Improvements → Analytics Data**: a recent `JetsamEvent` file means iOS stopped it for
memory; a `Blender-…` file is a crash, which you can attach to a
[bug report](../../issues/new?template=bug_report.md).

## Using it with your fingers

The interface is the desktop one, and touch works like a laptop trackpad:

| Gesture                  | Does the same as                          |
| ------------------------ | ----------------------------------------- |
| Tap                      | Left click                                |
| Drag with one finger     | Click and drag (select, move sliders)     |
| Touch and hold           | Right click (menus)                       |
| Drag with two fingers    | Trackpad scroll: orbits the 3D view, scrolls lists |
| Pinch                    | Zoom                                      |

An Apple Pencil, a Bluetooth keyboard, and a mouse or trackpad also work, so on an
iPad it can be used exactly like Blender on a computer.

Your `.blend` files are in the app's folder in the **Files** app.

## How it is built

The app is built from source on GitHub's Intel Mac machines by
[`.github/workflows/build.yml`](.github/workflows/build.yml), with nothing changed in
Blender's interface:

1. [`scripts/get-source.sh`](scripts/get-source.sh) downloads Blender's source code
   (Blender 5.2 with its iOS version) from this repository's
   [source release](../../releases/tag/source), and Blender's ready-made libraries from
   Blender's server.
2. Any fixes in [`patches/`](patches) are applied.
3. [`scripts/intel-host-libs.sh`](scripts/intel-host-libs.sh) prepares the Mac libraries
   for an Intel Mac. The build also compiles a few helper programs that run on the Mac
   itself, and Blender 5 only ships Mac libraries for Apple chips.
4. CMake makes an Xcode project and `xcodebuild` compiles Blender for `iphoneos`
   (arm64, iPhone and iPad).
5. [`scripts/package-ipa.sh`](scripts/package-ipa.sh) checks the app (architecture,
   linked libraries, bundled Python scripts and fonts) and packs it as `Blender.ipa`.
6. The `.ipa` is posted on the [latest release](../../releases/latest).

The first build took about 2 hours 30 minutes on GitHub's 4-core Intel Mac. Later builds
reuse a cache of compiled files and take about 45 minutes.

To build it yourself you need a Mac with Xcode 26. On an Intel Mac, first run
`scripts/intel-host-libs.sh blender host-libs "$(command -v python3.13)"` after
`get-source.sh`.

```sh
scripts/get-source.sh blender
ios_dev="$(dirname "$(xcrun --sdk iphoneos --show-sdk-path)")"
cmake -G Xcode -S blender -B build -DCMAKE_SYSTEM_NAME=iOS \
  -DWITH_APPLE_CROSSPLATFORM=ON -DAPPLE_TARGET_DEVICE=ios \
  -DCMAKE_FIND_ROOT_PATH="$ios_dev;$(dirname "$ios_dev");$PWD/blender/lib/ios_arm64"
xcodebuild -project build/Blender.xcodeproj -scheme blender \
  -configuration Release -sdk iphoneos build
scripts/package-ipa.sh build dist/Blender.ipa
```

## Credits and license

- [Blender](https://www.blender.org), including its iOS version and its ready-made
  iOS libraries, by the Blender Foundation and the Blender authors.

Blender is free software under the GNU General Public License, version 3 or later.
This repository and the app are under the same license: see [LICENSE](LICENSE).
The Blender source code the app is built from is on the
[source release](../../releases/tag/source) of this repository.
