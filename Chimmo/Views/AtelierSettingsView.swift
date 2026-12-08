import SwiftUI

/// Kiln Atelier Tab (Tab 3):
/// Listening insights, unified appearance & haptics controls, Tidestone guide & keepsake tools,
/// 7-member chamber room, and non-medical legal disclosures.
public struct AtelierSettingsView: View {
    @ObservedObject public var vm: ResonanceViewModel
    public let palette: ChimmoPalette

    @State private var showResetConfirmation: Bool = false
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
                HStack(alignment: .bottom, spacing: 6) {
                    ForEach(footprint) { day in
                        let barAccent = day.band?.accentColor(isNight: palette.isNight) ?? accent
                        let ratio = day.minutes > 0 ? max(0.20, min(1.0, CGFloat(day.minutes) / CGFloat(maxDayMinutes))) : 0.08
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
                                .font(.system(.caption2, design: .rounded).weight(.semibold).monospacedDigit())
                                .foregroundStyle(day.minutes > 0 ? barAccent : Color.clear)
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)

                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(day.minutes > 0 ? barAccent : palette.cardSurface.opacity(palette.isNight ? 0.45 : 0.90))
                                .frame(height: 52 * ratio)

                            Text(day.dayLabel)
                                .font(.caption2.weight(day.isToday ? .bold : .medium))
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
                .frame(minHeight: 96, alignment: .bottom)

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
                    statTile(value: "\(snap.sessionsCompleted)", label: String(localized: "ts_stat_tides", defaultValue: "潮尽回合"), accent: palette.homeAnchor)
                    statTile(value: "\(snap.frissonReleasesCount)", label: String(localized: "stat_frisson", defaultValue: "即兴琴声"), accent: palette.nightLampGold)
                }
            } else {
                HStack(spacing: 10) {
                    statTile(value: "\(snap.totalMinutes)", label: String(localized: "stat_minutes", defaultValue: "累计分钟"), accent: accent)
                    statTile(value: "\(snap.sessionsCompleted)", label: String(localized: "ts_stat_tides", defaultValue: "潮尽回合"), accent: palette.homeAnchor)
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
                        Text(String(localized: "atelier_haptics_sub", defaultValue: "切换心情、拨动潮尺或新石浮出时轻柔振动"))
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
                        Text(String(localized: "atelier_chimes_title", defaultValue: "潮汐节点泛音"))
                            .font(.system(.subheadline, design: .serif).weight(.bold))
                            .foregroundStyle(palette.primaryInk)
                            .multilineTextAlignment(.leading)
                        Text(String(localized: "atelier_chimes_sub", defaultValue: "半潮露第二石、潮尽三石连岸时轻响一缕不惊扰的泛音"))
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
                        title: String(localized: "ts_guide_nav_title", defaultValue: "石候手记 · 如何读潮"),
                        subtitle: String(localized: "ts_atelier_guide_sub", defaultValue: "三石读潮法、平静技术四维美学与桌面/锁屏 Widget 安放指南"),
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
                        subtitle: String(localized: "ts_atelier_fullscreen_sub", defaultValue: "横竖屏自适应常亮版画潮汐钟，轻点随时切白噪音与番茄潮汐"),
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
                        title: String(localized: "ts_postcard_sheet_title", defaultValue: "潮笺 · 一段时间的留印"),
                        subtitle: String(localized: "ts_atelier_postcard_sub", defaultValue: "将眼前真实水位版画与一句话印制成离线高清潮笺存入相册"),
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
