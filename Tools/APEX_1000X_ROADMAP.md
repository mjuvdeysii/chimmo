# 咩哞 · Mie & Mou 光影微缩自然绘本重构与 ADA 终极路线图

## 0. 核心北极星与不可逾越红线（2026-12-09 锁定）
- **产品原创定位**：100% 回归《咩哞 · Mie & Mou》原创品牌与世界观——基于平静技术（Calm Technology，无跳秒倒计时焦虑，用余光感知时间流逝）打造的**纯平滑矢量光影微缩自然绘本《山坡与天光》**、6 种二代物理建模自然白噪音与 28 首双语室内乐工坊。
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

## 2. ADA 封版状态
- **全部 14 轮千倍打磨冲刺均已圆满收官**，经全链路红队盲审与 9 项发布前静态/资源/语法/合规门禁零警告通过，已达到 Apple Design Awards 级可提交封版状态。
