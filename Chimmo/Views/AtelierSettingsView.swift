import SwiftUI

struct AtelierSettingsView: View {
    @ObservedObject public var vm: ResonanceViewModel
    public let palette: ChimmoPalette

    @Environment(\.dismiss) private var dismiss
    @State private var showResetConfirmation: Bool = false
    @State private var inspectingPostcard: ResonanceStatsStore.TidestonePostcardRecord? = nil
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    let recall: (ResonanceStatsStore.TidestonePostcardRecord) -> Void
    init(vm: ResonanceViewModel, palette: ChimmoPalette, recall: @escaping (ResonanceStatsStore.TidestonePostcardRecord) -> Void) {
        self.recall = recall
        self.vm = vm
        self.palette = palette
    }

    private var isIncreasedContrast: Bool {
        contrast == .increased
    }

    private var hairlineBorderColor: Color {
        if isIncreasedContrast {
            return palette.celadonAccent.opacity(palette.isNight ? 0.56 : 0.44)
        }
        return palette.isNight
            ? palette.celadonAccent.opacity(0.18)
            : Color(hex: 0x216E61).opacity(0.11)
    }

    private var hairlineBorderWidth: CGFloat {
        isIncreasedContrast ? 1.5 : (reduceTransparency ? 1.0 : 0.65)
    }

    private var appVersionLabel: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "3.1.0"
        return String(format: String(localized: "atelier_version_fmt", defaultValue: "野序 · Fieldscore %@ · 100%% 本地离线"), short)
    }

    public var body: some View {
        let accent = palette.celadonAccent

        NavigationStack {
            ZStack {
                AmbientPaperBackdrop(palette: palette, tint: accent, weatherWash: vm.washKind)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 24) {
                        if !vm.stats.snapshot.savedPostcards.isEmpty {
                            postcardHerbariumSection(accent: accent)
                        }

                        listeningSummaryCard(accent: accent)

                        appearanceAndHapticsSection(accent: accent)

                        guildAndComplianceSection(accent: accent)

                        footerCrest
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                    .padding(.bottom, 24)
                }
            }
            .navigationTitle(String(localized: "tab_atelier", defaultValue: "我的"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "action_done", defaultValue: "完成")) { dismiss() }
                }
            }
            .sheet(isPresented: $vm.isTidestoneGuidePresented) {
                TidestoneGuideSheet(vm: vm, palette: palette)
            }
            .sheet(item: $inspectingPostcard) { record in
                TidestonePostcardArchiveDetailSheet(
                    record: record,
                    palette: palette,
                    hapticsEnabled: vm.hapticsEnabled,
                    recall: { record in
                        inspectingPostcard = nil
                        recall(record)
                    },
                    onUpdateInscription: { newText in
                        if let updated = vm.stats.updatePostcardInscription(id: record.id, inscription: newText) {
                            inspectingPostcard = updated
                        }
                    },
                    onDelete: {
                        vm.stats.deletePostcardRecord(id: record.id)
                        inspectingPostcard = nil
                    }
                )
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
            }
        }
    }

    // MARK: - My Music Collection Hub (`我的音乐藏馆`)

    private func listeningSummaryCard(accent: Color) -> some View {
        let snap = vm.stats.snapshot
        let reflection = ResonanceKinematics.gentleCompanionMessage(
            totalMinutes: snap.totalMinutes,
            frissonCount: snap.frissonReleasesCount,
            favoriteBand: vm.stats.favoriteBand
        )

        let footprint = vm.stats.last7DaysFootprint()
        let weekTotal = vm.stats.last7DaysTotalMinutes
        let maxDayMinutes = max(15, footprint.map(\.minutes).max() ?? 15)

        return VStack(alignment: .leading, spacing: 14) {
            ChimmoSectionTitle(
                title: String(localized: "atelier_footprint_title", defaultValue: "近 7 天聆听"),
                detail: weekTotal > 0
                    ? String(format: String(localized: "atelier_footprint_week_fmt", defaultValue: "本周 %lld 分"), weekTotal)
                    : String(localized: "atelier_local_only", defaultValue: "仅存本机"),
                isNight: palette.isNight,
                tint: accent
            )

            Text(snap.totalMinutes > 0
                 ? reflection
                 : String(localized: "atelier_footprint_empty", defaultValue: "开始聆听后，这里会自动记录你每天的陪伴时长。"))
                .font(ChimmoTypography.body(.subheadline))
                .lineSpacing(ChimmoTypography.bodyLineSpacing)
                .foregroundStyle(palette.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 10) {
                ZStack(alignment: .bottom) {
                    Canvas { ctx, size in
                        let waterlineY = size.height - 25
                        var horizon = Path()
                        horizon.move(to: CGPoint(x: 4, y: waterlineY))
                        horizon.addLine(to: CGPoint(x: size.width - 4, y: waterlineY))
                        ctx.stroke(horizon, with: .color(palette.divider), lineWidth: 0.75)
                        for row in 1...3 {
                            let y = waterlineY - CGFloat(row) * 14.0
                            var gouge = Path()
                            gouge.move(to: CGPoint(x: 8, y: y))
                            gouge.addLine(to: CGPoint(x: size.width - 8, y: y))
                            ctx.stroke(
                                gouge,
                                with: .color(palette.secondaryInk.opacity(palette.isNight ? 0.11 : 0.08)),
                                style: StrokeStyle(lineWidth: 0.7, dash: [5, 5])
                            )
                        }
                    }
                    .allowsHitTesting(false)

                    HStack(alignment: .bottom, spacing: 6) {
                        ForEach(footprint) { day in
                            let barAccent = day.band?.accentColor(isNight: palette.isNight) ?? accent
                            let ratio = day.minutes > 0 ? max(0.24, min(1.0, CGFloat(day.minutes) / CGFloat(maxDayMinutes))) : 0.10
                            let voText: String = {
                                if day.minutes > 0 {
                                    let bandName = day.band?.shortActionLabel ?? vm.selectedBand.shortActionLabel
                                    return String(
                                        format: String(localized: "footprint_day_vo_fmt", defaultValue: "%@，%lld 分钟，%@"),
                                        day.dayLabel,
                                        Int64(day.minutes),
                                        bandName
                                    )
                                }
                                return String(
                                    format: String(localized: "footprint_day_empty_vo_fmt", defaultValue: "%@，暂无记录"),
                                    day.dayLabel
                                )
                            }()

                            VStack(spacing: 5) {
                                Text(day.minutes > 0 ? "\(day.minutes)" : " ")
                                    .font(ChimmoTypography.metric(.caption2, weight: .semibold))
                                    .foregroundStyle(day.minutes > 0 ? barAccent : Color.clear)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)

                                ZStack(alignment: .bottom) {
                                    UnevenRoundedRectangle(
                                        topLeadingRadius: 12,
                                        bottomLeadingRadius: 3,
                                        bottomTrailingRadius: 3,
                                        topTrailingRadius: 12,
                                        style: .continuous
                                    )
                                    .fill(day.minutes > 0 ? barAccent : palette.cardSurface.opacity(palette.isNight ? 0.45 : 0.90))
                                    .frame(height: 54 * ratio)
                                    .overlay(alignment: .top) {
                                        if day.minutes > 0 {
                                            Capsule()
                                                .fill(Color.white.opacity(palette.isNight ? 0.22 : 0.35))
                                                .frame(height: 2)
                                                .padding(.horizontal, 6)
                                                .padding(.top, 3)
                                        }
                                    }
                                }

                                Text(day.dayLabel)
                                    .font(ChimmoTypography.control(.caption2, weight: day.isToday ? .bold : .medium))
                                    .foregroundStyle(day.isToday ? barAccent : palette.secondaryInk)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                            }
                            .padding(.vertical, 6)
                            .padding(.horizontal, 2)
                            .frame(maxWidth: .infinity)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(day.isToday ? barAccent.opacity(palette.isNight ? 0.14 : 0.08) : Color.clear)
                            )
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(voText)
                        }
                    }
                }
                .frame(minHeight: 100, alignment: .bottom)

                ChimmoFlowRow(spacing: 12, lineSpacing: 6) {
                    ForEach(BrainwaveBand.allCases) { band in
                        HStack(spacing: 4) {
                            Circle()
                                .fill(band.accentColor(isNight: palette.isNight))
                                .frame(width: 6, height: 6)
                            Text(band.shortActionLabel)
                                .font(ChimmoTypography.caption(.caption2, weight: .medium))
                                .foregroundStyle(palette.secondaryInk)
                                .lineLimit(1)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 2)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(palette.insetStageSurface.opacity(palette.isNight ? 0.56 : 0.62))
            )

            if type >= .xxLarge {
                VStack(spacing: 8) {
                    statTile(value: "\(snap.totalMinutes)", label: String(localized: "stat_minutes", defaultValue: "累计分钟"), accent: accent)
                    statTile(value: "\(snap.sessionsCompleted)", label: String(localized: "ts_stat_tides", defaultValue: "完成专注"), accent: palette.harmonyWash)
                    statTile(value: "\(snap.frissonReleasesCount)", label: String(localized: "stat_frisson", defaultValue: "即兴琴声"), accent: palette.nightLampGold)
                }
            } else {
                HStack(spacing: 8) {
                    statTile(value: "\(snap.totalMinutes)", label: String(localized: "stat_minutes", defaultValue: "累计分钟"), accent: accent)
                    statTile(value: "\(snap.sessionsCompleted)", label: String(localized: "ts_stat_tides", defaultValue: "完成专注"), accent: palette.harmonyWash)
                    statTile(value: "\(snap.frissonReleasesCount)", label: String(localized: "stat_frisson", defaultValue: "即兴琴声"), accent: palette.nightLampGold)
                }
            }

            if snap.totalMinutes > 0 || snap.sessionsCompleted > 0 || snap.frissonReleasesCount > 0 {
                Button(role: .destructive) {
                    showResetConfirmation = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.caption.weight(.semibold))
                        Text(String(localized: "atelier_reset_stats", defaultValue: "重置本机聆听统计"))
                            .font(ChimmoTypography.control(.caption, weight: .semibold))
                    }
                    .foregroundStyle(palette.homeAnchor)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 40)
                    .background {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(palette.homeAnchor.opacity(palette.isNight ? 0.13 : 0.08))
                            .overlay {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(
                                        palette.homeAnchor.opacity(isIncreasedContrast ? 0.55 : 0.18),
                                        lineWidth: isIncreasedContrast ? 1.25 : 0.65
                                    )
                            }
                    }
                    .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.85))
                .frame(minHeight: ChimmoAffordance.minHitTarget)
                .confirmationDialog(
                    String(localized: "atelier_reset_confirm_title", defaultValue: "清空本机全部聆听记录？已收藏的搭配会保留。"),
                    isPresented: $showResetConfirmation,
                    titleVisibility: .visible
                ) {
                    Button(String(localized: "atelier_reset_confirm_btn", defaultValue: "清空本地统计"), role: .destructive) {
                        vm.stats.resetAllStats()
                    }
                    Button(String(localized: "action_cancel", defaultValue: "取消"), role: .cancel) {}
                }
            }
        }
        .padding(18)
        .background {
            editorialPorcelainCard(cornerRadius: 20, activeTint: nil)
        }
    }

    private func statTile(value: String, label: String, accent: Color) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(ChimmoTypography.metric(.title3, weight: .bold))
                .foregroundStyle(accent)
            Text(label)
                .font(ChimmoTypography.caption(.caption2, weight: .medium))
                .foregroundStyle(palette.secondaryInk)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .padding(.horizontal, 6)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(palette.insetStageSurface.opacity(palette.isNight ? 0.65 : 0.72))
        )
    }

    // MARK: - Offline Meadow Keepsake Gallery (`湖景留影 · 一段时光`)

    private func postcardHerbariumSection(accent: Color) -> some View {
        let records = vm.stats.snapshot.savedPostcards
        return VStack(alignment: .leading, spacing: 12) {
            ChimmoSectionTitle(
                title: String(localized: "ts_postcard_sheet_title", defaultValue: "远汀留影"),
                detail: "\(records.count)",
                isNight: palette.isNight,
                tint: accent
            )

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(records) { record in
                        Button {
                            inspectingPostcard = record
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                ZStack(alignment: .bottomTrailing) {
                                    PostcardWindow(record: record)
                                    .aspectRatio(1440.0 / 1000.0, contentMode: .fit)

                                    TidestoneArtistChopView(size: 14, isNight: record.isNight)
                                        .padding(5)
                                }

                                Text(record.windowTitle)
                                    .font(ChimmoTypography.poetic(.caption, weight: .bold))
                                    .foregroundStyle(palette.primaryInk)
                                    .lineLimit(1)

                                Text(record.inscription.isEmpty ? record.soundTitle : record.inscription)
                                    .font(ChimmoTypography.caption(.caption2))
                                    .foregroundStyle(palette.secondaryInk)
                                    .lineLimit(1)

                                Text(record.createdAt, style: .date)
                                    .font(ChimmoTypography.metricFixed(size: 10, weight: .medium))
                                    .foregroundStyle(palette.secondaryInk.opacity(0.75))
                                    .lineLimit(1)
                            }
                            .padding(9)
                            .frame(width: 148)
                            .background {
                                editorialPorcelainCard(cornerRadius: 16, activeTint: nil)
                            }
                            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.9))
                        .accessibilityLabel("\(record.windowTitle)，\(record.inscription.isEmpty ? record.soundTitle : record.inscription)")
                    }
                }
                .padding(.horizontal, 1)
                .padding(.vertical, 2)
            }
        }
    }

    // MARK: - Appearance & Haptics Section

    private func appearanceAndHapticsSection(accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ChimmoSectionTitle(
                title: String(localized: "atelier_prefs_title", defaultValue: "外观与触觉手感"),
                detail: nil,
                isNight: palette.isNight,
                tint: accent
            )

            VStack(alignment: .leading, spacing: 15) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(String(localized: "atelier_theme_label", defaultValue: "昼夜外观主题"))
                        .font(ChimmoTypography.title(.subheadline, weight: .semibold))
                        .foregroundStyle(palette.primaryInk)

                    let modeSegments = ForEach(ChimmoAppearanceMode.allCases) { mode in
                        let selected = (vm.appearanceMode == mode)
                        Button {
                            withAnimation(.easeInOut(duration: 0.18)) {
                                vm.appearanceMode = mode
                            }
                            if vm.hapticsEnabled { AcousticHapticsEngine.shared.playScrubTick() }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: mode.iconName)
                                    .font(.caption.weight(.semibold))
                                Text(mode.badgeText)
                                    .font(ChimmoTypography.control(.caption, weight: selected ? .bold : .medium))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.78)
                            }
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 38)
                            .foregroundStyle(
                                selected
                                    ? palette.contrastInkOnAccent
                                    : (isIncreasedContrast ? palette.primaryInk : palette.secondaryInk)
                            )
                            .background {
                                if selected {
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(accent)
                                        .shadow(color: accent.opacity(palette.isNight ? 0.28 : 0.18), radius: 5, y: 1.5)
                                }
                            }
                            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                        .frame(minHeight: ChimmoAffordance.minHitTarget)
                        .accessibilityLabel(mode.label)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }

                    Group {
                        if type >= .xxLarge {
                            VStack(spacing: 4) { modeSegments }
                        } else {
                            HStack(spacing: 4) { modeSegments }
                        }
                    }
                    .padding(3)
                    .background(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(palette.insetStageSurface.opacity(palette.isNight ? 0.68 : 0.80))
                    )
                }

                Rectangle()
                    .fill(palette.divider)
                    .frame(height: 0.5)

                Toggle(isOn: $vm.hapticsEnabled) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(String(localized: "atelier_haptics_title", defaultValue: "触觉反馈"))
                            .font(ChimmoTypography.title(.subheadline, weight: .semibold))
                            .foregroundStyle(palette.primaryInk)
                            .multilineTextAlignment(.leading)
                        Text(String(localized: "atelier_haptics_sub", defaultValue: "切换心情、拨动天光或进入新阶段时轻柔振动"))
                            .font(ChimmoTypography.body(.caption))
                            .lineSpacing(3.0)
                            .foregroundStyle(palette.secondaryInk)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .tint(accent)

                Rectangle()
                    .fill(palette.divider)
                    .frame(height: 0.5)

                Toggle(isOn: $vm.tidalMilestoneChimesEnabled) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(String(localized: "atelier_chimes_title", defaultValue: "天光阶段泛音"))
                            .font(ChimmoTypography.title(.subheadline, weight: .semibold))
                            .foregroundStyle(palette.primaryInk)
                            .multilineTextAlignment(.leading)
                        Text(String(localized: "atelier_chimes_sub", defaultValue: "天光过半与暮合收尾时轻响一缕不惊扰的毛毡泛音"))
                            .font(ChimmoTypography.body(.caption))
                            .lineSpacing(3.0)
                            .foregroundStyle(palette.secondaryInk)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .tint(accent)
            }
            .padding(18)
            .background {
                editorialPorcelainCard(cornerRadius: 20, activeTint: nil)
            }
        }
    }

    // MARK: - Single Inset-Grouped Guide & Legal Charter Card

    private func guildAndComplianceSection(accent: Color) -> some View {
        let groupShape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        return VStack(alignment: .leading, spacing: 12) {
            ChimmoSectionTitle(
                title: String(localized: "atelier_kiln_hub", defaultValue: "关于与隐私"),
                detail: nil,
                isNight: palette.isNight,
                tint: accent
            )

            VStack(spacing: 0) {
                Button {
                    vm.isTidestoneGuidePresented = true
                } label: {
                    hubRow(
                        icon: .readingGuide,
                        title: String(localized: "ts_guide_nav_title", defaultValue: "野序手记 · 天光与静听"),
                        subtitle: String(localized: "ts_atelier_guide_sub", defaultValue: "三段天光感知、平静技术美学与桌面/锁屏小组件安放指南"),
                        tint: accent
                    )
                }
                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.7))

                Rectangle().fill(palette.divider).frame(height: 0.5).padding(.leading, 62)

                NavigationLink {
                    ChimmoAcousticSafetyView(palette: palette)
                } label: {
                    hubRow(
                        icon: .speakerHeadphones,
                        title: String(localized: "safety_nav_title", defaultValue: "收听安全与非医疗边界"),
                        subtitle: String(localized: "atelier_safety_sub", defaultValue: "非医疗器械声明与收听提示"),
                        tint: palette.nightLampGold
                    )
                }

                Rectangle().fill(palette.divider).frame(height: 0.5).padding(.leading, 62)

                NavigationLink {
                    ChimmoLegalDocumentView(kind: .privacy, palette: palette)
                } label: {
                    hubRow(
                        icon: .cardSeal,
                        title: String(localized: "legal_privacy_title", defaultValue: "隐私与安全声明"),
                        subtitle: String(localized: "atelier_privacy_sub", defaultValue: "100% 本机离线，不联网、无账号、零收集"),
                        tint: palette.celadonAccent
                    )
                }

                Rectangle().fill(palette.divider).frame(height: 0.5).padding(.leading, 62)

                NavigationLink {
                    ChimmoLegalDocumentView(kind: .terms, palette: palette)
                } label: {
                    hubRow(
                        icon: .appearanceDial,
                        title: String(localized: "legal_terms_title", defaultValue: "使用条款"),
                        subtitle: String(localized: "atelier_terms_sub", defaultValue: "自愿聆听约定与纪念卡片分享说明"),
                        tint: accent
                    )
                }

                Rectangle().fill(palette.divider).frame(height: 0.5).padding(.leading, 62)

                NavigationLink {
                    ChimmoLegalDocumentView(kind: .licenses, palette: palette)
                } label: {
                    hubRow(
                        icon: .soundLibrary,
                        title: String(localized: "legal_licenses_title", defaultValue: "乐曲来源与致谢"),
                        subtitle: String(localized: "atelier_licenses_sub", defaultValue: "古典公版乐曲与本机音频致谢"),
                        tint: palette.harmonyWash
                    )
                }
            }
            .clipShape(groupShape)
            .background {
                editorialPorcelainCard(cornerRadius: 20, activeTint: nil)
            }
        }
    }

    private func hubRow(icon: ChimmoCraftSymbol, title: String, subtitle: String, tint: Color) -> some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(tint.opacity(palette.isNight ? 0.16 : 0.09))
                    .frame(width: 34, height: 34)
                ChimmoCraftMark(icon, color: tint)
                    .frame(width: 17, height: 17)
            }

            VStack(alignment: .leading, spacing: 2.5) {
                Text(title)
                    .font(ChimmoTypography.title(.subheadline, weight: .semibold))
                    .foregroundStyle(palette.primaryInk)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                Text(subtitle)
                    .font(ChimmoTypography.body(.caption))
                    .lineSpacing(2.6)
                    .foregroundStyle(palette.secondaryInk)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .lineLimit(type.isAccessibilitySize ? 3 : 2)
            }

            Spacer(minLength: 4)

            Image(systemName: "chevron.right")
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(palette.secondaryInk.opacity(0.45))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .frame(minHeight: ChimmoAffordance.minHitTarget)
        .contentShape(Rectangle())
    }

    private var footerCrest: some View {
        VStack(spacing: 14) {
            VStack(spacing: 12) {
                HStack(alignment: .center, spacing: 8) {
                    Image("MostoWorksLockup")
                        .resizable()
                        .scaledToFit()
                        .frame(height: 28, alignment: .leading)
                        .accessibilityLabel("磨石工坊 · Mosto Works")
                    Spacer(minLength: 0)
                    Text(String(localized: "atelier_studio_badge", defaultValue: "出品厂牌"))
                        .font(ChimmoTypography.caption(.caption2, weight: .semibold))
                        .tracking(1.1)
                        .foregroundStyle(palette.secondaryInk)
                }

                Text(String(localized: "atelier_studio_desc", defaultValue: "这里是学会用自然天光与琴声陪伴日常的声波山谷，由磨石工坊独立设计与研发；同门作品包括《Mosto 键盘》。"))
                    .font(ChimmoTypography.body(.caption))
                    .lineSpacing(3.6)
                    .foregroundStyle(palette.secondaryInk)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)

                Text(String(localized: "field_recording_credit", defaultValue: "自然录音选自美国国家公园管理局与黄石国家公园的公有领域声音库，致谢 NPS、MSU Acoustic Atlas、Jennifer Jerrett、Peter Comley、Shan Burson、Theresa Thom 与 Neal Herbert。"))
                    .font(ChimmoTypography.body(.caption))
                    .lineSpacing(3.6)
                    .foregroundStyle(palette.secondaryInk)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 10) {
                    if let studioURL = URL(string: "https://mostoworks.com/") {
                        Link(destination: studioURL) {
                            HStack(spacing: 5) {
                                Text(String(localized: "atelier_studio_site", defaultValue: "官方网站"))
                                Image(systemName: "arrow.up.right").imageScale(.small)
                            }
                            .font(ChimmoTypography.control(.caption, weight: .semibold))
                            .foregroundStyle(palette.celadonAccent)
                            .padding(.horizontal, 13)
                            .frame(minHeight: 36)
                            .background {
                                whisperCapsuleSurface
                            }
                            .contentShape(Capsule())
                        }
                    }
                    if let supportURL = URL(string: "mailto:support@mostoworks.com") {
                        Link(destination: supportURL) {
                            HStack(spacing: 5) {
                                Text(String(localized: "atelier_studio_support", defaultValue: "用户支持"))
                                Image(systemName: "envelope").imageScale(.small)
                            }
                            .font(ChimmoTypography.control(.caption, weight: .semibold))
                            .foregroundStyle(palette.celadonAccent)
                            .padding(.horizontal, 13)
                            .frame(minHeight: 36)
                            .background {
                                whisperCapsuleSurface
                            }
                            .contentShape(Capsule())
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
            .padding(18)
            .background {
                editorialPorcelainCard(cornerRadius: 20, activeTint: nil)
            }

            VStack(spacing: 6) {
                TidestoneBrandCrestView(isNight: palette.isNight, size: 26)
                Text(appVersionLabel)
                    .font(ChimmoTypography.caption(.caption2, weight: .medium))
                    .foregroundStyle(palette.secondaryInk)
                Text("© 2026 磨石工坊 · Mosto Works")
                    .font(ChimmoTypography.caption(.caption2))
                    .foregroundStyle(palette.secondaryInk.opacity(0.68))
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }

    // MARK: - Quiet Editorial Surface Helpers

    private var whisperCapsuleSurface: some View {
        Capsule()
            .fill(
                reduceTransparency
                    ? palette.insetStageSurface
                    : palette.insetStageSurface.opacity(palette.isNight ? 0.62 : 0.72)
            )
            .overlay {
                Capsule()
                    .strokeBorder(hairlineBorderColor, lineWidth: hairlineBorderWidth)
            }
    }

    private func editorialPorcelainCard(cornerRadius: CGFloat, activeTint: Color?) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return shape
            .fill(palette.cardSurface)
            .overlay {
                if !reduceTransparency {
                    shape.fill(
                        LinearGradient(
                            stops: [
                                .init(color: Color.white.opacity(palette.isNight ? 0.04 : 0.52), location: 0.0),
                                .init(color: Color.clear, location: 0.38),
                                .init(color: (activeTint ?? palette.celadonAccent).opacity(palette.isNight ? 0.035 : 0.015), location: 1.0)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }
            }
            .overlay {
                shape.strokeBorder(
                    activeTint != nil && isIncreasedContrast
                        ? activeTint!.opacity(0.72)
                        : hairlineBorderColor,
                    lineWidth: hairlineBorderWidth
                )
            }
            .shadow(
                color: palette.elevationShadow(dayOpacity: 0.045, nightOpacity: 0.26),
                radius: 10,
                y: 3.5
            )
    }
}

/// Offline Meadow Keepsake Gallery detail sheet with full-screen magnified lightbox, note editing, re-export, and guarded removal.
private struct TidestonePostcardArchiveDetailSheet: View {
    let record: ResonanceStatsStore.TidestonePostcardRecord
    let palette: ChimmoPalette
    let hapticsEnabled: Bool
    let recall: (ResonanceStatsStore.TidestonePostcardRecord) -> Void
    let onUpdateInscription: (String) -> Void
    let onDelete: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var renderedImage: UIImage? = nil
    @State private var exportedURL: URL? = nil
    @State private var feedbackMessage: String? = nil
    @State private var isSaving: Bool = false
    @State private var isZoomedLightboxPresented: Bool = false
    @State private var isEditingNote: Bool = false
    @State private var draftInscription: String = ""
    @State private var showDeleteConfirmation: Bool = false

    private var spec: ResonanceCardExporter.TidestonePostcardSpec {
        ResonanceCardExporter.TidestonePostcardSpec(
            mode: record.mode,
            ebbProgress: record.ebbProgress,
            durationMinutes: record.durationMinutes,
            completedCycles: 1,
            washKind: record.washKind,
            activeSoundTitle: record.soundTitle,
            inscription: record.inscription,
            isNight: record.isNight,
            generatedDate: record.createdAt,
            scoreData: record.scoreData
        )
    }

    private var renderKey: String {
        "\(record.id)|\(record.inscription)"
    }

    var body: some View {
        let accent = palette.celadonAccent

        NavigationStack {
            ZStack {
                AmbientPaperBackdrop(palette: palette, tint: accent)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        ZStack(alignment: .bottomTrailing) {
                            Group {
                                if let img = renderedImage {
                                    Image(uiImage: img)
                                        .resizable()
                                        .scaledToFit()
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                        .shadow(color: palette.elevationShadow(dayOpacity: 0.14, nightOpacity: 0.36), radius: 14, y: 6)
                                        .accessibilityLabel(String(localized: "ts_postcard_preview_vo", defaultValue: "野序留影预览"))
                                        .accessibilityHint(String(localized: "ts_postcard_zoom_hint", defaultValue: "轻点卡片可全屏放大静观"))
                                        .onTapGesture {
                                            if hapticsEnabled { AcousticHapticsEngine.shared.playScrubTick() }
                                            isZoomedLightboxPresented = true
                                        }
                                } else {
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(palette.cardSurface)
                                        .aspectRatio(1200.0 / 1540.0, contentMode: .fit)
                                        .overlay(ProgressView().tint(accent))
                                }
                            }
                            .frame(maxHeight: 400)

                            if renderedImage != nil {
                                Button {
                                    if hapticsEnabled { AcousticHapticsEngine.shared.playScrubTick() }
                                    isZoomedLightboxPresented = true
                                } label: {
                                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(Color.white)
                                        .frame(width: 36, height: 36)
                                        .background(
                                            Circle()
                                                .fill(Color.black.opacity(0.48))
                                                .overlay(Circle().strokeBorder(Color.white.opacity(0.28), lineWidth: 0.8))
                                        )
                                }
                                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                                .padding(10)
                                .accessibilityLabel(String(localized: "ts_postcard_zoom_hint", defaultValue: "轻点卡片可全屏放大静观"))
                            }
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 8) {
                                Text(record.createdAt, style: .date)
                                    .font(ChimmoTypography.metric(.caption2, weight: .semibold))
                                    .foregroundStyle(palette.secondaryInk)
                                Text("·")
                                    .foregroundStyle(palette.secondaryInk.opacity(0.5))
                                Text(record.soundTitle)
                                    .font(ChimmoTypography.caption(.caption2, weight: .medium))
                                    .foregroundStyle(palette.secondaryInk)
                                    .lineLimit(1)
                                Spacer(minLength: 4)
                                Button {
                                    if !isEditingNote {
                                        draftInscription = record.inscription
                                    }
                                    isEditingNote.toggle()
                                } label: {
                                    Text(isEditingNote
                                         ? String(localized: "action_cancel", defaultValue: "取消")
                                         : String(localized: "ts_postcard_edit_note_btn", defaultValue: "编辑手记"))
                                        .font(ChimmoTypography.control(.caption, weight: .semibold))
                                        .foregroundStyle(accent)
                                        .padding(.horizontal, 11)
                                        .padding(.vertical, 6)
                                        .background(
                                            Capsule()
                                                .fill(palette.insetStageSurface.opacity(palette.isNight ? 0.65 : 0.80))
                                        )
                                }
                                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                            }

                            Button {
                                recall(record)
                            } label: {
                                let print = StarImprint.read(record.scoreData)
                                if case .suite = print?.piece, print?.habitat != nil {
                                    Label(String(localized: "nav_resume_mix", defaultValue: "继续合奏并恢复声景"),
                                          systemImage: "music.quarternote.3")
                                } else if print?.habitat != nil {
                                    Label(String(localized: "field_reopen", defaultValue: "重听画里的声景"), systemImage: "ear")
                                } else if case .suite = print?.piece {
                                    Label(String(localized: "suite_reopen", defaultValue: "接着编写这版合奏"), systemImage: "music.quarternote.3")
                                } else {
                                    Label(print?.melody != nil
                                          ? String(localized: "sky_home", defaultValue: "带回远汀")
                                          : String(localized: "sky_light", defaultValue: "找回天光与天气"), systemImage: "sunrise")
                                }
                            }
                            .buttonStyle(.chimmoVinyl(palette: palette, tint: accent, prominent: true))
                            if isEditingNote {
                                VStack(alignment: .leading, spacing: 8) {
                                    TextField(
                                        String(localized: "ts_postcard_note_placeholder", defaultValue: "也可以留白。"),
                                        text: $draftInscription
                                    )
                                    .font(ChimmoTypography.poetic(.subheadline, weight: .regular))
                                    .foregroundStyle(palette.primaryInk)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 10)
                                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(palette.insetStageSurface))
                                    .onChange(of: draftInscription) { _, newValue in
                                        if newValue.count > 80 {
                                            draftInscription = String(newValue.prefix(80))
                                        }
                                    }

                                    HStack {
                                        Text("\(draftInscription.count)/80")
                                            .font(ChimmoTypography.metric(.caption2))
                                            .foregroundStyle(palette.secondaryInk.opacity(0.75))
                                        Spacer()
                                        Button {
                                            let trimmed = draftInscription.trimmingCharacters(in: .whitespacesAndNewlines)
                                            onUpdateInscription(trimmed)
                                            isEditingNote = false
                                            if hapticsEnabled { AcousticHapticsEngine.shared.playScrubTick() }
                                            feedbackMessage = String(localized: "ts_postcard_note_updated", defaultValue: "手记已更新，并已重新渲染 1200×1540 高清留影")
                                        } label: {
                                            Text(String(localized: "ts_postcard_save_note_btn", defaultValue: "保存手记"))
                                                .font(ChimmoTypography.control(.caption, weight: .bold))
                                                .foregroundStyle(palette.contrastInkOnAccent)
                                                .padding(.horizontal, 14)
                                                .padding(.vertical, 7)
                                                .background(Capsule().fill(accent))
                                        }
                                        .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                                    }
                                }
                            } else if !record.inscription.isEmpty {
                                Text(record.inscription)
                                    .font(ChimmoTypography.poetic(.subheadline, weight: .regular))
                                    .lineSpacing(3.6)
                                    .foregroundStyle(palette.primaryInk)
                                    .fixedSize(horizontal: false, vertical: true)
                            } else {
                                Text(String(localized: "ts_postcard_note_placeholder", defaultValue: "也可以留白。"))
                                    .font(ChimmoTypography.caption(.caption))
                                    .foregroundStyle(palette.secondaryInk.opacity(0.7))
                            }
                        }
                        .padding(14)
                        .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.inner)

                        if let feedbackMessage {
                            Text(feedbackMessage)
                                .font(ChimmoTypography.control(.caption, weight: .semibold))
                                .foregroundStyle(accent)
                                .multilineTextAlignment(.center)
                        }

                        HStack(spacing: 12) {
                            Button {
                                guard let img = renderedImage, !isSaving else { return }
                                isSaving = true
                                Task {
                                    do {
                                        try await ResonanceCardExporter.saveImageToPhotos(img)
                                        feedbackMessage = String(localized: "card_saved_ok", defaultValue: "已保存到手机相册")
                                    } catch {
                                        feedbackMessage = error.localizedDescription
                                    }
                                    isSaving = false
                                }
                            } label: {
                                Label(
                                    isSaving
                                        ? String(localized: "card_saving", defaultValue: "保存中...")
                                        : String(localized: "ts_postcard_save_btn", defaultValue: "保存留影"),
                                    systemImage: "square.and.arrow.down"
                                )
                                .font(ChimmoTypography.control(.subheadline, weight: .bold))
                                .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.chimmoVinyl(palette: palette, tint: accent, prominent: true))
                            .disabled(renderedImage == nil || isSaving)

                            if let url = exportedURL {
                                ShareLink(item: url) {
                                    Label(String(localized: "card_share_btn", defaultValue: "分享卡片"), systemImage: "square.and.arrow.up")
                                        .font(ChimmoTypography.control(.subheadline, weight: .bold))
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.chimmoVinyl(palette: palette, tint: accent, prominent: false))
                            }
                        }

                        Button(role: .destructive) {
                            showDeleteConfirmation = true
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "trash")
                                    .font(.caption.weight(.semibold))
                                Text(String(localized: "ts_postcard_delete_btn", defaultValue: "删除此留影"))
                                    .font(ChimmoTypography.control(.caption, weight: .semibold))
                            }
                            .foregroundStyle(Color.red.opacity(0.85))
                            .frame(maxWidth: .infinity, minHeight: 42)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(Color.red.opacity(palette.isNight ? 0.14 : 0.08))
                            )
                        }
                        .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.85))
                        .confirmationDialog(
                            String(localized: "ts_postcard_delete_confirm_title", defaultValue: "要从湖畔留影馆删除这张离线留影吗？"),
                            isPresented: $showDeleteConfirmation,
                            titleVisibility: .visible
                        ) {
                            Button(String(localized: "ts_postcard_delete_confirm_btn", defaultValue: "确认删除"), role: .destructive) {
                                onDelete()
                            }
                            Button(String(localized: "action_cancel", defaultValue: "取消"), role: .cancel) {}
                        }
                    }
                    .padding(18)
                }
            }
            .navigationTitle(record.windowTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(String(localized: "action_done", defaultValue: "完成")) {
                        dismiss()
                    }
                    .font(ChimmoTypography.control(.subheadline, weight: .semibold))
                    .frame(minWidth: 44, minHeight: 44)
                }
            }
            .task(id: renderKey) {
                let img = await ResonanceCardExporter.renderTidestonePostcardImage(spec: spec)
                guard !Task.isCancelled else { return }
                renderedImage = img
                exportedURL = try? await ResonanceCardExporter.writePNGFile(
                    from: img,
                    band: .alpha,
                    date: record.createdAt
                )
            }
            .fullScreenCover(isPresented: $isZoomedLightboxPresented) {
                if let img = renderedImage {
                    KeepsakeGalleryLightboxView(image: img)
                }
            }
        }
    }
}

/// Full-screen museum lightbox supporting pinch-to-zoom (1x...3x), double-tap 2x inspect, and drag pan.
private struct KeepsakeGalleryLightboxView: View {
    let image: UIImage

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scale: CGFloat = 1.0
    @State private var lastScale: CGFloat = 1.0
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color(hex: 0x091113).ignoresSafeArea()

            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .scaleEffect(scale)
                .offset(offset)
                .padding(16)
                .gesture(
                    MagnifyGesture()
                        .onChanged { value in
                            scale = max(1.0, min(3.0, lastScale * value.magnification))
                        }
                        .onEnded { _ in
                            lastScale = scale
                            if scale <= 1.02 {
                                resetTransform()
                            }
                        }
                )
                .simultaneousGesture(
                    DragGesture()
                        .onChanged { value in
                            guard scale > 1.05 else { return }
                            offset = CGSize(
                                width: lastOffset.width + value.translation.width,
                                height: lastOffset.height + value.translation.height
                            )
                        }
                        .onEnded { _ in
                            lastOffset = offset
                        }
                )
                .onTapGesture(count: 2) {
                    if scale > 1.1 {
                        resetTransform()
                    } else if reduceMotion {
                        scale = 2.0
                        lastScale = 2.0
                    } else {
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                            scale = 2.0
                            lastScale = 2.0
                        }
                    }
                }

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Color.white.opacity(0.92))
                    .frame(width: 44, height: 44)
                    .background(
                        Circle()
                            .fill(Color.white.opacity(0.14))
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.28), lineWidth: 1.0))
                    )
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
            .padding(.top, 16)
            .padding(.trailing, 18)
            .accessibilityLabel(String(localized: "ts_postcard_zoom_close", defaultValue: "退出放大静观"))
        }
        .preferredColorScheme(.dark)
    }

    private func resetTransform() {
        let apply = {
            scale = 1.0
            lastScale = 1.0
            offset = .zero
            lastOffset = .zero
        }
        if reduceMotion {
            apply()
        } else {
            withAnimation(.spring(response: 0.30, dampingFraction: 0.84)) {
                apply()
            }
        }
    }
}

private struct PostcardWindow: View {
    let record: ResonanceStatsStore.TidestonePostcardRecord
    @State private var image: CGImage?
    var body: some View {
        Group {
            if let image {
                Image(decorative: image, scale: 1).resizable()
            } else {
                TidestonePlateCanvasView(ebbProgress: record.ebbProgress, isNight: record.isNight,
                                         wash: record.washDescriptor, isPlaying: false, compactDetail: true)
            }
        }
        .task(id: record.id) {
            guard let data = record.scoreData else { return }
            let item = record
            let frame = await Task.detached(priority: .utility) {
                StarImprint.read(data)?.image(width: 320, height: 222, night: item.isNight, wash: item.washDescriptor)
            }.value
            if !Task.isCancelled { image = frame }
        }
    }
}

private extension ResonanceStatsStore.TidestonePostcardRecord {
    var windowTitle: String { StarImprint.read(scoreData)?.title ?? stage.title }
}
