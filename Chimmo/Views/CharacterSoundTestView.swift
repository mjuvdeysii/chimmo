import SwiftUI

/// Interactive 7-member note friends room (Acoustic Valley):
/// Humanist Dual-Voice typography, Mosto Works Mint-Celadon 2.5D porcelain keycap tiles,
/// and true symmetric Start/Stop gentle chamber ensemble toggle (`合奏温柔和弦 <-> 停止合奏`).
public struct CharacterSoundTestView: View {
    public let palette: ChimmoPalette
    public var onAuditionMember: (ChimmoMember) -> Void

    @State private var activeSingingDegree: Int? = nil
    @State private var activeRippleStartTimes: [Int: Double] = [:]
    @State private var isEnsemblePlaying: Bool = false
    @State private var resetTask: Task<Void, Never>? = nil
    @State private var chordTask: Task<Void, Never>? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.scenePhase) private var scenePhase

    public init(
        palette: ChimmoPalette,
        onAuditionMember: @escaping (ChimmoMember) -> Void = { _ in }
    ) {
        self.palette = palette
        self.onAuditionMember = onAuditionMember
    }

    public var body: some View {
        let seaAccent = palette.celadonAccent

        ZStack {
            AmbientPaperBackdrop(palette: palette, tint: seaAccent)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 11) {
                            KilnDuoBrandCrestView(palette: palette, size: 30)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(String(localized: "guild_header_title", defaultValue: "声波山谷 · 七位音符朋友"))
                                    .font(ChimmoTypography.title(.subheadline, weight: .bold))
                                    .foregroundStyle(palette.primaryInk)
                                Text(String(localized: "guild_header_sub", defaultValue: "轻点任意一位听它的毛毡琴声；下方合奏按钮随时可开启或停止。"))
                                    .font(ChimmoTypography.body(.caption))
                                    .lineSpacing(3.5)
                                    .foregroundStyle(palette.secondaryInk)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        Button {
                            toggleWelcomeEnsemble()
                        } label: {
                            HStack(spacing: 7) {
                                Image(systemName: isEnsemblePlaying ? "stop.fill" : "play.fill")
                                    .font(.caption.weight(.bold))
                                Text(isEnsemblePlaying
                                     ? String(localized: "guild_stop_triad", defaultValue: "停止合奏")
                                     : String(localized: "guild_play_triad", defaultValue: "合奏一段温柔和弦（Do · Mi · Sol）"))
                                    .font(ChimmoTypography.control(.caption, weight: .bold))
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(
                            .chimmoVinyl(
                                palette: palette,
                                tint: isEnsemblePlaying ? palette.homeAnchor : seaAccent,
                                prominent: true
                            )
                        )
                        .accessibilityAddTraits(isEnsemblePlaying ? .isSelected : [])
                    }
                    .padding(18)
                    .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.card, tint: seaAccent)

                    let columns = type >= .xxLarge
                        ? [GridItem(.flexible())]
                        : [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
                    let pauseGuildAnim = reduceMotion || scenePhase != .active
                    TimelineView(.animation(minimumInterval: 1.0 / 20.0, paused: pauseGuildAnim)) { timeline in
                        let animTime = pauseGuildAnim ? 0.0 : timeline.date.timeIntervalSinceReferenceDate
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(ChimmoMember.allCases) { member in
                                memberCard(member, time: animTime)
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 30)
            }
        }
        .navigationTitle(String(localized: "guild_nav_title", defaultValue: "音符朋友的室内乐房"))
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear {
            stopWelcomeEnsemble()
            resetTask?.cancel()
            resetTask = nil
        }
    }

    private func toggleWelcomeEnsemble() {
        if isEnsemblePlaying {
            stopWelcomeEnsemble()
        } else {
            startWelcomeEnsemble()
        }
    }

    private func stopWelcomeEnsemble() {
        chordTask?.cancel()
        chordTask = nil
        isEnsemblePlaying = false
        activeSingingDegree = nil
    }

    private func startWelcomeEnsemble() {
        chordTask?.cancel()
        isEnsemblePlaying = true
        let phrase: [(member: ChimmoMember, pauseNs: UInt64)] = [
            (.taono, 320_000_000),
            (.plokko, 320_000_000),
            (.corllo, 520_000_000),
            (.vielle, 340_000_000),
            (.corllo, 340_000_000),
            (.plokko, 340_000_000),
            (.chimmo, 360_000_000),
            (.taono, 860_000_000)
        ]
        chordTask = Task { @MainActor in
            while !Task.isCancelled && isEnsemblePlaying {
                for step in phrase {
                    guard !Task.isCancelled && isEnsemblePlaying else { return }
                    triggerMember(step.member)
                    try? await Task.sleep(nanoseconds: step.pauseNs)
                }
            }
        }
    }

    private func memberCard(_ member: ChimmoMember, time: Double) -> some View {
        let isSinging = (activeSingingDegree == member.degree)
        let accent = palette.isNight ? member.nightGlowColor : member.accentColor
        let rippleAge: Double? = {
            guard !reduceMotion, let start = activeRippleStartTimes[member.degree] else { return nil }
            let age = time - start
            return (age >= 0.0 && age <= 1.25) ? age : nil
        }()

        return Button {
            triggerMember(member)
        } label: {
            VStack(spacing: 9) {
                ZStack {
                    if let age = rippleAge {
                        Canvas { ctx, size in
                            let center = CGPoint(x: size.width * 0.5, y: size.height * 0.56)
                            let maxR = min(size.width, size.height) * 0.52
                            for ring in 0..<2 {
                                let shifted = age - Double(ring) * 0.22
                                guard shifted > 0.0, shifted < 1.0 else { continue }
                                let radius = CGFloat(0.28 + shifted * 0.72) * maxR
                                let alpha = (1.0 - shifted) * (1.0 - shifted) * (ring == 0 ? 0.48 : 0.28)
                                let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
                                ctx.stroke(Path(ellipseIn: rect), with: .color(accent.opacity(alpha)), lineWidth: ring == 0 ? 1.8 : 1.2)
                            }
                        }
                        .frame(width: 78, height: 74)
                        .allowsHitTesting(false)
                    }

                    ChimmoFigureView(
                        member: member,
                        isNight: palette.isNight,
                        isMinor: false,
                        isSinging: isSinging,
                        focusedDegree: activeSingingDegree,
                        time: time
                    )
                    .frame(width: 60, height: 68)
                }
                .frame(height: 70)

                VStack(spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text("\(member.degree)")
                            .font(ChimmoTypography.metric(.caption, weight: .bold))
                            .foregroundStyle(accent)
                        Text(member.solfege)
                            .font(ChimmoTypography.title(.subheadline, weight: .bold))
                            .foregroundStyle(palette.primaryInk)
                    }
                    Text("\(member.localizedName) · \(member.roleLabel)")
                        .font(ChimmoTypography.caption(.caption2))
                        .foregroundStyle(palette.secondaryInk)
                        .lineLimit(type.isAccessibilitySize ? 2 : 1)
                        .minimumScaleFactor(0.8)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .padding(.horizontal, 10)
            .chimmoTactileKeycap(
                palette: palette,
                tint: accent,
                isSelected: false,
                cornerRadius: ChimmoRadius.inner
            )
        }
        .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.6))
        .accessibilityLabel(String(format: String(localized: "vo_pair_fmt", defaultValue: "%@ · %@"), member.localizedName, member.voiceOverSummary))
        .accessibilityHint(String(localized: "guild_member_hint", defaultValue: "轻点试听该音阶音色与触感"))
    }

    private func triggerMember(_ member: ChimmoMember) {
        activeRippleStartTimes[member.degree] = Date().timeIntervalSinceReferenceDate
        if reduceMotion {
            activeSingingDegree = member.degree
        } else {
            withAnimation(.spring(response: 0.24, dampingFraction: 0.62)) {
                activeSingingDegree = member.degree
            }
        }
        onAuditionMember(member)

        resetTask?.cancel()
        resetTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 520_000_000)
            guard !Task.isCancelled else { return }
            if activeSingingDegree == member.degree {
                activeSingingDegree = nil
            }
        }
    }
}

/// Sculptural dual kiln crest emblem representing Mie & Mou harmonic dialogue.
public struct KilnDuoBrandCrestView: View {
    public let palette: ChimmoPalette
    public var size: CGFloat = 28

    public init(palette: ChimmoPalette, size: CGFloat = 28) {
        self.palette = palette
        self.size = size
    }

    public var body: some View {
        ChimmoDuoBadgeView(
            isNight: palette.isNight,
            accentColor: palette.isNight ? palette.nightLampGold : palette.celadonAccent,
            melodyActive: false,
            cowAwake: true
        )
        .frame(width: size * 1.45, height: size)
        .accessibilityHidden(true)
    }
}
