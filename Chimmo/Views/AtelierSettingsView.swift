import SwiftUI

/// Kiln Atelier Tab (Tab 3):
/// Listening insights, unified appearance & haptics controls, Tidestone guide & keepsake tools,
/// 7-member chamber room, and non-medical legal disclosures.
public struct AtelierSettingsView: View {
    @ObservedObject public var vm: ResonanceViewModel
    public let palette: ChimmoPalette

    @State private var showResetConfirmation: Bool = false
    @State private var inspectingPostcard: ResonanceStatsStore.TidestonePostcardRecord? = nil
    @Environment(\.dynamicTypeSize) private var type

    public init(vm: ResonanceViewModel, palette: ChimmoPalette) {
        self.vm = vm
        self.palette = palette
    }

    private var appVersionLabel: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "3.1.0"
        return String(format: String(localized: "atelier_version_fmt", defaultValue: "咩哞 · Mie & Mou %@ · 100%% 本地离线"), short)
    }

    public var body: some View {
        let accent = palette.celadonAccent

        NavigationStack {
            ZStack {
                AmbientPaperBackdrop(palette: palette, tint: accent)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 20) {
                        listeningSummaryCard(accent: accent)

                        if !vm.stats.snapshot.savedPostcards.isEmpty {
                            postcardHerbariumSection(accent: accent)
                        }

                        appearanceAndHapticsSection(accent: accent)

                        extraToolsSection(accent: accent)

                        guildAndComplianceSection(accent: accent)

                        footerCrest
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 10)
                    .padding(.bottom, (vm.isResonancePlaying || vm.isSpecimenPlaying || vm.tidestonePhase.isRunning) ? 42 : 28)
                }
            }
            .navigationTitle(String(localized: "tab_atelier", defaultValue: "我的"))
            .navigationBarTitleDisplayMode(.large)
            .sheet(item: $inspectingPostcard) { record in
                TidestonePostcardArchiveDetailSheet(
                    record: record,
                    palette: palette,
                    hapticsEnabled: vm.hapticsEnabled,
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

    // MARK: - Listening Summary Card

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
                .font(.subheadline)
                .foregroundStyle(palette.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 10) {
                ZStack(alignment: .bottom) {
                    // Subtle mokuhanga horizontal intertidal water gouges behind the 7-day stone columns
                    Canvas { ctx, size in
                        let waterlineY = size.height - 25
                        var horizon = Path()
                        horizon.move(to: CGPoint(x: 4, y: waterlineY))
                        horizon.addLine(to: CGPoint(x: size.width - 4, y: waterlineY))
                        ctx.stroke(horizon, with: .color(palette.divider), lineWidth: 1.0)
                        for row in 1...3 {
                            let y = waterlineY - CGFloat(row) * 14.0
                            var gouge = Path()
                            gouge.move(to: CGPoint(x: 8, y: y))
                            gouge.addLine(to: CGPoint(x: size.width - 8, y: y))
                            ctx.stroke(
                                gouge,
                                with: .color(palette.secondaryInk.opacity(palette.isNight ? 0.12 : 0.10)),
                                style: StrokeStyle(lineWidth: 0.8, dash: [6, 5])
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
                                    .font(.system(.caption2, design: .serif).weight(.semibold).monospacedDigit())
                                    .foregroundStyle(day.minutes > 0 ? barAccent : Color.clear)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)

                                // Hand-carved intertidal tide-stone monolith with subtle waterline foam crest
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
                                    .font(.system(.caption2, design: .serif).weight(day.isToday ? .bold : .medium))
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
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(palette.secondaryInk)
                                .lineLimit(1)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 2)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(palette.insetStageSurface.opacity(0.65)))

            if type >= .xxLarge {
                VStack(spacing: 8) {
                    statTile(value: "\(snap.totalMinutes)", label: String(localized: "stat_minutes", defaultValue: "累计分钟"), accent: accent)
                    statTile(value: "\(snap.sessionsCompleted)", label: String(localized: "ts_stat_tides", defaultValue: "完成专注"), accent: palette.homeAnchor)
                    statTile(value: "\(snap.frissonReleasesCount)", label: String(localized: "stat_frisson", defaultValue: "即兴琴声"), accent: palette.nightLampGold)
                }
            } else {
                HStack(spacing: 10) {
                    statTile(value: "\(snap.totalMinutes)", label: String(localized: "stat_minutes", defaultValue: "累计分钟"), accent: accent)
                    statTile(value: "\(snap.sessionsCompleted)", label: String(localized: "ts_stat_tides", defaultValue: "完成专注"), accent: palette.homeAnchor)
                    statTile(value: "\(snap.frissonReleasesCount)", label: String(localized: "stat_frisson", defaultValue: "即兴琴声"), accent: palette.nightLampGold)
                }
            }

            if snap.totalMinutes > 0 || snap.sessionsCompleted > 0 || snap.frissonReleasesCount > 0 {
                Button(role: .destructive) {
                    showResetConfirmation = true
                } label: {
                    Text(String(localized: "atelier_reset_stats", defaultValue: "重置本机聆听统计"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.secondaryInk)
                        .frame(maxWidth: .infinity, minHeight: ChimmoAffordance.minHitTarget)
                }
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
        .padding(16)
        .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.card)
    }

    private func statTile(value: String, label: String, accent: Color) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.system(.title3, design: .serif).weight(.bold).monospacedDigit())
                .foregroundStyle(accent)
            Text(label)
                .font(.caption2.weight(.medium))
                .foregroundStyle(palette.secondaryInk)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .padding(.horizontal, 6)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(palette.insetStageSurface))
    }

    // MARK: - Offline Tide Postcard Herbarium Collection (`潮笺收藏册`)

    private func postcardHerbariumSection(accent: Color) -> some View {
        let records = vm.stats.snapshot.savedPostcards
        return VStack(alignment: .leading, spacing: 12) {
            ChimmoSectionTitle(
                title: String(localized: "ts_postcard_sheet_title", defaultValue: "草甸留影 · 一段时光"),
                detail: "\(records.count)",
                isNight: palette.isNight,
                tint: palette.homeAnchor
            )

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(records) { record in
                        Button {
                            inspectingPostcard = record
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                ZStack(alignment: .bottomTrailing) {
                                    TidestonePlateCanvasView(
                                        ebbProgress: record.ebbProgress,
                                        isNight: record.isNight,
                                        wash: record.washDescriptor,
                                        isPlaying: false,
                                        compactDetail: true,
                                        deckledClip: true
                                    )
                                    .aspectRatio(1440.0 / 1000.0, contentMode: .fit)

                                    TidestoneArtistChopView(size: 14, isNight: record.isNight)
                                        .padding(5)
                                }

                                Text(record.stage.title)
                                    .font(.system(.caption, design: .serif).weight(.bold))
                                    .foregroundStyle(palette.primaryInk)
                                    .lineLimit(1)

                                Text(record.inscription.isEmpty ? record.soundTitle : record.inscription)
                                    .font(.system(size: 10.5, design: .serif))
                                    .foregroundStyle(palette.secondaryInk)
                                    .lineLimit(1)

                                Text(record.createdAt, style: .date)
                                    .font(.system(size: 10, design: .rounded).monospacedDigit())
                                    .foregroundStyle(palette.secondaryInk.opacity(0.75))
                                    .lineLimit(1)
                            }
                            .padding(9)
                            .frame(width: 148)
                            .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.inner)
                        }
                        .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
                        .accessibilityLabel("\(record.stage.title)，\(record.inscription.isEmpty ? record.soundTitle : record.inscription)")
                    }
                }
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

            VStack(alignment: .leading, spacing: 14) {
                Text(String(localized: "atelier_theme_label", defaultValue: "昼夜外观主题"))
                    .font(.system(.subheadline, design: .serif).weight(.bold))
                    .foregroundStyle(palette.primaryInk)

                let modeCards = ForEach(ChimmoAppearanceMode.allCases) { mode in
                    let selected = (vm.appearanceMode == mode)
                    Button {
                        vm.appearanceMode = mode
                        if vm.hapticsEnabled { AcousticHapticsEngine.shared.playScrubTick() }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: mode.iconName)
                                .font(.caption.weight(.semibold))
                            Text(mode.badgeText)
                                .font(.system(.caption, design: .serif).weight(.bold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.78)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 44)
                        .foregroundStyle(selected ? palette.contrastInkOnAccent : palette.primaryInk)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(selected ? accent : Color.clear)
                        )
                    }
                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
                    .accessibilityLabel(mode.label)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }

                if type >= .xxLarge {
                    VStack(spacing: 6) { modeCards }
                        .padding(4)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(palette.insetStageSurface))
                } else {
                    HStack(spacing: 4) { modeCards }
                        .padding(4)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(palette.insetStageSurface))
                }

                Divider().overlay(palette.divider)

                Toggle(isOn: $vm.hapticsEnabled) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(String(localized: "atelier_haptics_title", defaultValue: "触觉反馈"))
                            .font(.system(.subheadline, design: .serif).weight(.bold))
                            .foregroundStyle(palette.primaryInk)
                            .multilineTextAlignment(.leading)
                        Text(String(localized: "atelier_haptics_sub", defaultValue: "切换心情、拨动天光或进入新阶段时轻柔振动"))
                            .font(.caption)
                            .foregroundStyle(palette.secondaryInk)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .tint(accent)

                Divider().overlay(palette.divider)

                Toggle(isOn: $vm.tidalMilestoneChimesEnabled) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(String(localized: "atelier_chimes_title", defaultValue: "天光阶段泛音"))
                            .font(.system(.subheadline, design: .serif).weight(.bold))
                            .foregroundStyle(palette.primaryInk)
                            .multilineTextAlignment(.leading)
                        Text(String(localized: "atelier_chimes_sub", defaultValue: "天光过半与暮合收尾时轻响一缕不惊扰的毛毡泛音"))
                            .font(.caption)
                            .foregroundStyle(palette.secondaryInk)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .tint(accent)
            }
            .padding(16)
            .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.card)
        }
    }

    // MARK: - Tidestone Tools, Widget Setup & Keepsake Postcard

    private func extraToolsSection(accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ChimmoSectionTitle(
                title: String(localized: "atelier_tools_title", defaultValue: "小工具"),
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
                        title: String(localized: "ts_guide_nav_title", defaultValue: "咩哞手记 · 天光与静听"),
                        subtitle: String(localized: "ts_atelier_guide_sub", defaultValue: "三段天光感知、平静技术美学与桌面/锁屏小组件安放指南"),
                        tint: accent
                    )
                }
                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))

                Divider().overlay(palette.divider).padding(.leading, 62)

                Button {
                    vm.isTidestoneFullScreenPresented = true
                } label: {
                    hubRow(
                        icon: .fullScreenFrame,
                        title: String(localized: "ts_ambient_label", defaultValue: "满屏静观"),
                        subtitle: String(localized: "ts_atelier_fullscreen_sub", defaultValue: "横竖屏自适应常亮山坡天光视窗，轻点随时切白噪音与番茄节律"),
                        tint: palette.homeAnchor
                    )
                }
                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))

                Divider().overlay(palette.divider).padding(.leading, 62)

                Button {
                    vm.isCardSharePresented = true
                } label: {
                    hubRow(
                        icon: .cardSeal,
                        title: String(localized: "ts_postcard_sheet_title", defaultValue: "草甸留影 · 一段时光"),
                        subtitle: String(localized: "ts_atelier_postcard_sub", defaultValue: "将眼前山坡天光绘本与一句话印制成离线高清留影卡片存入相册"),
                        tint: palette.nightLampGold
                    )
                }
                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))

                Divider().overlay(palette.divider).padding(.leading, 62)

                Button {
                    vm.isHumSheetPresented = true
                } label: {
                    hubRow(
                        icon: .humWave,
                        title: String(localized: "hum_sheet_title", defaultValue: "跟着轻哼调音高"),
                        subtitle: vm.matchedHumHz != nil
                            ? String(format: String(localized: "field_hum_badge_fmt", defaultValue: "已贴合 %.0f Hz"), vm.matchedHumHz ?? 174)
                            : String(localized: "atelier_hum_tool_sub", defaultValue: "轻哼两秒，让声波贴合你最舒服的声音高度"),
                        tint: accent
                    )
                }
                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
            }
            .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.card)
        }
    }

    // MARK: - Single Inset-Grouped Hub Card (Zero Card Spam)

    private func guildAndComplianceSection(accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ChimmoSectionTitle(
                title: String(localized: "atelier_kiln_hub", defaultValue: "关于与隐私"),
                detail: nil,
                isNight: palette.isNight,
                tint: accent
            )

            VStack(spacing: 0) {
                NavigationLink {
                    CharacterSoundTestView(palette: palette) { member in
                        vm.auditionChimmoMember(member)
                    }
                } label: {
                    hubRow(
                        icon: .frissonSeed,
                        title: String(localized: "guild_nav_title", defaultValue: "音符朋友的室内乐房"),
                        subtitle: String(localized: "atelier_guild_sub", defaultValue: "听 7 位音符朋友的琴声，还能一起合奏"),
                        tint: accent
                    )
                }

                Divider().overlay(palette.divider).padding(.leading, 62)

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

                Divider().overlay(palette.divider).padding(.leading, 62)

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

                Divider().overlay(palette.divider).padding(.leading, 62)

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

                Divider().overlay(palette.divider).padding(.leading, 62)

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
            .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.card)
        }
    }

    private func hubRow(icon: ChimmoCraftSymbol, title: String, subtitle: String, tint: Color) -> some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(palette.insetStageSurface)
                    .frame(width: 36, height: 36)
                ChimmoCraftMark(icon, color: tint)
                    .frame(width: 18, height: 18)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(.subheadline, design: .serif).weight(.semibold))
                    .foregroundStyle(palette.primaryInk)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(palette.secondaryInk)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .lineLimit(type.isAccessibilitySize ? 3 : 2)
            }

            Spacer(minLength: 4)

            Image(systemName: "chevron.right")
                .font(.caption2.weight(.bold))
                .foregroundStyle(palette.secondaryInk.opacity(0.65))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(minHeight: ChimmoAffordance.minHitTarget)
        .contentShape(Rectangle())
    }

    private var footerCrest: some View {
        VStack(spacing: 12) {
            VStack(spacing: 10) {
                HStack(alignment: .center, spacing: 8) {
                    Image("MostoWorksLockup")
                        .resizable()
                        .scaledToFit()
                        .frame(height: 30, alignment: .leading)
                        .accessibilityLabel("磨石工坊 · Mosto Works")
                    Spacer(minLength: 0)
                    Text(String(localized: "atelier_studio_badge", defaultValue: "出品厂牌"))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(palette.secondaryInk)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            Capsule().fill(palette.insetStageSurface)
                        )
                }

                Text(String(localized: "atelier_studio_desc", defaultValue: "这里是 Otto 学会用声音哄人入睡的声波山谷，由磨石工坊出品；同门作品包括《摸索台灯》与《Mosto 键盘》。"))
                    .font(.caption)
                    .foregroundStyle(palette.secondaryInk)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 14) {
                    if let studioURL = URL(string: "https://mostoworks.com/") {
                        Link(destination: studioURL) {
                            HStack(spacing: 4) {
                                Text(String(localized: "atelier_studio_site", defaultValue: "官方网站"))
                                Image(systemName: "arrow.up.right").imageScale(.small)
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(palette.celadonAccent)
                            .padding(.vertical, 6)
                        }
                    }
                    if let supportURL = URL(string: "mailto:support@mostoworks.com") {
                        Link(destination: supportURL) {
                            HStack(spacing: 4) {
                                Text(String(localized: "atelier_studio_support", defaultValue: "用户支持"))
                                Image(systemName: "envelope").imageScale(.small)
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(palette.celadonAccent)
                            .padding(.vertical, 6)
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
            .padding(14)
            .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.card)

            VStack(spacing: 6) {
                TidestoneBrandCrestView(isNight: palette.isNight, size: 28)
                Text(appVersionLabel)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(palette.secondaryInk)
                Text("© 2026 磨石工坊 · Mosto Works")
                    .font(.caption2)
                    .foregroundStyle(palette.secondaryInk.opacity(0.7))
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
    }
}

/// Offline Meadow Keepsake Gallery detail sheet with full-screen magnified lightbox, note editing, re-export, and guarded removal.
private struct TidestonePostcardArchiveDetailSheet: View {
    let record: ResonanceStatsStore.TidestonePostcardRecord
    let palette: ChimmoPalette
    let hapticsEnabled: Bool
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
            generatedDate: record.createdAt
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
                                        .accessibilityLabel(String(localized: "ts_postcard_preview_vo", defaultValue: "咩哞草甸留影卡片预览"))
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
                                        .frame(width: 34, height: 34)
                                        .background(Circle().fill(Color.black.opacity(0.45)))
                                }
                                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                                .padding(10)
                                .accessibilityLabel(String(localized: "ts_postcard_zoom_hint", defaultValue: "轻点卡片可全屏放大静观"))
                            }
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 8) {
                                Text(record.createdAt, style: .date)
                                    .font(.system(.caption2, design: .rounded).monospacedDigit().weight(.semibold))
                                    .foregroundStyle(palette.secondaryInk)
                                Text("·")
                                    .foregroundStyle(palette.secondaryInk.opacity(0.5))
                                Text(record.soundTitle)
                                    .font(.caption2.weight(.medium))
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
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(accent)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(Capsule().fill(palette.insetStageSurface))
                                }
                                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                            }

                            if isEditingNote {
                                VStack(alignment: .leading, spacing: 8) {
                                    TextField(
                                        String(localized: "ts_postcard_note_placeholder", defaultValue: "也可以留白。"),
                                        text: $draftInscription
                                    )
                                    .font(.system(.subheadline, design: .serif))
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
                                            .font(.caption2.monospacedDigit())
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
                                                .font(.caption.weight(.bold))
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
                                    .font(.system(.subheadline, design: .serif))
                                    .foregroundStyle(palette.primaryInk)
                                    .fixedSize(horizontal: false, vertical: true)
                            } else {
                                Text(String(localized: "ts_postcard_note_placeholder", defaultValue: "也可以留白。"))
                                    .font(.system(.caption, design: .serif))
                                    .foregroundStyle(palette.secondaryInk.opacity(0.7))
                            }
                        }
                        .padding(14)
                        .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.inner)

                        if let feedbackMessage {
                            Text(feedbackMessage)
                                .font(.caption.weight(.semibold))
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
                                .font(.system(.subheadline, design: .serif).weight(.bold))
                                .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.chimmoVinyl(palette: palette, tint: accent, prominent: true))
                            .disabled(renderedImage == nil || isSaving)

                            if let url = exportedURL {
                                ShareLink(item: url) {
                                    Label(String(localized: "card_share_btn", defaultValue: "分享卡片"), systemImage: "square.and.arrow.up")
                                        .font(.system(.subheadline, design: .serif).weight(.bold))
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.chimmoVinyl(palette: palette, tint: accent, prominent: false))
                            }
                        }

                        Button(role: .destructive) {
                            showDeleteConfirmation = true
                        } label: {
                            Text(String(localized: "ts_postcard_delete_btn", defaultValue: "删除此留影"))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Color.red.opacity(0.85))
                                .frame(maxWidth: .infinity, minHeight: ChimmoAffordance.minHitTarget)
                        }
                        .confirmationDialog(
                            String(localized: "ts_postcard_delete_confirm_title", defaultValue: "要从草甸留影馆删除这张离线留影吗？"),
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
            .navigationTitle(record.stage.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(String(localized: "action_done", defaultValue: "完成")) {
                        dismiss()
                    }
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
            Color(hex: 0x0B0E13).ignoresSafeArea()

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
                    .background(Circle().fill(Color.white.opacity(0.14)))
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
