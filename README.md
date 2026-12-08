# 咩哞 · Mie & Mou (`app.chimmo`)

基于平静技术（Calm Technology）与原创数字木刻版画《石候 · Tidestone》打造的 100% 本地离线潮汐声景钟、自然白噪音与室内乐工坊（Native Swift / SwiftUI / WidgetKit / ActivityKit / AppIntents / AVFAudio / Accelerate vDSP / Core Haptics）。

## 核心理念：平静技术 × 三石读潮

- **平静技术（Calm Technology）**：承袭 Mark Weiser 与 Amber Case 的外周注意力哲学，融合人文主义极简、编辑式设计、温暖极简主义与侘寂美学四维设计语言——不弹窗、不催促、不用跳动的数字秒表制造盯表紧迫感。
- **石候三石读潮（《孤礁与石径 · Intertidal Study》）**：全端共用同一张二维连续潮间带地形底版，不靠数字倒计时，仅凭露出的礁石数量在余光里安静读出一段时间：
  - **满潮（1 石）**：孤礁初露水面，一段专注或陪伴刚刚开始。
  - **半潮（2 石）**：中间石脊显露，近岸小石仍在水中，时间行至中途。
  - **潮尽（3 石）**：三块石头与岸相连，画面安静停驻，等你抬眼。

## 双主交互面与三页架构

1. **桌面 / 锁屏 / 灵动岛小组件套件（`ChimmoWidget`）**：
   - **桌面与待机（StandBy）交互小组件**：支持小号、中号、大号三种版画画幅，无需打开主应用即可直接在桌面一键开始退潮专注、切换番茄潮汐或轮换 6 种自然白噪音。
   - **锁屏三石组件与灵动岛实时活动**：锁屏圆形/矩形/行内组件及灵动岛紧凑态默认隐藏读秒，仅以 1 至 3 块礁石安静提示进度；番茄模式下退潮专注、涨潮休整一目了然。
   - **控制中心与操作按钮（ControlWidget）**：下拉控制中心一键启停「石候白噪音」或「石候退潮专注」。
2. **屏幕满屏静观（`TidestoneFullScreenView`）**：
   - 轻点首页版画即入横竖屏自适应常亮的桌边版画潮汐钟（支持「纸框装裱」与「无界满屏」切换，内置夜间 4 分钟微幅 Lissajous 像素位移 OLED 护屏）。
   - 90% 以上留给 320×224 亚像素套色木刻海水与三块浮雕礁石；上下轻滑画面即可 15%–100% 无级调暗静观亮度（不改系统全局亮度），轻点任意处唤出宣纸半透控制坞切换 **白噪音 / 专注退潮 / 番茄潮汐**、点按 **看余时**、5 秒无弹窗撤销复归或印制 **1200×1540 潮笺**。
3. **三页清晰结构（石候 / 曲库 / 我的）**：
   - **石候（Tidestone）**：装裱版画主画幅、50 刻手绘潮尺试读、24 秒试映、三大模式（专注退潮 / 番茄潮汐 / 常伴白噪音）、6 种物理建模自然声（细雨 / 溪流 / 山风 / 远雷 / 海浪 / 白噪）、可折叠三轨声景细调（自然声 + 立体声/外放柔波 + 轻音乐）、纯黑 `#000000` OLED 琥珀夜灯与 `1200×1540` 离线潮笺印制。
   - **曲库（Library）**：Otto 声波山谷的 **7 位音符朋友室内乐房**（支持一键合奏 Do·Mi·Sol）、12 组昼夜氛围搭配、8 枚精选轻音乐胶囊与 **28 首中英双语古典公版及原创室内乐**。
   - **我的（Atelier）**：本机近 7 天聆听留痕与潮尽回合统计、石候手记（三石读潮法与四维平静美学）、本机内存轻哼找同频（YIN-vDSP，零落盘）、昼夜纸墨主题与透明隐私边界。

## 工程构建

本仓库通过 XcodeGen 从 `project.yml` 动态生成双 Target 工程（`Chimmo` 主应用 + `ChimmoWidget` 扩展，`Chimmo.xcodeproj/` 不纳入 Git 版本管理）：

```bash
xcodegen generate && xcodebuild \
  -project Chimmo.xcodeproj \
  -scheme Chimmo \
  -destination 'generic/platform=iOS' \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGNING_IDENTITY="" \
  build-for-testing
```

## 文档索引

- [App Store 发布与合规核对](docs/APP_STORE_1.0.md)
- [TestFlight 外测与公测指南](docs/TESTFLIGHT_PUBLIC_BETA.md)
- [声学工程与零依赖方法论](docs/METHODOLOGY.md)
- [石候版画与平静技术设计宪章](docs/CHARTER.md)
- [角色与图标资产规范](docs/IP.md)
- 官网支持与交互体验页：[官网主页与在线石候](docs/index.html) · [隐私声明](docs/privacy.html) · [使用条款](docs/terms.html) · [公版致谢](docs/licenses.html)

## 合规与隐私底线

- **100% 离线零追踪**：零第三方 SDK、零广告、零分析统计、零出站网络请求；主应用与小组件 `PrivacyInfo.xcprivacy` 仅申报必要本地状态与单调计时 API（`CA92.1` / `1C8F.1` / `35F9.1`）。
- **严格非医疗边界（Apple Guideline 1.4.1）**：本应用属于平静技术时间感知、声音艺术与日常放松专注陪伴工具，非医疗器械，不作任何临床疗效宣称，并在端内及网页端明确提示 40 Hz 脉冲人群注意事项。
