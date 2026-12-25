# LumaBox

> 简洁、快速、纯看剧的 macOS 原生 TVBox 播放器 — 由原项目映匣（Yingxia）精简重构而来

LumaBox 是一个面向 **macOS（Apple Silicon）** 的看剧专用客户端：只保留「发现、点播源、播放历史、收藏、离线缓存、设置」，移除了原项目几乎所有非看剧功能和全部原作者服务通信，并针对搜索、插件加载、视频详情与播放连接做了大幅加速与体积压缩。

- 原生 SwiftUI + AVKit + libmpv/FFmpeg/libass
- 内置 JavaHost 运行 TVBox `spider.jar` 插件，同时按需支持 JavaScript / Python 蜘蛛
- 无账号、无云同步、无公告/更新/错误上报，不联系原项目任何服务
- 纯代码生成的应用图标 + 全新 LumaBox 品牌
- 安装包约 **130 MB**（原版约 578 MB）

---

## 主要功能

### 浏览与看剧

- **发现**：只展示豆瓣热门电影、热门剧集、热门综艺，直接请求豆瓣公开接口，打开即见内容
- **点封面直搜**：点击发现页任意封面/片名，不再进入中间详情页，直接跳到搜索页并自动按片名搜索所有点播源
- **点播源**：浏览订阅内各源分类，搜索、换源、查看历史、收藏
- **播放历史 / 收藏 / 离线缓存**：本地保存，支持继续播放
- **详情页**：剧集线路、选集、简介、豆瓣匹配、缓存下载、换源
- **播放器**：原生 Mac 独立播放窗口，支持画中画、HLS、字幕、音轨、倍速、跳过片头片尾、填满窗口、窗口置顶等
- **设置**：播放、外观、图标样式、评分来源、媒体徽章、启动页、语言、可选运行时等

### 新增 / 精简后的特性

- 左侧栏移除「现在观看」「全局搜索」，只保留：发现、点播源、播放历史、收藏、离线缓存、设置
- 设置 → 播放新增 **默认填满窗口** 开关（与播放器菜单中的「填满窗口」联动并记住选择）
- 移除音乐、直播、漫画、小说、RSS、云文件、投屏（PlayOn）、账号、社区、贡献者、支持者、反馈、Telegram 群组、公告、更新检查、错误报告、iCloud 同步、Trakt、AI 超分/语音等
- 移除原项目所有远程服务调用：账号/社区、公告、更新、错误上报、反馈、评分上报、TMDB Workers、元数据代理等
- 发现页不再加载 TMDB 轮播、精选列表和 TMDB 搜索，只保留豆瓣热榜
- 应用名 / 包名 / 模块名 / 可执行文件 / 界面文案 / 图标全部改为 **LumaBox**

---

## 加速优化

> 思路参考了 TVBox、FongMi、AVBox、IINA、VLC、ExoPlayer/OkHttp 等开源项目的常见做法：把等待变成并发/预取，把长超时变成快速失败与自动换线，把重复请求变成缓存。

### 搜索加速

- **多运行时独立泳道**：Java / JavaScript / Python / CatPawOpen(Node) / CMS API 分开并发，互不阻塞
- **CMS/API 搜索并发 12**，Mac 上 JAR 插件搜索并发默认 50
- **搜索总上限 35s → 22s**，插件搜索单项超时 22s
- **搜索槽位 12s 释放**：某个慢源不阻塞后续源开始
- **死源自动冷却**：达到时间上限仍未返回的源记录失败，连续失败进入冷却，后续搜索直接跳过
- **插件初始化并行**：同一 JAR 内 spider 初始化并发 6（原先完全串行，一个 18s 的慢蜘蛛会阻塞整批源）
- **启动预热**：启动后提前拉起 JVM、插件运行时、预热最近播放源及前 4 个可用 JAR 源
- **类转换提前**：后台批量预转换热点类并落盘缓存
- **搜索结果缓存**：相同关键词 5 分钟内直接复用磁盘结果
- 详情和播放地址都增加了预取/缓存/请求合并

### 详情页加速

- **详情接口缓存 1 小时**：再次打开同一部剧秒开
- **同源同片请求合并**：预取与页面打开共用一次插件请求，不重复请求
- **Mac 悬停预取**：鼠标悬停在搜索结果卡片 140ms 后自动预取详情
- **搜索结果前 3 名预取**：搜索完成后提前拉取头部结果详情
- 页面标题、海报、简介先用列表自带信息立即渲染，选集/线路等待插件返回后补齐

### 播放连接加速

- **插件 `play` 请求超时 60s → 10s**：挂死线路快速失败，不再卡 55~60 秒
- **自动换线**：当前线路取播放地址失败/超时后自动切换同源下一条线路重试一次
- **播放地址预取**：详情页加载完默认线路或切换线路时，后台提前解析第 1 集播放地址，并缓存 45 秒
- **HLS 首包超时 45s → 8s**，并发探测请求由 10s → 2.5s
- **HLS 后续播放列表超时 8s → 5s**
- **开头就 403/404 的失效线路**不再重复向插件要同一链接，直接换下一条
- 播放地址解析、HLS 代理、线路自动回退配合 AVPlayer/libmpv

### 插件加载加速

- JavaHost 同 jar 内 spider 初始化并发从 1 提升到 6
- Mac 启用插件预热（JVM、插件运行时、常用源）
- Mac 启用类预转换（启动后后台分批转换 300 个热点类并缓存）
- 插件转换缓存持久化到 `~/Library/Application Support/com.lumabox.data/EmbeddedPlugins/Converted`
- 精简 JavaHost 依赖并 strip 调试符号，减少启动与加载开销

---

## 体积优化

| 项目 | 优化前 | 优化后 | 手段 |
| --- | ---: | ---: | --- |
| 整包 | 约 578 MB | **约 130 MB** | 删功能、裁资源、strip |
| 主程序 | 73 MB | **60 MB** | `-Osize` + `-S -x` strip |
| `Assets.car` | 17 MB | **2.6 MB** | `assetutil --preserve-assets-named` 裁剪；缺失图标回退 SF Symbols |
| JavaHost | 73 MB | **56 MB** | JRE strip 33 MB；删除 BouncyCastle、SMB/WebDAV、Kotlin 序列化等 jar，仅留 macOS arm64 原生库 |
| 可选运行时 `RuntimePayloads.tar.xz` | 6.9 MB | **5.9 MB** | 删除测试/头文件/元数据，strip Python `.so` 并重新签名 |
| 本地化资源包 | 3.3 MB | **2.4 MB** | 删除无用语言包与非看剧脚本资产 |
| 图标资源 | — | **纯代码生成** | `Scripts/make-lite-icon.swift` 矢量绘制新图标 |

---

## 借鉴的开源项目优点

- **TVBox / FongMi**：TVBox JSON 订阅与 `spider.jar` 插件生态、JAR/DEX 插件运行、 多源并发搜索与线路切换思路
- **AVBox**：多源搜索并发模型、搜索超时与槽位控制思路
- **IINA / VLC**：macOS 原生播放窗口行为（填满窗口、默认窗口尺寸、画面比例、置顶、自由缩放）
- **ExoPlayer / OkHttp / Chromium Happy Eyeballs 思路**：短超时、并发探测（hedging）、连接复用、快速失败
- **mpv / FFmpeg / libass / FreeType / HarfBuzz / FriBidi**：解码、HLS、字幕渲染
- **QuickJS / unidbg / Unicorn / Keystone / Capstone / DEX 转换工具链**：脚本蜘蛛与 Android 原生插件兼容
- 原项目 **Yingxia / 映匣** 提供了插件 host 与播放器基础架构（GPL-3.0）

> 以上借鉴均为架构与交互思路参考或按其许可证使用对应开源库。

---

## 项目结构

```text
.
├── App/                       # SwiftUI macOS 应用源码（视图、播放器、设置、插件桥）
├── Sources/
│   ├── LumaBoxCore/           # 核心引擎：搜索、详情、播放、订阅、插件 Host、缓存
│   ├── LumaBoxData/           # 共享数据模型（原 WidgetData）
│   ├── TVMedia/               # FFmpeg 封装
│   ├── TVMPV/                 # libmpv 封装
│   ├── LumaBoxProbe/          # 调试探针工具
│   └── …
├── Runtime/
│   ├── JavaHost/              # JavaHost 源码（tvbox.runtime 兼容包）
│   ├── ScriptHost/            # Node.js 脚本蜘蛛宿主
│   └── …
├── Vendor/                    # 开源依赖源码/补丁（QuickJS、DEX、SMB、MPV 补丁等）
├── Config/macOS/              # macOS 图标素材源
├── Scripts/
│   ├── build-lite.sh          # LumaBox 构建、裁剪、图标生成、签名脚本
│   ├── make-lite-icon.swift   # 纯代码生成应用图标
│   ├── lite-assets.txt        # Assets.car 保留资源列表
│   ├── build-apple-*.sh       # FFmpeg / LibASS / MPV 等静态库构建
│   └── …
├── Package.swift
├── LICENSE
└── README.md
```

---

## 构建

### 环境要求

- macOS 15+（当前脚本面向 **Apple Silicon / arm64**）
- Xcode Command Line Tools（无完整 Xcode 也可构建）
- Swift 6 工具链
- JDK 21（用于打包 JavaHost 的精简 JRE，供 `jlink` 使用）
- 构建静态库需要：`git`、`python3`、`pkg-config`（可用 `~/tools/bin/pkg-config`）

### 1. 构建 FFmpeg / LibASS / MPV 静态库

```bash
Scripts/build-apple-ffmpeg.sh
Scripts/build-apple-libass.sh
Scripts/build-apple-mpv.sh
```

产物会进入 `~/Library/Caches/tvbox-*` 并链接到 `build/*/*.xcframework`。

> `build-apple-mpv.sh` 默认构建多平台 slice；只构建 macOS arm64 可运行：
> `MPV_SLICES=macos-arm64 Scripts/build-apple-mpv.sh`

### 2. 构建 LumaBox.app

`Scripts/build-lite.sh` 会：

1. `swift build -c release --product LumaBox -Xswiftc -Osize`
2. 修复 CLT 构建产物的 macOS SDK 版本标记
3. strip 主程序
4. 裁剪 `Assets.car`、生成本地化/图标/Info.plist
5. 精简 JavaHost JRE / jar、裁剪可选运行时 payload
6. 生成 LumaBox 图标（`Scripts/make-lite-icon.swift`）
7. ad-hoc 签名并去 quarantine

脚本会修改一个已有的 `LumaBox.app` 模板包（提供 `Assets.car`、JavaHost 等基础资源），默认路径：

```text
~/Downloads/LumaBox/LumaBox.app
```

可通过环境变量覆盖：

```bash
SDK=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk \
JDK_HOME=/path/to/jdk-21/Contents/Home \
APP="$HOME/Downloads/LumaBox/LumaBox.app" \
bash Scripts/build-lite.sh
```

> 可选：如果本机有原模板 `SOURCE_APP`（提供 ScriptHost/PythonHost 资源），脚本会重新打包 `RuntimePayloads.tar.xz`；没有时保留现有 payload 并做清理优化。

### 3. 运行

```bash
open "$HOME/Downloads/LumaBox/LumaBox.app"
```

首次打开如被 Gatekeeper 拦截，可右键打开，或：

```bash
xattr -dr com.apple.quarantine "$HOME/Downloads/LumaBox/LumaBox.app"
```

---

## 使用说明

1. 打开 **点播源**，点击添加订阅，填入你的 TVBox JSON / M3U / TXT 订阅地址
2. 在 **发现** 页浏览豆瓣热榜，点击封面直接进入搜索
3. 也可在 **点播源** 里浏览或搜索；搜索会并发询问所有可用源并逐步展示结果
4. 点击搜索结果进入详情页，选择线路与剧集，点击 **播放**
5. 如源需要 JavaScript / Python 蜘蛛，在 **设置 → 可选运行时** 中安装（优先使用本机 Node 22+/Python 3.12，否则弹窗下载官方运行时）
6. 设置 → 播放 可调整 **默认窗口大小**、**默认填满窗口**、画质、字幕、倍速、跳过片头片尾等

---

## 数据与隐私

- Bundle ID：`com.lumabox.macos`
- 应用数据：`~/Library/Application Support/com.lumabox.macos`
- 插件/缓存数据：`~/Library/Application Support/com.lumabox.data`
- 下载 / 可选运行时：`~/Library/Application Support/com.lumabox.macos/Downloads`、`OptionalRuntimes`
- 不包含账号、社区、公告、更新检查、错误上报、反馈、评分上报、iCloud 同步
- 不调用原项目任何服务域名；发现页只访问豆瓣公开接口；播放只访问你订阅中的片源和视频 CDN
- 可选运行时只有在用户点击安装时才会下载 Node.js / Python 官方发行包

---

## 已知限制

- 当前打包脚本只面向 **macOS arm64**，未维护 iOS/iPadOS/tvOS 版本
- 使用 ad-hoc 签名（无开发者证书），首次运行可能需右键打开
- 第三方 TVBox 插件（`spider.jar`）兼容性取决于插件本身；部分源服务器响应慢属于源站问题，本应用通过短超时、自动换线和冷却来减少等待
- JavaHost 内部运行时包名保留 `tvbox.runtime` 以兼容现成插件，不影响应用品牌与界面
- 构建脚本依赖本地模板 `LumaBox.app` 作为资源基础（非纯空目录一键构建）

---

## License

本项目基于原项目 **Yingxia / 映匣**（GPL-3.0）精简改造，遵循 **GNU General Public License v3.0**，详见 [LICENSE](LICENSE)。

第三方组件及许可证见应用包内 `ThirdPartyNotices.txt` 与各开源组件目录。本项目为非官方精简分支，与原项目作者无关；仅供学习、研究与个人合法使用，请遵守当地法律法规及内容版权要求。
