import SwiftUI

/// Interactive Editorial Monograph: `石候手记 · 平静技术与读潮法`
/// Unifies Tidestone's 3-Stone Intertidal Reading Guide, Calm Technology peripheral philosophy,
/// the Four Design Languages (Humanistic Minimalism, Editorial Design, Warm Minimalism, Wabi-Sabi),
/// and Home/Lock/StandBy Widget placement instructions.
public struct TidestoneGuideSheet: View {
    @ObservedObject public var vm: ResonanceViewModel
    public let palette: ChimmoPalette

    @Environment(\.dismiss) private var dismiss
    @State private var previewStage: TidestoneStage = .flood

    public init(vm: ResonanceViewModel, palette: ChimmoPalette) {
        self.vm = vm
        self.palette = palette
    }

    public var body: some View {
        let seaAccent = palette.celadonAccent

        NavigationStack {
            ZStack {
                AmbientPaperBackdrop(palette: palette, tint: seaAccent)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 22) {
                        introEditorialHeader(seaAccent: seaAccent)

                        interactiveThreeStoneSpecimen(seaAccent: seaAccent)

                        widgetAndFullScreenUsageCard(seaAccent: seaAccent)

                        calmPhilosophyFourPillarsSection(seaAccent: seaAccent)
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 12)
                    .padding(.bottom, 32)
                }
            }
            .navigationTitle(String(localized: "ts_guide_nav_title", defaultValue: "石候手记 · 如何读潮"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(String(localized: "action_done", defaultValue: "完成")) {
                        dismiss()
                    }
                    .frame(minWidth: 44, minHeight: 44)
                }
            }
        }
    }

    private func introEditorialHeader(seaAccent: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                ChimmoCraftMark(.tidestoneReef, color: seaAccent, secondaryColor: palette.homeAnchor)
                    .frame(width: 22, height: 22)
                Text("CALM TECHNOLOGY · TIDESTONE")
                    .font(.system(size: 11, weight: .bold, design: .serif))
                    .tracking(1.6)
                    .foregroundStyle(palette.homeAnchor)
            }

            Text(String(localized: "ts_guide_headline", defaultValue: "把这片海放在视野一角。三块石头，足够读出一段时间。"))
                .font(.system(.title3, design: .serif).weight(.bold))
                .foregroundStyle(palette.primaryInk)
                .fixedSize(horizontal: false, vertical: true)

            Text(String(localized: "ts_guide_calm_lead", defaultValue: "平静技术（Calm Technology）主张技术应退居注意力的外周边缘：不弹窗、不催促、不用跳动的倒计时秒数制造紧迫感，让你把全部心神留给真正重要的事。"))
                .font(.subheadline)
                .foregroundStyle(palette.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func interactiveThreeStoneSpecimen(seaAccent: Color) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ChimmoSectionTitle(
                title: String(localized: "ts_guide_3stones_title", defaultValue: "三石读潮法"),
                detail: String(localized: "ts_guide_shared_plate", defaultValue: "共用一张原创地形底版"),
                isNight: palette.isNight,
                tint: seaAccent
            )

            VStack(spacing: 12) {
                TidestoneMountedPlateView(
                    ebbProgress: previewStage.representativeProgress,
                    isNight: palette.isNight,
                    wash: TidestoneWashDescriptor(rawValue: vm.washKind.rawValue) ?? .kilnOvertone,
                    isPlaying: false,
                    showSignature: true,
                    compactDetail: false
                )

                HStack(spacing: 8) {
                    ForEach(TidestoneStage.allCases) { stage in
                        let selected = (previewStage == stage)
                        Button {
                            withAnimation(.easeInOut(duration: 0.22)) {
                                previewStage = stage
                            }
                            if vm.hapticsEnabled {
                                AcousticHapticsEngine.shared.playScrubTick()
                            }
                        } label: {
                            VStack(spacing: 3) {
                                Text(stage.title)
                                    .font(.system(.subheadline, design: .serif).weight(.bold))
                                Text(stage.compactReading)
                                    .font(.caption2)
                                    .opacity(0.86)
                            }
                            .foregroundStyle(selected ? palette.contrastInkOnAccent : palette.primaryInk)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .frame(minHeight: ChimmoAffordance.minHitTarget)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(selected ? seaAccent : palette.insetStageSurface)
                            )
                        }
                        .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
                    }
                }

                Text(previewStage.readingCaption)
                    .font(.system(.subheadline, design: .serif))
                    .foregroundStyle(palette.primaryInk)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 4)
            }
            .padding(14)
            .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.card)
        }
    }

    private func widgetAndFullScreenUsageCard(seaAccent: Color) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ChimmoSectionTitle(
                title: String(localized: "ts_guide_surfaces_title", defaultValue: "小组件与屏幕满屏交互"),
                detail: nil,
                isNight: palette.isNight,
                tint: palette.homeAnchor
            )

            VStack(alignment: .leading, spacing: 14) {
                usageRow(
                    symbol: .fullScreenFrame,
                    title: String(localized: "ts_guide_surf_full_t", defaultValue: "桌边满屏静观（横竖屏常亮）"),
                    body: String(localized: "ts_guide_surf_full_b", defaultValue: "轻点首页版画即入满屏。横放桌边支架可作全屏版画潮汐钟；轻点画面随时切白噪音、专注或番茄循环，想看精确分钟再点「看余时」。"),
                    tint: seaAccent
                )

                Divider().overlay(palette.divider)

                usageRow(
                    symbol: .soundLibrary,
                    title: String(localized: "ts_guide_surf_widget_t", defaultValue: "桌面与待机交互小组件（Widget）"),
                    body: String(localized: "ts_guide_surf_widget_b", defaultValue: "长按 iPhone 桌面点左上角「+」搜索「咩哞」，添加小号、中号或大号「石候潮汐」组件。无需打开应用，直接在桌面点按即可开始退潮、切换番茄或换细雨/海浪白噪音。"),
                    tint: palette.homeAnchor
                )

                Divider().overlay(palette.divider)

                usageRow(
                    symbol: .pomodoroCycle,
                    title: String(localized: "ts_guide_surf_island_t", defaultValue: "灵动岛礁石与番茄涨退潮"),
                    body: String(localized: "ts_guide_surf_island_b", defaultValue: "切去处理其他工作时，灵动岛默认不显示催促读秒，只以露出的 1 至 3 块礁石安静提示进度；番茄模式下退潮专注、涨潮休整，以五度毛毡琴音温和衔接。"),
                    tint: palette.nightLampGold
                )
            }
            .padding(16)
            .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.card)
        }
    }

    private func calmPhilosophyFourPillarsSection(seaAccent: Color) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ChimmoSectionTitle(
                title: String(localized: "ts_guide_pillars_title", defaultValue: "平静技术 · 四维设计语言"),
                detail: nil,
                isNight: palette.isNight,
                tint: seaAccent
            )

            VStack(spacing: 10) {
                ForEach(CalmAestheticPillar.all) { pillar in
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(pillar.chineseTitle)
                                .font(.system(.subheadline, design: .serif).weight(.bold))
                                .foregroundStyle(palette.primaryInk)
                            Text(pillar.englishTitle)
                                .font(.system(.caption, design: .serif).italic())
                                .foregroundStyle(palette.homeAnchor)
                        }
                        Text(pillar.essence)
                            .font(.caption)
                            .foregroundStyle(palette.secondaryInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.inner)
                }
            }
        }
    }

    private func usageRow(symbol: ChimmoCraftSymbol, title: String, body: String, tint: Color) -> some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(palette.insetStageSurface)
                    .frame(width: 36, height: 36)
                ChimmoCraftMark(symbol, color: tint)
                    .frame(width: 18, height: 18)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(.subheadline, design: .serif).weight(.bold))
                    .foregroundStyle(palette.primaryInk)
                Text(body)
                    .font(.caption)
                    .foregroundStyle(palette.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
