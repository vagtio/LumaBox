<p align="center">
  <img src="icon.png" width="128" height="128" alt="LumaBox icon">
</p>

<h1 align="center">LumaBox</h1>

<p align="center"><strong>A fast, native macOS player for TVBox sources.</strong></p>

<p align="center">
  <img alt="Platform" src="https://img.shields.io/badge/platform-macOS%2015%2B%20arm64-1c1c1e">
  <img alt="Swift" src="https://img.shields.io/badge/SwiftUI%20·%20AVKit%20·%20libmpv-native-0A84FF">
  <img alt="Package size" src="https://img.shields.io/badge/package-~130%20MB-2dd4bf">
  <img alt="License" src="https://img.shields.io/badge/license-GPL--3.0-8e8e93">
</p>

LumaBox plays video from TVBox subscriptions: Discover, multi-source search, catalog browsing, playback, history, favorites and offline downloads. Prebuilt DMG/ZIP packages are on the GitHub Releases page.

## Features

- **Discover**: Douban hot movies, TV shows and variety; clicking a cover searches all subscribed sources directly.
- **Search**: concurrent source lanes (QuickJS JavaScript in-process, shared Python host on macOS, JAR plugins, CMS APIs), warm-source priority, 22 s search cap and 5-minute result cache.
- **Sources**: TVBox JSON / M3U / TXT subscriptions, catalogs, search, source health and automatic cooldowns.
- **Player**: native Mac window, AVPlayer/libmpv, HLS, PiP, subtitles, audio tracks, speed, skip intro/outro, fill-window and aspect-ratio options.
- **Library**: playback history, favorites and offline downloads.
- **Optional runtimes**: JavaScript/Python spider support installed on demand; Node 22+/Python 3.12 is used when available.
- **Privacy**: no account, no iCloud sync, no announcements, no update checks, no telemetry.

## Download and use

1. Download `LumaBox-1.0-macOS-arm64.dmg` (or `.zip`) from [Releases](https://github.com/vagtio/LumaBox/releases).
2. Drag `LumaBox.app` to **Applications**.
3. First launch: right-click `LumaBox.app` → **Open**. If macOS blocks it, run:
   ```bash
   xattr -dr com.apple.quarantine /Applications/LumaBox.app
   ```
4. Open **Sources** and add a TVBox JSON / M3U / TXT subscription URL.
5. Browse **Discover**, or click any cover to search all sources.
6. Optional runtimes can be installed from **Settings → Optional Runtimes**.

Requires macOS 15+ on Apple Silicon (arm64).

## Build

Requirements: macOS 15+ arm64, Xcode Command Line Tools, Swift 6, JDK 21 with `jlink`, `git`, `python3` and `pkg-config`.

```bash
# 1. Build static libraries (cached under ~/Library/Caches/tvbox-*)
Scripts/build-apple-ffmpeg.sh
Scripts/build-apple-libass.sh
MPV_SLICES=macos-arm64 Scripts/build-apple-mpv.sh

# 2. Package the app over an existing LumaBox.app template bundle
SDK=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk \
JDK_HOME=/path/to/jdk-21/Contents/Home \
SOURCE_APP=/path/to/template/LumaBox.app \
APP=/path/to/output/LumaBox.app \
bash Scripts/build-lite.sh

# 3. Run
open "/Applications/LumaBox.app"
```

`build-lite.sh` builds the `LumaBox` product with `-Osize`, strips the binary, thins `Assets.car`, slims JavaHost/JRE and runtime payloads, packages current host scripts, regenerates the icon and ad-hoc signs the app. On recent Command Line Tools use the `MacOSX26.5.sdk` path above; newer SDKs require Xcode's SwiftUI macro plugin.

## Project layout

```text
App/                    SwiftUI macOS app (views, player, settings, bridges)
Sources/
  LumaBoxCore/          Search, detail, playback, subscriptions, plugin hosts, caches
  LumaBoxData/          Shared data models
  TVMedia/              FFmpeg wrapper
  TVMPV/                libmpv wrapper
  LumaBoxProbe/         Debug probe tool
Runtime/
  JavaHost/             Java plugin host (tvbox.runtime compatibility)
  ScriptHost/, NodeHost/, PythonHost/
Vendor/                 QuickJS, DEX, SMB, FFmpeg/libmpv patches
Config/macOS/           macOS icon source assets
Scripts/                build-lite.sh, build-apple-*.sh, make-lite-icon.swift
Package.swift
```

## Data locations

| Purpose | Path |
| --- | --- |
| App data | `~/Library/Application Support/com.lumabox.macos` |
| Plugin/cache data | `~/Library/Application Support/com.lumabox.data` |
| Downloads | `~/Library/Application Support/com.lumabox.macos/Downloads` |
| Optional runtimes | `~/Library/Application Support/com.lumabox.macos/OptionalRuntimes` |

## Credits

Built with reference to TVBox/FongMi, AVBox, IINA/VLC, OkHttp/Happy Eyeballs, mpv/FFmpeg/libass, QuickJS, unidbg/Unicorn/Keystone/Capstone, and the original Yingxia project (GPL-3.0; see `LICENSE`).

## Limitations

- Packaging targets macOS `arm64` only.
- Ad-hoc signed builds may need right-click → Open on first launch.
- Third-party `spider.jar` compatibility depends on each plugin.
- JavaHost keeps the `tvbox.runtime` package name for plugin compatibility.
