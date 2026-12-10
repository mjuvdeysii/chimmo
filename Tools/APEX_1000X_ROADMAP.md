# 咩哞 · Mie & Mou 光影微缩自然绘本重构与 ADA 终极路线图

## 0. 核心北极星与不可逾越红线（2026-12-09 锁定）
- **产品原创定位**：100% 回归《咩哞 · Mie & Mou》原创品牌与世界观——基于平静技术（Calm Technology，无跳秒倒计时焦虑，用余光感知时间流逝）打造的**纯平滑矢量光影微缩自然绘本《山坡与天光》**、6 种二代物理建模自然白噪音与 40 首完整双语室内乐工坊（磨石 BG5 沁透薄荷青瓷美学全端融合）。
- **彻底剥离红线（严禁回退）**：
  1. **零像素网格**：严禁使用粗网格矩形扫描（`addRect` 马赛克色块）或低清位图拉伸绘制风景；所有山坡、流云、日月轨迹、溪流、草穗与咩哞双子必须使用高分辨率平滑连续矢量曲线与多段大气渐变渲染。
  2. **彻底剥离「石候」外壳**：严禁在任何用户可见界面、小组件、明信片、网页或商店文案中出现「石候 / Tidestone / 孤礁与石径 / 朱砂方印 / 读潮 / 潮笺」等生搬元素；主角永远是白瓷小羊「咩」与深靛釉陶小牛「哞」，以「初晴 · 云漫 · 暮合」三段连续天光云影推移表达时间。
  3. **高集成呼吸感 UI**：严禁堆砌多层带边框表单盒子；首页保持绘本视窗与天光滑轨一体化、一屏清爽直达。
  4. **工程合规铁律**：100% 纯本机离线零网络符号、全局零 Emoji、严守 Apple 1.4.1 非医疗边界、`Localizable.xcstrings` 100% `zh-Hans`/`en` 双语对齐、零编译警告。

## 1. 已完成里程碑
- [x] **光影微缩自然绘本《山坡与天光》全量重构（方向 B）**：
  - `Shared/TidestonePrintCanvas.swift`：彻底移除 `236x164` / `88x62` 像素矩形网格与朱砂方印，重写为 `MeadowSkylightScene` 连续平滑矢量绘本引擎（三层远山草坡景深、山谷薄霭、抛物线日月轨迹与光晕、水粉流云、迎风摇曳草穗、6 种动态天气光影，以及白瓷小羊「咩」与釉陶小牛「哞」在山坡草甸安坐听雨听风）。
  - `Chimmo/Views/ResonanceFieldView.swift` & `Chimmo/Theme/ChimmoTheme.swift`：砍掉 7 层碎片化边框卡片，升级温润绘本素瓷（`#F6F3EB`）与星夜蓝灰（`#0C131B`）色彩体系；活体咩哞双子归位首页顶栏；将山坡天光视窗与柔光天光进度轨融为一体，一屏清爽操作。
  - 全表面彻底剥离「石候」并统一为《咩哞 · 山坡与天光》：全面更新 `Shared/TidestoneModels.swift`、`Shared/TidestoneIntents.swift`、`Chimmo/Views/TidestoneFullScreenView.swift`、`Chimmo/Views/TidestoneGuideSheet.swift`、`Chimmo/Views/AtelierSettingsView.swift`、`Chimmo/Domain/ResonanceCardExporter.swift`（`1200x1540` 离线「草甸留影」高清卡片）、`ChimmoWidget` 全家桶、`Localizable.xcstrings`（594 键 100% 双语净化）、`docs/index.html`（移除 `320x200` 像素拉伸，重写为高清 2D 矢量山坡绘本）与 `Tools/asc.py`。
- [x] **声学、实时架构与无障碍底座（Sprint 1–10 核心沉淀全部保留）**：
  - 6 种二代物理建模自然声 + `22 Hz` DC-Blocker、毛毡钢琴与大提琴机械声学及 28 首室内乐微动态表现力；
  - 实时渲染线程零堆分配 `0.92` 指数平滑连续护栏（消除锁竞争爆音）与来电中断保床恢复状态机（`AcousticRouteLifecycleStateMachine`）；
  - 满屏静观黄金分割构图、`15%–100%` 床头光学调光、纯黑 `#000000` OLED 琥珀模式、自适应静室底噪 YIN-vDSP 轻哼定频、VoiceOver 空间天光播报、Dynamic Type AX5 零截断与 15 项 `TidestoneUpgradeTests` 单元测试覆盖。
- [x] **Sprint 11 — 绘本光学水粉景深、咩哞双子微生命与 CI 北极星防线（2026-12-09 完成）**：
  - `Shared/TidestonePrintCanvas.swift`：同步升级 SwiftUI 实时画布（`TidestonePlateCanvasView`）与 CoreGraphics 离线高清渲染器（`TidestoneCoreGraphicsRenderer`，覆盖 `1200x1540` 草甸留影明信片与锁屏封面），将三层远山草坡由单色平涂升级为方向性水粉大气渐变，激活 `cloudRim -> cloudBody` 逆光云缘体积渐变，新增柔光丁达尔天光束、咩哞陶瓷釉面高光、双子异步自然眨眼（`blinkFactor`，咩 `4.8s` / 哞 `5.7s` 错相）与暮合/星夜草甸萤火（`fireflyIntensity` + 9 枚确定性萤火粒子）。
  - `Chimmo/Views/AcousticLibraryView.swift` & `Chimmo/Views/SpecimenArchiveSheet.swift`：将 `MiniMelodySparkline` 从折线升级为平滑二次贝塞尔水墨旋律曲线 + 柔光底晕 + 播放态尾端光珠；为 28 首轻音乐馆流派筛选胶囊补齐动态曲目计数与平滑过渡动效。
  - `Tools/ci_guard.py`：新增第 11 项永久门禁 `meadow_brand_vector_purity`，在 GitHub Actions CI 中永久封杀像素网格（`addRect` / `createImageData`）与遗留品牌词（`石候 / 孤礁与石径 / 朱砂方印 / 潮笺`）回流。
  - `ChimmoTests/TidestoneUpgradeTests.swift`：新增第 16 项单元测试 `testMeadowGouacheMicroLifeAndFireflyDeterminism`，锁死眨眼边界与 NaN 容错、暮光萤火渐显曲线及三套光学主题云缘亮度对比度。

- [x] **Sprint 12 — 网页端高清绘本水粉景深与萤火同步 + `NightLampTactileSheet` OLED 呼吸与盲滑触觉打磨（2026-12-09 完成）**：
  - `docs/index.html`：将 Sprint 11 的三层水粉山坡方向渐变（`farGrad`/`midGrad`/`foreGrad`）、`cloudRim -> cloudBody` 逆光云缘体积渐变、丁达尔天光束、`blinkFactor` 双子错相眨眼、哞釉面高光与暮合/星夜草甸萤火 1:1 同步至官网 2D 高清矢量剧场。
  - `Chimmo/Views/NightLampTactileSheet.swift`：新增 `NightLampKinematics` 纯函数模块，实装 4 分钟周期 OLED 防烧屏利萨如微漂移（`±2.2pt X / ±1.6pt Y`）、`6.2s` 慢呼吸琥珀余烬径向光晕、右侧 11 刻度极暗模拟节拍标尺、底部微亮草坡与安睡咩哞琥珀轮廓剪影，以及盲滑 `0.5 Hz` 离散棘轮触觉刻度。
  - `ChimmoTests/TidestoneUpgradeTests.swift`：新增第 17 项单元测试 `testNightLampOLEDKinematicsAndScrubDetents`，覆盖 OLED 防烧屏漂移边界与 NaN 容错、呼吸光晕播放/暂停边界及 `0.5 Hz` 离散盲滑刻度索引。

- [x] **Sprint 13 — 草甸留影馆（Keepsake Gallery）沉浸式检视、手记二次编辑与删除防误触修复（2026-12-09 完成）**：
  - `Chimmo/Domain/BrainwaveModels.swift`：在 `ResonanceStatsStore` 新增 `updatePostcardInscription(id:inscription:)`，支持原地更新留影手记（自动去首尾空白、80 字安全截断、保留原始时间与天光元数据并立即持久化）。
  - `Chimmo/Views/AtelierSettingsView.swift`：修复草甸留影详情页删除按钮误标「取消」且无确认弹窗直接删除的严重交互缺陷，升级为红色「删除此留影」+ 二次确认弹窗；新增 `KeepsakeGalleryLightboxView` 全屏沉浸式静观灯箱（双指 `1x–3x` 缩放、双击 `2x` 检视、拖拽平移与 Reduce Motion 降级）；新增卡片内联手记编辑与 `80` 字实时计数，保存后自动重绘 `1200x1540` 高清 PNG 并刷新分享链接。
  - `Chimmo/Resources/Localizable.xcstrings`：新增 8 组 `zh-Hans`/`en` 双语留影馆词条（总词条 602 键，100% 双语对齐）。
  - `ChimmoTests/TidestoneUpgradeTests.swift`：新增第 18 项单元测试 `testKeepsakeGalleryNoteEditingPersistenceAndClamping`，覆盖手记二次编辑、持久化重载、未知 ID 安全返回与 `1200x1540` 重导校验。

- [x] **Sprint 14 — 全链路 ADA 封版红队总检与小组件/锁屏/控制中心光学一致性精修（2026-12-09 圆满封版）**：
  - `ChimmoWidget/ChimmoWidgetBundle.swift`：统一小/中/大号桌面组件、StandBy、锁屏微件、灵动岛与实时活动横幅至主 App 同源绘本素瓷（`#F6F3EB`）/星夜深蓝（`#0C131B`）与草木青/暮光琥珀双色体系；将大号桌面组件与锁屏矩形组件由旧式三角刻度标尺重构为平滑渐变的「天光进度丝带 + 天体光珠」；彻底清除 3 处隐蔽遗留默认文案（`露出的礁石数量` / `第%lld潮` / `听海中`）；将 iOS 18 控制中心图标由焦虑的 `hourglass` / `water.waves` 升级为平静的 `sun.horizon.fill` 与 `wind`。
  - `Tools/ci_guard.py`：扩展第 11 项门禁 `LEGACY_BRAND_LEAK_RE`，将 `露出的礁石`、`听海中`、`第%lld潮` 永久纳入 CI 红线封杀。
  - `ChimmoTests/TidestoneUpgradeTests.swift`：新增第 19 项单元测试 `testWidgetSkylightPaletteAndZeroLegacyWidgetLeaks`，锁死全尺寸微件三段天光词条与三套光学主题对比度边界。

## 2. 二期工程：三大获奖标杆对标与「风吹草低见牛羊」禅意重构（2026-12-09 启动，持续打磨至终极获奖水准）

### 2.1 锁定的三大 Apple Design Awards / App Store Awards 对标基准
1. **视觉质感与版画绘本细腻度对标 — *Alto's Odyssey*（Apple Design Award 设计与创新奖）× *Portal*（Apple Design Award 视觉与图像奖）**：
   - 远山、次级丘陵、山谷薄霭、中景阳光草坡（含双道木刻等高风纹）、前景深翠草丘的**五层大气透视景深**；
   - **桑皮和纸微纤维（84 根确定性纸丝）+ 马连拓印弧痕（18 道微光环弧）**赋予画面可触摸的版画纸感，同时严守 100% 连续平滑矢量（零马赛克像素格）；
   - **「天苍苍，野茫茫，风吹草低见牛羊」动态物理意境**：双层 76 株高草与芦苇白穗随行进风波（`windDepression`）自左向右起伏伏低，在风浪俯身间自然露出安坐山坡的白瓷小羊「咩」与深靛釉陶小牛「哞」，辅以 12 枚迎风缓飘的蒲公英草籽绒毛。
2. **直觉交互与单手盲操对标 — *Endel*（App Store Award 年度获奖）× *(Not Boring) Weather*（Apple Design Award 交互奖）**：
   - **画布即控制器**：砍掉遮挡天空的黑底悬浮胶囊与碎片化滑块框，手指直接在山坡画布上左右轻拂即可拨动「初晴 -> 云漫 -> 云落暮合」天光推移（跨越 38% 与 82% 节点触发细腻棘轮触感），单击入满屏静观，长按唤醒毛毡琴泛音；
   - **一屏零滚动 + 拇指黄金三角**：首页在常规字号下 100% 一屏零滚动（仅 AX1–AX5 无障碍特大字号自动切换安全滚动），底部收敛为对称三点拇指台（左侧「调音」半屏抽屉、中央呼吸主胶囊、右侧「留影」），三轨声学混音与轻哼定频全部收归半屏抽屉，随用随开、收起即净。
3. **应用成熟度、禅意留白与单一入口架构对标 — *Things 3*（Apple Design Award 获奖）× *Tide（潮汐）***：
   - **>= 38% 素宣留白与零盒中盒嵌套**：去除冗余外层卡片框线，以宣纸底色与水墨字阶自然呼吸；
   - **严格「一功能一归属」零重复出入口矩阵**：
     - `满屏静观`：唯一入口为首页轻点山坡画布（彻底移除首页顶栏图标、画布遮天黑胶囊、工坊「小工具」重复行与底栏迷你条重复按钮）；
     - `7 位音符朋友`：唯一归属为第二栏「轻音乐」（彻底移除第三栏工坊重复入口）；
     - `跟着轻哼调音高`：唯一归属为首页「调音」半屏抽屉（彻底移除第三栏工坊重复入口）；
     - `草甸留影`：生成入口收敛于首页右下角「留影」与满屏静观顶栏，收藏画册唯一归属为第三栏工坊「草甸留影 · 一段时光」；
     - `咩哞手记`：唯一归属为第三栏工坊「关于与隐私」首行（移除首页顶栏分散图标）。

### 2.2 二期持续冲刺清单（Sprint 15 – Sprint 20）
- [x] **Sprint 15 — 「风吹草低见牛羊」五层大气景深、和纸马连肌理、双层伏风芦苇草浪与全套统一 AppIcon（2026-12-09 完成）**：
  - `Shared/TidestonePrintCanvas.swift`：实装 `foothillV` 五层山坡景深、山坡等高风纹、和纸纤维与马连擦痕、`windDepression` 行进风波、76 株前后双层高草与芦苇穗及 12 枚飘浮草籽，同步覆盖实时画布与 `1200x1540` 离线留影渲染；统一 `TidestoneBrandCrestView` 视觉语言。
  - `AppIcon-{Light,Dark,Tinted}.png`：彻底淘汰旧版蓝豆/橙精灵刻度盘旧图标，按《山坡与天光 · 风吹草低见牛羊》同一套版画绘本语言重绘 `1024x1024` 8-bit 不透明 sRGB 三态应用图标（昼间初晴、星夜新月、深色染色）。
  - `Chimmo/Audio/FeltPianoSynth.swift` & `Chimmo/Views/AtelierSettingsView.swift`：清除 iOS 27 `InterruptionType`/`InterruptionOptions` 与 `MagnificationGesture` 弃用警告及 `UnsafeMutablePointer` `Sendable` 并发警告，对齐 `runOfflineDualBusRender` 离线验证签名，实现 Xcode 27 零警告编译。
- [x] **Sprint 16 — 首页一屏禅意留白、画布直觉拂风交互与半屏调音抽屉重构（2026-12-09 完成）**：
  - `Chimmo/Views/ResonanceFieldView.swift`：重构为零滚动禅意单屏——静谧顶栏（品牌铭文 + 唯一「夜灯」入口）、无外框悬浮山坡画布（左右直拖拨动天光、单击满屏、长按琴音）、极细天光丝带与单行居中诗意题跋（轻点行内切换余时）、无框水墨六天气列、行内节奏菜单与底部对称三点拇指台 + 半屏三轨调音抽屉（`acousticLayerTunerSheet`）。
- [x] **Sprint 17 — 全应用单一出入口净化与工坊留白成熟度重构（2026-12-09 完成）**：
  - `Chimmo/Views/AtelierSettingsView.swift` & `Chimmo/Views/ResonanceRootView.swift`：彻底砍掉 `extraToolsSection` 重复工具卡片、工坊重复「音符朋友」行与迷你播放条重复满屏按钮，拉大工坊章节呼吸间距（`28pt`），实现全应用零重复出入口；新增第 20 项单元测试 `testZenPrairieWindDepressionFoothillsAndBotanicalLayers`。
- [x] **Sprint 18 — 第二栏「轻音乐」禅意留白减重与满屏静观（`TidestoneFullScreenView`）触控极简化（2026-12-09 完成）**：
  - `Chimmo/Views/AcousticLibraryView.swift`：彻底拆除 5 处堆叠外框（`chimmoAtelierCard`）与拥挤双列小卡片，重构为开放式素宣曲库（`30pt` 呼吸节律间距、无框此刻推荐条、水墨下划线筛选栏、极细发丝分隔氛围行与精选轻音乐行、统一轻质目录行、底部 `92pt` 迷你条安全留白）。
  - `Chimmo/Views/SpecimenArchiveSheet.swift`：移除外层嵌套边框与厚重胶囊筛选项，与第二栏统一为水墨下划线流派栏（附等宽曲目计数）与开放宣纸留白曲目行。
  - `Chimmo/Views/TidestoneFullScreenView.swift`：将 `TidestoneDeskLayoutMetrics.autoHideIntervalSeconds` 锁定为 `4.0s` 并解除播放态限制（静止 4 秒无论播放或静置皆自动隐去顶底浮层，仅留纯净「风吹草低见牛羊」天地画卷与极淡 `0.42` 底部三珠铭文）；精简顶部栏与底部无框六天气水墨 dock，消除重边框干扰；新增第 21 项单元测试 `testFullScreenZenAutoHideIntervalAndLibraryConsistency`。
- [x] **Sprint 19 — 官网 `docs/index.html` 在线剧场「风吹草低见牛羊」五层景深、双层伏风芦苇与新版统一图标全量同步（2026-12-10 完成）**：
  - `docs/index.html`：1:1 同步 iOS Sprint 15–18 视觉与禅意交互——实装五层山坡大气透视（`farMountainV` / `foothillV` / 山谷薄霭 / `midHillV` 与双道木刻风纹 / `foreMeadowV`）、确定性 Mulberry32 桑皮和纸 84 根微纤维与 18 道马连擦痕（`WASHI_FIBERS` / `BAREN_MARKS`）、76 株前后双层行进风波高草与芦苇白穗（`PRAIRIE_BLADES` + `windDepression`）及 12 枚飘浮草籽（`DRIFT_SEEDS`）；拆除 `.mount-frame` 盒中盒边框，默认声景切至「山风」，实装画布左右直拂拨动天光、轻点入满屏静观与 4.0 秒无操作自动隐去满屏顶底浮层（仅留 `0.42` 底部三珠铭文），并同步新版统一 V7 昼夜草原图标（`docs/assets/miemou-{day,dark}.png`），实现 Web 剧场与 iOS 原生零代差。
- [x] **Sprint 20 — 三大获奖标杆终极盲审（`@blind-audit-squad` 四审员不留情面挑刺）与封版收官（2026-12-10 圆满封版）**：
  - `Chimmo/Views/TidestoneGuideSheet.swift`：拆除 3 处堆叠 `chimmoAtelierCard` 外框（含四维理念盒中盒卡片），统一为无框素宣编辑排版（`30pt` 呼吸间距、水墨下划线三段天光切换栏、统一 `TidestoneBrandCrestView` 品牌徽章与极细发丝分隔）。
  - `Chimmo/Views/ResonanceFieldView.swift`：冷启动 `OnboardingIntentSheet` 同步拆除 4 处堆叠卡片框线并升级为统一草原徽章 + 开放宣纸场景行；半屏 `acousticLayerTunerSheet` 去除冗余外框；首页重置按钮与行内节奏菜单（专注/番茄/白噪音）补齐 Apple HIG `44pt` 最小触控热区与完整 VoiceOver 朗读标签，并在主画布无障碍提示补齐「左右轻拂拨动天光」。
  - `ChimmoTests/TidestoneUpgradeTests.swift`：新增第 22 项终审封版单元测试 `testFinalADABlindAuditZenPurityAndAccessibilityMetrics`，锁死三段天光映射、四维平静技术理念零遗留词、六自然声与三模式完整本地化及 `44pt` 触控底线；全仓 12 道门禁与四审员盲审全部达成 Apple Design Awards 获奖封版标准。

## 3. 三期工程：磨石 2.5D 沁透薄荷青瓷融合、40 首整曲室内乐互通与锁屏满幅媒体级重塑（2026-12-10 完成）

### 3.1 三大获奖应用工程验收基准
- **视觉材质与像素级绘本播放画布 — *Alto's Odyssey*（ADA）× *Monument Valley 2*（ADA）× *Portal*（ADA）**：
  - 应用图标收敛为抽象化磨石 2.5D 沁透薄荷青瓷天光徽章（层叠草原天际线 + 三枚晨昏天光轨光珠 + 白瓷/深靛釉陶双声学鹅卵石，零具象卡通五官，`1024x1024` 8-bit 不透明 sRGB 昼/夜/染色三态对齐）；
  - 全应用与官网注入磨石工坊标志性「沁透薄荷青瓷」（昼 `#F1F7F4` / `#FAFDFB` / `#216E61`，夜窑青 `#0A1315` / `#101E20` / `#7AD4C2`），升级四段瑞利薄荷青瓷天空 + 径向日晕、C1 连续三次贝塞尔丝滑流云、五层山脊受光金边、书法收尖填色芦苇叶与三缕羽状苇穗，以及 2.5D 柔光釉面咩哞双子。
- **系统锁屏播放器、实时活动与首页曲库互通交互 — *Endel*（App Store Award）× *Apple Music Classical***：
  - 锁屏封面由旧版 `320x320` 灰白画框缩略图升级为 `1024x1024` 100% 满幅无框高清草原天光绘本，消除锁屏双行重复「咩哞」前缀，接入真实整曲时长进度与系统前后切曲键（`<<` / `>>`），修复锁屏实时横幅白昼误显弯月与刺眼橙色按钮，统一为昼夜自适应薄荷青瓷毛玻璃；
  - 将全部古典与原创曲目扩充打磨为 **40 首多乐段完整室内乐整曲**（`52s–98s`，古典巴洛克 10 首 + 浪漫印象派 20 首 + 原创写意 10 首），新增 `ChamberMusicPickerSheet` 薄荷青瓷选曲半屏抽屉，实现首页顶栏、三轨调音台、满屏静观与第二栏轻音乐馆 **100% 同源互通**。
- **字体排版韵律与应用成熟度 — *Things 3*（ADA）× *(Not Boring) Weather*（ADA）**：
  - 建立 `ChimmoTypography` 衬线字距（tracking）、行距与章节呼吸留白规范，全仓 669 键 `zh-Hans`/`en` 100% 双语对齐，并通过 `ComplianceAndExportTests` 与 `TidestoneUpgradeTests` 全套工程验收断言。

## 4. 四期工程：真机截图逐像素审计（IMG_0023 / IMG_0022）与 ADA 终极质感封版（2026-12-10 完成）

### 4.1 针对真机暴露痛点的根因清除与获奖级重塑
1. **磨石设计 v3.2 抽象 2.5D 沁透薄荷青瓷图标（Light / Dark / Tinted 三态真像素重绘）**：
   - 保持应用内抽象徽章基因（层叠三层青瓷山脊 + 底部生根迎风芦苇 + 德化白瓷/深靛釉陶双圆润鹅卵石 + 微缩对称鎏金/银白角冠），彻底消除旧版交叉斜纹噪点与色带断层（引入三角形概率密度抗色带抖动）；
   - Dark 暗色图标实装独立雕刻 2.5D 青金弯月与 6 枚星点，Tinted 染色图标输出严格零色偏中性灰度浮雕（`R == G == B`），同步覆盖 `AppIcon-{Light,Dark,Tinted}.png`、`docs/assets/miemou-{day,dark}.png` 与 `mosto-works-icons-2.5d/miemou-1024.png`。
2. **锁屏媒体播放器与实时活动（Live Activity）双卡冲突根治（对标 *Endel* × *Apple Music Classical* × *Flighty*）**：
   - 修复 `Shared/TidestoneIntents.swift` `ContentState.asSharedState` 丢失 `manualScrubProgress` 与 `isNightAppearance` 导致白昼深色壁纸下锁屏现太阳、下方实时横幅却误现弯月的昼夜错位缺陷；
   - 在不设倒计时的「常伴白噪音」模式下自动抑制冗余锁屏实时活动横幅，彻底消除真机锁屏上下两张播放器叠床架屋；在专注/番茄定时模式下将锁屏横幅重塑为不抢戏的「薄荷青瓷三段天光进度条（初晴 — 云漫 — 暮合）」；
   - 绑定 `MPRemoteCommandCenter.changePlaybackPositionCommand`（`onSeek`），并将锁屏同步节流从 15 秒缩短至 3 秒，支持锁屏进度条实时顺滑拖动跳转与无重复前缀的古典曲目双行信息层级。
3. **40 首整曲自适应小节级多声部伴奏与全表面互通试听（对标 *Apple Music Classical*）**：
   - 重构 `TheoryLensEngine.buildChordSpans`，将固定 4 段和弦（导致 75 秒整曲出现 15 秒伴奏断档空洞）升级为按 `bpm` 与曲长自适应的 `6...44` 小节级连续和声织体、终止式权重与防单调声部连接；
   - 在 `SpecimenArchiveSheet`、`ChamberMusicPickerSheet`、首页独奏横幅与底部迷你播放条全面补齐可拖动进度滑轨、`MM:SS / MM:SS` 衬线等宽读数、前后切曲与一键「伴入天光声景」。
4. **播放画布 v3.0 像素级工艺、全应用衬线字阶韵律与薄荷青瓷留影卡片（对标 *Alto's Odyssey* × *Monument Valley 2* × *Things 3*）**：
   - 修复 iOS 与 Web 播放态下小羊「咩」因 `isPlaying || mieBlink < 0.35` 永久闭眼的缺陷，同步补齐德化白瓷侧耳玫瑰素胎、鎏金角高光、暖瓷腮红、`1.2px` 瞳孔高光点、远空三羽风鸟、受光芦苇金边与前景近景视差框景芦苇；
   - 将 `ResonanceCardExporter`（`1200x1540` 草甸留影与 `1080x1350` 声景卡）彻底从旧燕麦色/砖红与硬黑体迁移至磨石 BG5 沁透薄荷青瓷与夜窑深青衬线版式；全仓 `Localizable.xcstrings` 扩展至 676 键 100% 双语对齐，新增 `testPhaseIVAdaptivePolyphonySpecimenSeekingLiveActivitySyncAndCeladonKeepsakes` 验收断言。

## 5. 五期工程：全生态盲区收口、小组件显式昼夜解析、夜灯盲操与官网实时多声部室内乐工坊（2026-12-10 完成）

- [x] **桌面与待机小组件显式昼夜外观无损解析（`TidestoneModels.swift`、`TidestoneIntents.swift`、`ChimmoWidgetBundle.swift`）**：
  - 新增 `appearanceModeRaw`（`auto | day | night`）与向后兼容解码器，实装 `resolvedWidgetIsNight(systemIsDark:)`：用户显式指定「白昼」或「夜间」时，深色壁纸下的桌面与 StandBy 组件严格锁定太阳或弯月，绝不再被系统暗色环境误强制为夜景；设定「跟随系统」时在后台挂起态亦能随 iOS 昼夜动态切换。
- [x] **第二栏曲库、满屏静观与纯黑 OLED 琥珀夜灯精修（`AcousticLibraryView.swift`、`TidestoneFullScreenView.swift`、`NightLampTactileSheet.swift`）**：
  - 曲库氛围行补齐三轨声学指纹（`MiniTrioBarsView`）与衬线副标，40 首完整室内乐目录行新增实时当前伴奏/收藏计数青瓷徽章，精选轻音乐行补齐「伴奏中」态、一键伴入天光声景与跨页收藏心形对称交互；
  - 满屏静观底部青瓷控制坞在开启配乐时新增内联一键切曲键（`forward.end.fill`）及 VoiceOver 切曲动作；
  - 纯黑 `#000000` OLED 琥珀夜灯全量统一为温润衬线字阶，并在底部新增低眩光盲操「自然声轮换」与「琴音开关 / 下一首切曲」琥珀胶囊，睡前无需退回白亮界面即可盲切风雨与室内乐。
- [x] **官网在线多声部室内乐合成工坊与全站法务/文档薄荷青瓷统一（`docs/index.html`、`docs/privacy.html`、`docs/terms.html`、`docs/licenses.html`、`README.md`）**：
  - `docs/index.html` 实装 Web Audio 实时多声部室内乐音序与选曲条（毛毡钢琴、大提琴与青瓷竖琴实时演奏《吉诺佩蒂》《德彪西·月光》《圣桑·天鹅》《雨滴前奏曲》《原创·青瓷薄雾》《原创·草坡长风》及「琴音关」），与手机模拟面板及 `1200x1540` 离线留影导出联动；
  - `privacy.html`、`terms.html`、`licenses.html` 与 `README.md` 全量对齐磨石 BG5 沁透薄荷青瓷色系与 40 首完整室内乐口径，彻底肃清残余旧词与旧计数，并通过 14 道严苛工程验收门禁与 `testPhaseVWidgetExplicitAppearanceResolutionAndBackwardCompatibleDecoding` 单元测试。
