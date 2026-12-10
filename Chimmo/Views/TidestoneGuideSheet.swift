import SwiftUI

/// Interactive Open-Vellum Editorial Monograph: `咩哞手记 · 天光与静听`
/// Introduces Mie & Mou's 3-Stage Prairie Skylight time perception (`初晴 -> 云漫 -> 暮合`),
/// Calm Technology peripheral philosophy, Four Design Pillars, and Widget / Full-Screen usage.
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
                AmbientPaperBackdrop(palette: palette, tint: seaAccent, weatherWash: vm.washKind)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 30) {
                        introEditorialHeader(seaAccent: seaAccent)

                        interactiveSkylightSpecimen(seaAccent: seaAccent)

                        widgetAndFullScreenUsageSection(seaAccent: seaAccent)

                        calmPhilosophyFourPillarsSection(seaAccent: seaAccent)
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, 16)
                    .padding(.bottom, 38)
                }
            }
            .navigationTitle(String(localized: "ts_guide_nav_title", defaultValue: "咩哞手记 · 天光与静听"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(String(localized: "action_done", defaultValue: "完成")) {
                        dismiss()
                    }
                    .font(ChimmoTypography.control(.subheadline, weight: .semibold))
                    .frame(minWidth: ChimmoAffordance.minHitTarget, minHeight: ChimmoAffordance.minHitTarget)
                }
            }
        }
    }

    private func introEditorialHeader(seaAccent: Color) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 9) {
                TidestoneBrandCrestView(isNight: palette.isNight, size: 26)
                Text("CALM TECHNOLOGY · MIE & MOU")
                    .font(ChimmoTypography.controlFixed(size: 11, weight: .bold))
                    .tracking(1.4)
                    .foregroundStyle(seaAccent)
            }

            Text(String(localized: "ts_guide_headline", defaultValue: "把这片山坡放在视野一角。天光与流云，足够读出一段时间。"))
                .font(ChimmoTypography.poetic(.title3, weight: .bold))
                .tracking(0.35)
                .lineSpacing(3.5)
                .foregroundStyle(palette.primaryInk)
                .fixedSize(horizontal: false, vertical: true)

            Text(String(localized: "ts_guide_calm_lead", defaultValue: "平静技术（Calm Technology）主张技术应退居注意力的外周边缘：不弹窗、不催促、不用跳动的倒计时秒数制造紧迫感，让你把全部心神留给手边真正重要的事。"))
                .font(ChimmoTypography.body(.subheadline))
                .lineSpacing(ChimmoTypography.bodyLineSpacing)
                .foregroundStyle(palette.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func interactiveSkylightSpecimen(seaAccent: Color) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            ChimmoSectionTitle(
                title: String(localized: "ts_guide_3stones_title", defaultValue: "三段天光感知"),
                detail: String(localized: "ts_guide_shared_plate", defaultValue: "晨昏光影连续推移"),
                isNight: palette.isNight,
                tint: seaAccent
            )

            TidestoneMountedPlateView(
                ebbProgress: previewStage.representativeProgress,
                isNight: palette.isNight,
                wash: vm.currentTidestoneWashDescriptor,
                isPlaying: false,
                showSignature: true,
                compactDetail: false
            )
            .shadow(color: palette.elevationShadow(dayOpacity: 0.08, nightOpacity: 0.30), radius: 14, y: 6)

            // 3 Raised 2.5D Tactile Stage Keycap Buttons (unmistakably interactive!)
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
                                .font(ChimmoTypography.control(.subheadline, weight: .bold))
                                .foregroundStyle(selected ? palette.contrastInkOnAccent : palette.primaryInk)
                            Text(stage.compactReading)
                                .font(ChimmoTypography.caption(.caption2))
                                .foregroundStyle(selected ? palette.contrastInkOnAccent.opacity(0.88) : seaAccent)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .frame(minHeight: ChimmoAffordance.minHitTarget)
                        .chimmoTactileKeycap(
                            palette: palette,
                            tint: seaAccent,
                            isSelected: selected,
                            cornerRadius: 14
                        )
                    }
                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.1))
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }

            Text(previewStage.readingCaption)
                .font(ChimmoTypography.poetic(.subheadline, weight: .regular))
                .lineSpacing(ChimmoTypography.bodyLineSpacing)
                .foregroundStyle(palette.primaryInk)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func widgetAndFullScreenUsageSection(seaAccent: Color) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            ChimmoSectionTitle(
                title: String(localized: "ts_guide_surfaces_title", defaultValue: "小组件与满屏桌边陪伴"),
                detail: nil,
                isNight: palette.isNight,
                tint: seaAccent
            )

            VStack(alignment: .leading, spacing: 16) {
                usageRow(
                    symbol: .fullScreenFrame,
                    title: String(localized: "ts_guide_surf_full_t", defaultValue: "桌边满屏静观（横竖屏常亮）"),
                    body: String(localized: "ts_guide_surf_full_b", defaultValue: "轻点首页山坡视窗即入满屏。横放桌边支架可作常亮微缩自然绘本窗；上下轻滑无级调节床头亮度，想看精确分钟再点「看余时」。"),
                    tint: seaAccent
                )

                Divider().overlay(palette.divider.opacity(0.65))

                usageRow(
                    symbol: .soundLibrary,
                    title: String(localized: "ts_guide_surf_widget_t", defaultValue: "桌面与待机交互小组件（Widget）"),
                    body: String(localized: "ts_guide_surf_widget_b", defaultValue: "长按 iPhone 桌面点左上角「+」搜索「咩哞」，添加小号、中号或大号桌面组件。无需打开应用，直接在桌面点按即可开启专注、切换番茄或换细雨/溪流白噪音。"),
                    tint: palette.harmonyWash
                )

                Divider().overlay(palette.divider.opacity(0.65))

                usageRow(
                    symbol: .pomodoroCycle,
                    title: String(localized: "ts_guide_surf_island_t", defaultValue: "灵动岛天光与番茄节律"),
                    body: String(localized: "ts_guide_surf_island_b", defaultValue: "切去处理其他工作时，灵动岛默认不显示催促读秒，只以 1 至 3 枚天光星点安静提示进度；番茄模式下专注与小憩以五度毛毡琴音温和衔接。"),
                    tint: palette.nightLampGold
                )
            }
            .padding(16)
            .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.card)
        }
    }

    private func calmPhilosophyFourPillarsSection(seaAccent: Color) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            ChimmoSectionTitle(
                title: String(localized: "ts_guide_pillars_title", defaultValue: "平静技术 · 四维设计语言"),
                detail: nil,
                isNight: palette.isNight,
                tint: seaAccent
            )

            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(CalmAestheticPillar.all.enumerated()), id: \.element.id) { idx, pillar in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(pillar.chineseTitle)
                                .font(ChimmoTypography.title(.subheadline, weight: .bold))
                                .foregroundStyle(palette.primaryInk)
                            Text(pillar.englishTitle)
                                .font(ChimmoTypography.poetic(.caption, weight: .regular).italic())
                                .foregroundStyle(seaAccent)
                        }
                        Text(pillar.essence)
                            .font(ChimmoTypography.body(.caption))
                            .lineSpacing(3.8)
                            .foregroundStyle(palette.secondaryInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 13)

                    if idx < CalmAestheticPillar.all.count - 1 {
                        Divider().overlay(palette.divider.opacity(0.55))
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
            .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.card)
        }
    }

    private func usageRow(symbol: ChimmoCraftSymbol, title: String, body: String, tint: Color) -> some View {
        HStack(alignment: .top, spacing: 13) {
            ChimmoCraftMark(symbol, color: tint)
                .frame(width: 18, height: 18)
                .frame(width: 35, height: 35)
                .background(
                    Circle().fill(tint.opacity(palette.isNight ? 0.16 : 0.10))
                )
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(ChimmoTypography.title(.subheadline, weight: .bold))
                    .foregroundStyle(palette.primaryInk)
                Text(body)
                    .font(ChimmoTypography.body(.caption))
                    .lineSpacing(3.8)
                    .foregroundStyle(palette.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
