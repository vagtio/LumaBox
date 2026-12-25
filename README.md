<p align="center">
  <img src="icon.png" width="128" height="128" alt="LumaBox icon">
</p>

<h1 align="center">LumaBox</h1>

<p align="center"><strong>A focused, fast, native macOS player for TVBox sources.</strong></p>

<p align="center">
  <img alt="Platform" src="https://img.shields.io/badge/platform-macOS%2015%2B%20arm64-1c1c1e">
  <img alt="Swift" src="https://img.shields.io/badge/SwiftUI%20·%20AVKit%20·%20libmpv-native-0A84FF">
  <img alt="Package size" src="https://img.shields.io/badge/package-~130%20MB-2dd4bf">
  <img alt="License" src="https://img.shields.io/badge/license-GPL--3.0-8e8e93">
</p>

LumaBox is a slimmed-down, rebranded macOS fork of Yingxia (映匣) built for one job: watching video from TVBox subscriptions. It removes the account, community, update, telemetry, sync and non-video features, cuts the app from ~578 MB to ~130 MB, and focuses on fast search, fast plugin startup, and fast playback start.

> [!NOTE]
> This is an unofficial lite fork. It does not connect to any service operated by the original project.

## Download and install

Ready-to-run packages are attached to the [v1.0 Release](https://github.com/vagtio/LumaBox/releases/tag/v1.0):

| Package | Size | Link |
| --- | ---: | --- |
| DMG installer (recommended) | 86 MB | [LumaBox-1.0-macOS-arm64.dmg](https://github.com/vagtio/LumaBox/releases/download/v1.0/LumaBox-1.0-macOS-arm64.dmg) |
| ZIP archive | 81 MB | [LumaBox-1.0-macOS-arm64.zip](https://github.com/vagtio/LumaBox/releases/download/v1.0/LumaBox-1.0-macOS-arm64.zip) |

### 安装运行说明（中文）

1. 打开 [Releases v1.0](https://github.com/vagtio/LumaBox/releases/tag/v1.0)，下载 `LumaBox-1.0-macOS-arm64.dmg`
2. 双击打开 DMG，将 **LumaBox.app** 拖入「应用程序 / Applications」文件夹
3. 首次启动：在「应用程序」中右键点击 LumaBox → **打开**，在系统提示中再次点「打开」
   （应用使用 ad-hoc 签名，未做 Apple 公证，因此首次会被 Gatekeeper 拦截）
4. 如果提示「已损坏，无法打开」或无法验证开发者，在终端执行：

   ```bash
   xattr -dr com.apple.quarantine /Applications/LumaBox.app
   ```

   然后重新打开应用
5. 打开应用后进入 **点播源**，点击添加订阅，输入你的 TVBox JSON / M3U / TXT 订阅地址
6. 在 **发现** 页浏览豆瓣热榜，点击任意封面会直接跳到搜索页并搜索全部来源
7. 如需 JavaScript / Python 蜘蛛源，在 **设置 → 可选运行时** 中点击安装（优先使用本机 Node 22+/Python 3.12）
8. 在 **设置 → 播放** 中可设置默认窗口大小、**默认填满窗口**、画质、字幕、倍速等

系统要求：**macOS 15 或更高版本，Apple Silicon（arm64）**。

SHA-256：

- DMG: `729c8044c93c57ae860812b31e6c579cdcbc0b5035b65cb6fbb062df83776f58`
- ZIP: `a43b0d215255d362fa5f96532bd7218b97cdca53b8bde4feec68fb5eab163faa`

### Install with DMG (English)

1. Download `LumaBox-1.0-macOS-arm64.dmg` from the [v1.0 Release](https://github.com/vagtio/LumaBox/releases/tag/v1.0).
2. Open the DMG and drag **LumaBox.app** to **Applications**.
3. On first launch, right-click **LumaBox** in Applications and choose **Open**, then confirm **Open** again (the build is ad-hoc signed, not notarized).
4. If macOS says the app is damaged or cannot be verified, run:

   ```bash
   xattr -dr com.apple.quarantine /Applications/LumaBox.app
   ```

5. Open **Sources** in the app and add a TVBox JSON / M3U / TXT subscription URL.
6. Open **Discover**, click a cover to search all sources directly, or browse **Sources**.
7. Install optional JavaScript/Python runtimes from **Settings → Optional Runtimes** if a source needs them.
8. Playback defaults (window size, **Fill Window by Default**, quality, subtitles, speed) live in **Settings → Playback**.

Requires **macOS 15+ on Apple Silicon (arm64)**.

## Features

| Area | What LumaBox does |
| --- | --- |
| Discover | Douban hot movies, TV shows and variety only; opens instantly with no TMDB carousel or worker fetches |
| Direct search | Clicking any cover searches all subscribed sources directly — no intermediate title page |
| Sources | Browse catalogs, search, switch sources, manage subscriptions |
| Library | Playback history, favorites, offline downloads |
| Detail page | Lines, episodes, synopsis, Douban match, caching, source switching |
| Player | Native Mac window, AVPlayer/libmpv, HLS, PiP, subtitles, audio tracks, speed, skip intro/outro |
| Window options | Default window size, **Fill Window by Default**, aspect ratio, float on top, playback info |
| Optional runtimes | JavaScript/Python spider support installed on demand; uses local Node 22+/Python 3.12 when available |
| Privacy | No account, no iCloud sync, no announcements, no update checks, no error/telemetry reporting |

### Removed from the original app

- Watch Now and Global Search sidebar entries (Discover and Sources remain)
- Music, Live TV, Manga, Novels, RSS, Cloud Files, Play On/DLNA
- Account, community notes, audience pages, supporters, contributors, feedback, Telegram links
- Announcements, in-app updates, Sparkle update checks, error reports, play stats reporting
- Trakt, iCloud sync, original TMDB Workers, metadata proxy, AI upscaling/voice extras

## Performance work

### Search

- Separate lanes for Java, JavaScript, Python, CatPawOpen (Node) and native/CMS API sources
- CMS/API search concurrency 12; Mac JAR plugin search width defaults to 50
- Search wall cap reduced from 35 s to 22 s; per-plugin search timeout 22 s
- Search slots release after 12 s so a slow source never blocks the rest of the batch
- Sources that time out at the wall cap are recorded and cooled down; repeated dead sources are skipped
- 5-minute on-disk search result reuse for identical keywords

### Detail page

- Detail answers cached on disk for 1 hour and shared while in flight
- Hovering a search result prefetches its detail after 140 ms
- Top 3 results are prefetched as soon as a search completes
- Title, poster, facts and synopsis render immediately from the list item; episodes/lines fill in when ready

### Playback start

- Plugin `play` request deadline cut from 60 s to 10 s
- Failed/timed-out line automatically falls back to the next line of the same source once
- First episode's playback URL for the active line is prefetched when the detail page opens or line changes (45 s cache)
- HLS opening budget 45 s → 8 s, hedged second request 10 s → 2.5 s
- Subsequent HLS playlist timeout 8 s → 5 s
- A line refused with 403/404 at position 0 switches immediately instead of re-requesting the same URL

### Plugin loading

- Spider initialization for one JAR archive runs concurrently (up to 6 sources instead of fully serial)
- Mac startup warms the JVM, shared plugin runtime, last-watched source and first 4 eligible JAR sources
- Background ahead-of-time class conversion converts up to 300 likely classes per archive and persists them
- JavaHost JRE and jar set are stripped/minimized; conversion cache lives under `~/Library/Application Support/com.lumabox.data/EmbeddedPlugins/Converted`

### Package size

| Component | Before | After | Change |
| --- | ---: | ---: | --- |
| App bundle | ~578 MB | **~130 MB** | Removed features, runtimes, assets; stripped |
| Main executable | 73 MB | **60 MB** | `-Osize` + strip |
| `Assets.car` | 17 MB | **2.6 MB** | `assetutil` thinning, SF Symbol fallback |
| JavaHost | 73 MB | **56 MB** | Stripped JRE + removed BC/SMB/WebDAV/Kotlin serialization jars |
| `RuntimePayloads.tar.xz` | 6.9 MB | **5.9 MB** | Pruned tests/headers/metadata, stripped Python `.so` |
| Localization bundle | 3.3 MB | **2.4 MB** | Dropped unused locales and non-viewing script assets |
| App icon | — | **code-generated** | `Scripts/make-lite-icon.swift` |

## Build

### Requirements

- macOS 15+ on Apple Silicon (scripts currently target `arm64`)
- Xcode Command Line Tools (full Xcode not required)
- Swift 6 toolchain
- JDK 21 with `jlink` for repackaging JavaHost's JRE
- `git`, `python3`, and `pkg-config` for building static libraries

### 1. Build static libraries

```bash
Scripts/build-apple-ffmpeg.sh
Scripts/build-apple-libass.sh
MPV_SLICES=macos-arm64 Scripts/build-apple-mpv.sh
```

Outputs are cached under `~/Library/Caches/tvbox-*` and symlinked into `build/*/*.xcframework`.

### 2. Package LumaBox.app

```bash
SDK=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk \
JDK_HOME=/path/to/jdk-21/Contents/Home \
APP="$HOME/Downloads/LumaBox/LumaBox.app" \
bash Scripts/build-lite.sh
```

The script builds the `LumaBox` product with `-Osize`, fixes the Command Line Tools SDK version stamp, strips the binary, thins `Assets.car`, prunes JavaHost jars/JRE, optimizes runtime payloads, generates the icon with `Scripts/make-lite-icon.swift`, updates `Info.plist`/localizations, and ad-hoc signs the app.

> [!IMPORTANT]
> `build-lite.sh` operates on an existing `LumaBox.app` template bundle (providing `Assets.car`, JavaHost, etc.) rather than creating a bundle from an empty folder. Override `APP` to point at your template.

### 3. Run

```bash
open "$HOME/Downloads/LumaBox/LumaBox.app"
```

If Gatekeeper blocks the ad-hoc signed app:

```bash
xattr -dr com.apple.quarantine "$HOME/Downloads/LumaBox/LumaBox.app"
```

## Usage

1. Open **Sources** and add a TVBox JSON / M3U / TXT subscription URL.
2. Browse **Discover** or click a cover to search all sources immediately.
3. Open a result, pick a line and episode, and press **Play**.
4. If a source needs JavaScript or Python, install it from **Settings → Optional Runtimes**.
5. Tune playback defaults in **Settings → Playback**, including **Default Window Size** and **Fill Window by Default**.

## Project layout

```text
App/                    SwiftUI macOS app (views, player, settings, plugin bridges)
Sources/
  LumaBoxCore/          Search, detail, playback, subscription, plugin host, caches
  LumaBoxData/          Shared data models (formerly WidgetData)
  TVMedia/              FFmpeg wrapper
  TVMPV/                libmpv wrapper
  LumaBoxProbe/         Debug probe tool
Runtime/
  JavaHost/             Java plugin host source (tvbox.runtime compatibility package)
  ScriptHost/           Node.js spider host
  NodeHost/, PythonHost/
Vendor/                 Open-source sources and patches (QuickJS, DEX, SMB, MPV patches)
Config/macOS/           macOS icon source assets
Scripts/                build-lite.sh, build-apple-*.sh, make-lite-icon.swift, lite-assets.txt
Package.swift
```

## Data locations

| Purpose | Path |
| --- | --- |
| App data | `~/Library/Application Support/com.lumabox.macos` |
| Plugin/cache data | `~/Library/Application Support/com.lumabox.data` |
| Downloads | `~/Library/Application Support/com.lumabox.macos/Downloads` |
| Optional runtimes | `~/Library/Application Support/com.lumabox.macos/OptionalRuntimes` |

LumaBox does not read or send data to the original project. Discover calls Douban's public API; playback contacts only your subscribed sources and their video CDNs. Optional Node.js/Python runtimes download official distribution archives only after you explicitly choose **Install**.

## Ideas and credits

LumaBox's lite rebuild and performance work reference established open-source projects:

- **TVBox / FongMi**: TVBox JSON subscriptions, `spider.jar` plugin ecosystem, multi-source search and line switching
- **AVBox**: concurrent source search and timeout/slot scheduling ideas
- **IINA / VLC**: native macOS playback window behavior (fill window, default size, aspect ratio, float on top)
- **ExoPlayer / OkHttp / Happy Eyeballs**: short timeouts, hedged requests, connection reuse, fast failure
- **mpv / FFmpeg / libass / FreeType / HarfBuzz / FriBidi**: decoding, HLS and subtitle rendering
- **QuickJS / unidbg / Unicorn / Keystone / Capstone / DEX tooling**: script spiders and Android native plugin compatibility
- **Yingxia (映匣)**: original plugin host and player foundation (GPL-3.0; see `LICENSE`)

## Known limitations

- Packaging scripts target macOS `arm64` only; iOS/iPadOS/tvOS targets are not maintained in this lite fork
- Ad-hoc signed builds may require right-click → Open on first launch
- Third-party `spider.jar` compatibility depends on each plugin; slow source sites are handled with short timeouts, line fallback and cooldowns
- JavaHost keeps the internal `tvbox.runtime` package name for compatibility with existing plugins
- Building requires a local `LumaBox.app` template bundle (see Build)
