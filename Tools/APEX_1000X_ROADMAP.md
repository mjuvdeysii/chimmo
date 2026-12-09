# 咩哞 · Mie & Mou（石候核心）千倍像素级打磨路线图（ADA 终极标杆）

## 0. 核心北极星与不可逾越红线
- **产品定位**：基于平静技术（Calm Technology）与四大设计语言（人文主义极简、编辑式设计、温暖极简主义、侘寂美学）的 100% 本地离线「石候 · Tidestone」套色木刻潮汐声景钟、交互小组件、满屏桌钟、自然白噪音与 28 首双语室内乐工坊。
- **对标标杆**：Apple Design Awards 年度获奖水准（视觉与版画肌理对标传统水印套色木刻实物，交互克制度对标顶级实体钟表与艺术画册，实时音频 DSP 对标专业毛毡钢琴与物理自然声建模合成器）。
- **硬性合规与工程红线**：
  1. 100% 离线零追踪：Swift 生产源码严禁引入任何网络符号（URLSession、NWConnection、NWPathMonitor、CFNetwork、WKWebView、SFSafariViewController）。
  2. 全局零 Emoji：代码、词表、HTML、Markdown 与汇报文本严禁出现任何 Unicode Emoji。
  3. 严守 Apple 1.4.1 非医疗艺术边界：严禁出现任何睡眠疗效或医疗宣称词。
  4. 零编译警告与 100% 双语对齐：Chimmo、Shared、ChimmoWidget 零 Swift 编译警告；Localizable.xcstrings 所有键 100% 具备 zh-Hans 与 en 双语翻译。
  5. 官方视觉资产保护：严守 2.5D 声学精灵双角色造型比例与《孤礁与石径》三石潮间带版画核心识别度。

## 1. 已完成冲刺
- [x] **Sprint 0（v3.1.0 基线）**：AppIcon-Dark/Tinted TPDF 消色带与解析 SDF 圆弧重构、TidestoneBrandCrestView、320x224 七层套色木刻 LUT 与 audioEnergy 水际耦合、潮位空气感与 4 类节点泛音、锁屏 320x320 实时版画、满屏 15%-100% 床头光学调光与夜间 OLED 微移、5 秒撤销重置、ASC HTTP 500 TestFlight 容灾修复。
- [x] **Sprint 1（2026-12-09 完成）— 自然声景物理建模二代（6 种自然白噪音微观空间与有机瞬态精修）**：
  - 细雨：双非公约雨势呼吸（0.041 Hz / 0.067 Hz）+ 2 路近处二次泛音叶面滴落 + 1 路远处屋檐轻滴。
  - 溪流：左右独立错相流速 + 860-1200 Hz 卵石 SVF 中高频立体声共振 + 双路 Minnaert 上扫气泡。
  - 山风：左右独立去相关阵风包络（gustL / gustR）+ 双 Chamberlin SVF 风道 + 1.95 kHz 松针林叶沙沙气声层。
  - 远雷：三峰非对称雷声滚动包络 + 155 Hz -> 48 Hz 空气传播色散动态低通下沉。
  - 海浪：7.8s-11.4s 可变波群周期（消除 9.2s 机械循环）+ 1.15-3.4 kHz 退潮泡沫丝绒尾韵 + 来浪横向声像偏置。
  - 白噪：5.2 kHz -> 3.6 kHz 双级联 -12 dB/oct 丝绒低通滚降 + 温暖中低频衬底。
  - 共性护栏：全自然声总线新增 22 Hz 轻量 DC-Blocker 消除次声耳压，零堆内存分配；新增 `verifyWashModesGen2AcousticMetrics` 与 `TidestoneUpgradeTests.testGen2NaturalWashAcousticPurityAndStereoDecorrelation`。
- [x] **Sprint 2（2026-12-09 完成）— 毛毡钢琴与大提琴机械声学细节及 28 首室内乐微动态表现力**：
  - 立式毛毡钢琴（`.feltPiano`）：双斜率衰减（Prompt 34% + Aftersound 66%）、柔音槌非线性力度曲线（`vel^1.38`）、钢弦高音区微非谐性伸展、软毡垫 `175 Hz` 压弦瞬态与尾段制音阻尼吸收。
  - 室内大提琴（`.singingCello`）：前 `75 ms` 确定性松香弓毛擦弦起奏气声（零堆分配）、低音域木腔空气共振峰加权（`< 260 Hz`）与渐进双速率揉弦。
  - 云杉木音板共鸣：44 声部乐器总线独立接入 `210 Hz` SVF 云杉木音板共鸣染色，与自然声及干路双耳波完全隔离。
  - 28 首室内乐人文呼吸：`FeltPianoSynth.expressiveNoteDynamics` 接入 `startSpecimenAudition` 与 `updateAmbientMusicLoopForCurrentState`，提供乐句呼吸力度弧线、三和弦支柱微强调与 `0–14 ms` 微时差（Micro-Rubato）；新增 `verifyChamberGen2ExpressiveMetrics` 与 `TidestoneUpgradeTests.testGen2ChamberExpressivePhysicsAndPolyphonyHeadroom`（含 24 声部高并发零削波压测）。
- [x] **Sprint 3（2026-12-09 完成）— 水印木刻版画光学二阶进化（8 层套色分色、一文字晕染、马连擦印肌理与 1200x1540 印刷级潮笺）**：
  - `Shared/TidestonePrintCanvas.swift`：`classifyWoodcutLayer` 升级 8 层套色（新增独立第 4 层退潮湿润反光岩缘 `wetRockRimHex`）；新增 `TidestonePaletteStyle`（宣纸昼 / 玄武夜 / 纯黑 `#000000` 琥珀三套矿物色浆曲线）；天际与远海接入传统木刻一文字晕染（Bokashi Gradient）；`IntertidalTopographyLUT` 预计算 18 条确定性竹皮马连（Baren）环向擦印弧痕，零运行期堆分配。
  - `Chimmo/Domain/ResonanceCardExporter.swift`：`1200x1540` 离线潮笺升级全纸面棉宣纸纤维延伸、版画四边受压双线凹痕装裱框（Plate Mark Deboss）与双框微透石刻朱砂印泥质感。
  - `ChimmoTests/TidestoneUpgradeTests.swift`：新增 `testMokuhangaGen2EightLayerClassificationPalettesAndBarenMarks()` 单元测试。
- [x] **Sprint 4（2026-12-09 完成）— 桌面/待机 StandBy/锁屏/灵动岛全尺寸 Widget 像素级版式与零闪烁快照架构**：
  - `ChimmoWidget/ChimmoWidgetBundle.swift`：接入 `@Environment(\.widgetRenderingMode)`，在桌面染色与 StandBy 夜间红光态自动切换高对比三石矢量浮雕与 `.widgetAccentable()`；`getSnapshot` 在 `context.isPreview` 呈现半潮博物馆画廊预览态；`largeFace` 统一使用零闪烁低内存 `compactDetail: true` 8 层套色并加配 `TidestoneBrandCrestView` 眉印；全尺寸主按钮热区放大至 `36–40pt`、辅控按钮至 `32–34pt` 并补全双语无障碍标签与 `.contentShape`；锁屏圆形组件新增环周退潮进度弧与 `minimumScaleFactor(0.72)` 防英文截断，矩形组件升级为 16 刻微潮尺。
  - `ChimmoTests/TidestoneUpgradeTests.swift`：新增 `testWidgetTimelineMilestonesAndBatteryRefreshBudget()` 验证 38%/82% 关键礁石里程碑对齐及 36 条刷新预算上限。
- [x] **Sprint 5（2026-12-09 完成）— 满屏静观博物馆级常亮桌钟体验与 iPhone/iPad 横竖屏黄金分割、阻尼弹簧控制坞与调光微触感刻度**：
  - `Shared/TidestonePrintCanvas.swift`：`TidestonePlateCanvasView` 与 `TidestoneMountedPlateView` 接入可选 `paletteStyle: TidestonePaletteStyle?`（100% 向后兼容），支持直通宣纸昼 / 玄武夜 / 纯黑 `#000000` 琥珀三态色盘。
  - `Chimmo/Views/TidestoneFullScreenView.swift`：新增 `TidestoneDeskLayoutMetrics` 确定性画廊构图解算器（竖屏 `0.382/0.618` 黄金光学重心、横屏 `1440:1000` 贴合、iPad 大屏宽幅装裱与 `<395pt` 窄屏顶栏防截断）；夜间亮度 `<= 42%` 自动切入纯黑 OLED 琥珀床头模式；控制栏与无界画布切换升级为临界阻尼硬件弹簧（`response: 0.36, dampingFraction: 0.86`）；竖滑调光新增每 `10%` 刻度微触感顿挫与 12 刻光学标尺读数胶囊；横滑试读新增隐藏态三石阶段浮窗；iPad 外接键盘新增上下方向键 `±10%` 调光快捷键。
  - `ChimmoTests/TidestoneUpgradeTests.swift`：新增 `testFullScreenDeskLayoutGoldenRatioAndOLEDAmberThreshold()` 覆盖 iPhone SE、iPhone 16 Pro Max、iPad Pro 13" 与 OLED 琥珀阈值及调光刻度量化单测。
- [x] **Sprint 6（2026-12-09 完成）— 七位音符朋友与本机轻哼定频（YIN-vDSP）交互温度、静室气声底噪门限优化与水纹涟漪视觉回馈**：
  - `Chimmo/Audio/PitchDetector.swift`：`YINvDSPPitchDetector` 升级静室自适应底噪门限（按帧能量 P15/P90 动态标定 `-50 dB` 至 `-34 dB` 门限，兼顾深夜低声闭口哼唱捕捉与空调稳态底噪过滤）；`medianFilterOctaveGuard` 升级真倍频/半频折叠抗跳变；新增 `extractRobustHumFundamental` 四分位截尾稳健基频解算。
  - `Chimmo/Audio/HumCapturePipeline.swift`：实时追踪新增 `@Published liveDetectedHz`、门限平滑下探至 `0.0028` 适配轻声哼唱，并统一接入 `extractRobustHumFundamental`。
  - `Chimmo/Views/ResonanceFieldView.swift` & `Chimmo/Views/CharacterSoundTestView.swift`：`HumResonanceSheet` 升级为三环同心潮间带水纹涟漪画布并叠印实时 `~Hz` 锁定读数胶囊；七位音符朋友室内乐房升级为多声部并发水纹涟漪光环（支持快速连点合奏与 `reduceMotion` 降级）。
  - `ChimmoTests/TidestoneUpgradeTests.swift`：新增 `testYINGen2QuietRoomFloorOctaveGuardAndRobustHumFundamental()` 覆盖 `-45 dBFS` 轻声哼唱锁定、静室底噪零误触发与倍频毛刺四分位抗扰。
- [x] **Sprint 7（2026-12-09 完成）— 离线潮笺（Tide Postcard）标本馆级收藏册与 7 日静听足迹版画化重构**：
  - `Chimmo/Domain/BrainwaveModels.swift`：`ResonanceStatsStore` 新增 `TidestonePostcardRecord` 本机离线潮笺收藏模型（上限 36 枚、60 秒内同内容去重、向后兼容解码并在重置聆听统计时自动保留收藏册与偏好）。
  - `Chimmo/Views/ResonanceFieldView.swift`：`ResonanceCardShareSheet` 保存潮笺到相册后自动同步归档至本机潮笺收藏册。
  - `Chimmo/Views/AtelierSettingsView.swift`：7 日聆听足迹从普通矩形柱重构为木刻水平水纹刀痕 + 圆顶潮石单柱 + 水际浪花脊线的版画潮汐图；新增横向滚动「潮笺收藏册」标本架（微缩毛边版画 + 朱砂印章 + 题字日期）及 `TidestonePostcardArchiveDetailSheet` 高清二次导出与删除预览表。
  - `ChimmoTests/TidestoneUpgradeTests.swift`：新增 `testOfflinePostcardHerbariumPersistenceDeduplicationAndResetPreservation()` 验证持久化、去重、删除与重置保护。
- [x] **Sprint 8（2026-12-09 完成）— 全感官无障碍标杆（VoiceOver 潮位空间转子、Dynamic Type AX5 极端字号零截断与高对比度适配）**：
  - `Chimmo/Theme/ChimmoDesignLanguage.swift`：新增 `TidestoneAccessibilityDescriptor` 纯函数空间潮位播报描述器（受控披露余时与静观亮度、防 NaN 越界）、三石节点步进器（`0% -> 50% -> 90%`）与 AX1–AX5 堆叠及 6/3/2 列自适应网格决策器。
  - `Chimmo/Views/ResonanceFieldView.swift`：首页石候版画接入完整 VoiceOver 空间潮位播报与 5 项自定义动作（满屏静观、轻拨琴声、切换下一白噪音、看余时、上下石标跳转）；顶栏、读潮条、三模式切换、专注/白噪时长芯片、番茄预设、六颗自然声石（AX3–AX5 自动 2 列防截断）与底部主操作行全面升级 AX5 零截断自适应流式排版；`TidestoneRulerControl` 增强高对比度刻度线、节点圆点与朱砂指针。
  - `Chimmo/Views/TidestoneFullScreenView.swift`：满屏版画新增完整 VoiceOver 空间播报、`accessibilityAdjustableAction`（未锁时上下轻扫调水位，锁定后自动切为床头光学调光）与 6 项自定义动作；顶栏、底部操控坞与底部静观条全面支持 AX5 流式折行与 `reduceTransparency` / `colorSchemeContrast == .increased` 实色描边强化。
  - `Chimmo/Resources/Localizable.xcstrings` & `ChimmoTests/TidestoneUpgradeTests.swift`：新增 8 条 `zh-Hans`/`en` 双语 VoiceOver 动作键（总计 594 键 100% 对齐），并追加 `testAccessibilitySpatialTideDescriptorMilestonesAndAX5LayoutMetrics()` 单元测试。

- [x] **Sprint 9（2026-12-09 完成）— 实时音频线程零锁零分配硬化与耳机拔插/来电中断/后台低功耗无缝恢复状态机单测**：
  - `Chimmo/Audio/HalfDuplexAudioRouter.swift`：新增纯值类型 `AcousticRouteLifecycleStateMachine`（`Equatable`, `Sendable`），确定性建模空闲/播放/来电中断保床/耳机拔出暂停/录音半双工挂起/后台低功耗释放 6 态与 11 类系统事件迁移。
  - `Chimmo/Audio/FeltPianoSynth.swift`：双总线实时渲染闭包接入零堆分配 `RenderContinuityGuard`（锁竞争时以 `0.92` 指数平滑衰减替代硬归零阶跃，消除爆音毛刺）；补齐 `AVAudioSession.interruptionNotification` 监听并与 `didBecomeInactiveNotification` / `resumptionRecommendationNotification` / `routeChangeNotification` / `mediaServicesWereResetNotification` 统一收口至 `lifecycleSM` 去重调度；新增 `onPlaybackResumedBySystem`、`renderContentionDecayBlock` 与 `verifyRealTimeContinuityAndSampleRateHardening`（44.1 kHz / 48 kHz 双采样率一致性校验）。
  - `Chimmo/Views/ResonanceViewModel.swift`：接入 `onPlaybackResumedBySystem` -> `resumeFromSystemInterruption()`，来电中断保床挂起并在系统许可恢复后自动重新锚定石候潮汐时钟、平滑淡入声景并同步小组件与锁屏媒体信息。
  - `ChimmoTests/TidestoneUpgradeTests.swift`：新增 `testAcousticRouteLifecycleStateMachineTransitions()` 与 `testRealTimeAudioContinuityGuardAndSampleRateHardening()`。

## 2. 待推进冲刺序列
- [ ] **Sprint 10** — Web 在线版画声景台（docs/index.html）与原生 iOS 体验像素级同频升级。
- [ ] **Sprint 11** — 全链路四席盲测组终极红队盲审、冷启动首帧耗时压缩与 ADA 封版总检。
