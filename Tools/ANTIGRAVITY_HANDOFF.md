# 《咩哞 · Mie & Mou》反重力（Antigravity）工程交接与本机零额度发布手册

更新时间：2026-12-13
仓库根目录：`/Users/someone/Projects/chimmo`（严格隔离边界，严禁触碰 `/Users/someone/Projects` 下任何其他目录）
出品厂牌：磨石工坊 · Mosto Works（`https://miemou.mostoworks.com/` / `https://mostoworks.com/miemou/`）
包名与版本：`app.chimmo`（主应用）、`app.chimmo.widget`（桌面/锁屏/灵动岛/控制中心扩展），`MARKETING_VERSION = 3.1.0`，最低部署目标 `iOS 18.0`。

## 1. 零 GitHub Actions 额度消耗策略（与 Mosto键盘 1:1 对齐）

- **GitHub 仅作免费代码备份**：`.github/workflows/ios.yml` 已关闭 `push` 与 `pull_request` 自动触发，仅保留 `workflow_dispatch` 手动触发。日常执行 `git push origin main` 消耗 **0 分钟** GitHub Actions 额度。
- **本机 M1 优先闭环（`Tools/fast_local.sh`）**：复用 `~/.mosto_local.env`（与 Mosto键盘共用 `APPLE_TEAM_ID` 及可选的 `ASC_KEY_PATH` / `ASC_KEY_ID` / `ASC_ISSUER_ID`），自动调用 `xcodegen generate` 从 `project.yml` 生成未跟踪的 `Chimmo.xcodeproj`：
  1. `zsh Tools/fast_local.sh test`：2 秒跑完 `python3 Tools/ci_guard.py` 全部 11 项静态合规门禁（零 Emoji、零联网、Apple 1.4.1 非医疗文案、双语 `Localizable.xcstrings` 100% 对齐、三态图标像素规格、Web JS 语法与 Python 工具单测）。
  2. `zsh Tools/fast_local.sh gate`：自动生成工程 + 模拟器跑完 **35 项 `XCTest` 全量单元测试** + 编译日志零警告校验 + 真机 Release 无签名构建校验。
  3. `zsh Tools/fast_local.sh phone`：约 30–45 秒自动签名并通过 `xcrun devicectl` 直装到 USB 或同一 Wi-Fi 配对的 iPhone 真机，零等待体验改动。
  4. `zsh Tools/fast_local.sh tf`：约 1–2 分钟本机 M1 Release Archive -> 执行 `bash Tools/verify_chimmo_ipa.sh`（`otool -L` + `nm -u` + `PrivacyInfo.xcprivacy` 双二进制零联网审计）-> 自动计算单调递增 Build 号（`220 + git rev-list --count HEAD`）并直传 **TestFlight**。

### 标准日常发版四连命令（零 GitHub 账单）

```zsh
cd /Users/someone/Projects/chimmo
zsh Tools/fast_local.sh gate
zsh Tools/fast_local.sh phone
git add -A && git commit -m "feat: <简明改动说明>" && git push origin main
zsh Tools/fast_local.sh tf
```

## 2. 当前工程状态与核心架构地图（Phase I – Phase VI 已完成）

### 2.1 核心模块职责
- **`project.yml`**：XcodeGen 唯一工程真源（`Chimmo.xcodeproj` 已列入 `.gitignore`，`ci_guard.py` 严禁将 `.xcodeproj` 提交入库；新增/删除文件后运行 `xcodegen generate` 或任意 `fast_local.sh` 子命令即可自动刷新）。
- **`Shared/TidestoneModels.swift`**：主应用与 Widget 共享状态模型（`TidestoneMode` 专注/番茄/白噪音、`TidestoneWashDescriptor` 六种天象及 `poeticMoodTag`、`resolvedWidgetIsNight(systemIsDark:)` 显式昼夜解析、`TidestoneSharedStore`）。
- **`Shared/TidestonePrintCanvas.swift`**：100% 纯平滑矢量绘本《山坡与天光》双渲染引擎（SwiftUI `TidestonePlateCanvasView` + CoreGraphics `TidestoneCoreGraphicsRenderer`），包含五层大气山坡景深、桑皮和纸纤维与马连擦痕、双层伏风芦苇、昼夜各 6 套高区分度微气候天穹色盘与动态景物（细雨双层雨丝+10组雨滴涟漪、双岸山涧活水、五道流线风带、远雷暮紫云底暖光、海浪远湾三层浪花、四层山谷丝雾）。
- **`Shared/TidestoneIntents.swift`**：AppIntents 交互小组件、控制中心开关与 `TidestoneLiveActivityCoordinator`（常伴白噪音模式下自动抑制冗余锁屏 Live Activity 横幅，仅在专注/番茄定时模式展示三段天光进度条）。
- **`Chimmo/Theme/ChimmoTheme.swift` & `ChimmoDesignLanguage.swift`**：
  - 磨石 BG5 沁透薄荷青瓷色系（白昼素宣 `#F1F7F4` / 瓷白 `#FAFDFB` / 青瓷主色 `#216E61`；夜间窑青 `#0A1315` / `#101E20` / `#7AD4C2`）及 `weatherAccent(for:)`；
  - `ChimmoTypography` 人文双声部字法（`poetic` `.serif` < 15% 仅用于品牌与诗句；`title / control / metric` `.rounded` ~65% 用于所有按钮、天象石与时间读数；`body / caption` `.default` ~20% 用于导聆正文）；
  - `ChimmoTactileKeycapModifier`（`.chimmoTactileKeycap`，基于泛型 `InsettableShape` 绘制 2.5D 瓷键高光釉边与接触阴影）。
- **`Chimmo/Audio/` & `Chimmo/Domain/`**：
  - `BrainwaveAudioEngine.swift` / `FeltPianoSynth.swift` / `NowPlayingResonanceController.swift`：双总线离线实时音频引擎（干声双耳节拍总线与混响室内乐/二代物理建模自然声分离，`22 Hz` DC-Blocker，实时线程零堆分配指数平滑，锁屏 `1024x1024` 满幅封面与 `changePlaybackPositionCommand` 进度拖拽）；
  - `SpecimenLibrary.swift` & `TheoryLensEngine.swift`：40 首完整双语室内乐（10 古典巴洛克 + 20 浪漫印象派 + 10 原创写意）与自适应小节级多声部连续和声伴奏；
  - `ChimmoMember.swift`：七位音符角色 IP（`taono, doko, plokko, udo, corllo, bomo, tinki`）；
  - `ResonanceCardExporter.swift`：`1200x1540` 草甸留影与 `1080x1350` 声景卡离线 sRGB PNG 导出器。
- **`Chimmo/Views/ResonanceViewModel.swift` & 各视图**：
  - 全局实现「能开必能关」对称开关（`toggleWashKind`、`toggleNoiseTrack`、`toggleWaveTrack`、`toggleMusicTrack`、`toggleAmbientMusicSpecimen`、`toggleBandPreset`、`toggleQuickHumPresetHz`、`toggleSleepTimer`、曲库年代筛选胶囊与 `CharacterSoundTestView.toggleWelcomeEnsemble`）。
- **`docs/index.html` & `docs/{privacy,terms,licenses}.html`**：官网在线 2D 矢量草原剧场与 Web Audio 多声部室内乐合成工坊，与 iOS 端六天象微气候色盘、色温条、圆体瓷键与对称开关 1:1 同步。
- **`ChimmoTests/`**：共 35 项 `XCTest` 套件（`BrainwaveResonanceTests` 7 项 + `ComplianceAndExportTests` 3 项 + `TidestoneUpgradeTests` 25 项，含第六阶段 `testPhaseVIWeatherAtmosphereDifferentiationAndSymmetricOnOffToggles`）。

## 3. 不可逾越的八条工程与合规红线（每次提交前由 `ci_guard.py` 与 `verify_chimmo_ipa.sh` 强制拦截）

1. **目录绝对隔离**：仅在 `/Users/someone/Projects/chimmo` 内读写，严禁修改上级或兄弟项目。
2. **100% 纯本机离线零网络**：Swift 源码与编译产物严禁出现 `URLSession`、`NWConnection`、`NWPathMonitor`、`CFNetwork`、`WKWebView`、`SFSafariViewController` 或任何 socket 导入符号。
3. **隐私清单最小声明**：主应用与 Widget 的 `PrivacyInfo.xcprivacy` 仅声明 `CA92.1`（`UserDefaults`）与 `35F9.1`（`SystemBootTime`），严禁调用未声明的 `attributesOfItem`、`creationDate`、`systemFreeSize`、`activeInputModes` 等 Required-Reason API。
4. **全局零 Emoji**：所有 `.swift`、`.xcstrings`、`.html`、`.md`、`.py`、`.sh` 文件严禁包含任何 Unicode Emoji 字符。
5. **Apple 1.4.1 非医疗描述红线**：严禁出现医疗、睡眠疗效或神经刺激暗示词（详见 `Tools/ci_guard.py` 中 `DISALLOWED_MEDICAL_RE`），保持平静技术、自然声景与室内乐艺术陪伴表述。
6. **扩展目标符号隔离**：`Shared/` 与 `ChimmoWidget/` 由主应用与 Widget 扩展共同编译，严禁在其中引用主应用独有的 `Color(hex:)`、`ChimmoPalette`、`StorybookTactileButtonStyle`、`ChimmoTypography` 或 `chimmoTactileKeycap`。
7. **双语词表与图标规格 100% 对齐**：新增任何 `String(localized: "key")` 必须在 `Chimmo/Resources/Localizable.xcstrings` 同时补齐非空 `zh-Hans` 与 `en`；三张 `AppIcon-{Light,Dark,Tinted}.png` 必须保持 `1024x1024` 8-bit 不透明 RGB（`color_type=2` 无 Alpha），其中 `AppIcon-Tinted.png` 必须保持严格中性灰（`R == G == B`）。
8. **零遗留外壳词与零像素网格**：严禁回流 `addRect(` 像素马赛克网格、`createImageData` 或 `Tools/ci_guard.py` `LEGACY_BRAND_LEAK_RE` 中的旧外壳词，严禁混入其他项目的非音符角色名。
