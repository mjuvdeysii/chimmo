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
            (.bomo, 340_000_000),
            (.corllo, 340_000_000),
            (.plokko, 340_000_000),
            (.doko, 360_000_000),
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
                    // Recessed circular porcelain acoustic dish pedestal + multi-layered luminous expanding sound waves
                    Canvas { ctx, size in
                        let cx = size.width * 0.5
                        let dishCenterY = size.height * 0.78
                        let dishRx: CGFloat = 31.0
                        let dishRy: CGFloat = 10.2
                        let dark = palette.isNight

                        // Soft ambient acoustic resonance halo behind singing ceramic figurine
                        if isSinging {
                            let auraCenter = CGPoint(x: cx, y: size.height * 0.48)
                            let auraR: CGFloat = 38.0
                            ctx.fill(
                                Path(ellipseIn: CGRect(x: auraCenter.x - auraR, y: auraCenter.y - auraR, width: auraR * 2, height: auraR * 2)),
                                with: .radialGradient(
                                    Gradient(colors: [
                                        accent.opacity(dark ? 0.30 : 0.18),
                                        accent.opacity(0.0)
                                    ]),
                                    center: auraCenter,
                                    startRadius: 4,
                                    endRadius: auraR
                                )
                            )
                        }

                        // 1. Porcelain Acoustic Dish Pedestal (recessed glazed dish under figurine)
                        let outerRect = CGRect(x: cx - dishRx, y: dishCenterY - dishRy, width: dishRx * 2, height: dishRy * 2)
                        let shadowRect = CGRect(x: cx - dishRx * 0.96, y: dishCenterY - dishRy * 0.72 + 2.4, width: dishRx * 1.92, height: dishRy * 1.72)
                        ctx.fill(
                            Path(ellipseIn: shadowRect),
                            with: .radialGradient(
                                Gradient(colors: [
                                    palette.elevationShadow(dayOpacity: 0.15, nightOpacity: 0.55),
                                    Color.clear
                                ]),
                                center: CGPoint(x: cx, y: dishCenterY + 2.2),
                                startRadius: 6,
                                endRadius: dishRx * 1.05
                            )
                        )

                        // Outer glazed rim body
                        ctx.fill(
                            Path(ellipseIn: outerRect),
                            with: .linearGradient(
                                Gradient(stops: [
                                    .init(color: dark ? Color(hex: 0x0C181A) : Color(hex: 0xD6E9E2), location: 0.0),
                                    .init(color: dark ? Color(hex: 0x162C2F) : Color(hex: 0xEDF6F2), location: 0.52),
                                    .init(color: dark ? Color(hex: 0x203E42) : Color(hex: 0xFFFFFF), location: 1.0)
                                ]),
                                startPoint: CGPoint(x: cx, y: outerRect.minY),
                                endPoint: CGPoint(x: cx, y: outerRect.maxY)
                            )
                        )

                        // Recessed concave ceramic bowl floor catching subtle harmonic tint bounce
                        let innerRx = dishRx - 3.0
                        let innerRy = dishRy - 1.9
                        let innerRect = CGRect(x: cx - innerRx, y: dishCenterY - innerRy + 0.4, width: innerRx * 2, height: innerRy * 2)
                        ctx.fill(
                            Path(ellipseIn: innerRect),
                            with: .radialGradient(
                                Gradient(stops: [
                                    .init(color: accent.opacity(isSinging ? (dark ? 0.36 : 0.24) : (dark ? 0.14 : 0.09)), location: 0.0),
                                    .init(color: dark ? Color(hex: 0x0D1B1D) : Color(hex: 0xE2EFEA), location: 0.68),
                                    .init(color: dark ? Color(hex: 0x071012) : Color(hex: 0xCFE3DC), location: 1.0)
                                ]),
                                center: CGPoint(x: cx, y: dishCenterY + 1.2),
                                startRadius: 2,
                                endRadius: innerRx * 1.1
                            )
                        )

                        // Delicate etched concentric resonance groove inside porcelain dish
                        let grooveRx = innerRx * 0.72
                        let grooveRy = innerRy * 0.72
                        let grooveRect = CGRect(x: cx - grooveRx, y: dishCenterY - grooveRy + 0.4, width: grooveRx * 2, height: grooveRy * 2)
                        ctx.stroke(
                            Path(ellipseIn: grooveRect),
                            with: .color(accent.opacity(isSinging ? 0.46 : (dark ? 0.20 : 0.16))),
                            lineWidth: 0.75
                        )

                        // Crisp beveled rim highlight: subtle shaded back lip -> luminous front porcelain specular lip
                        ctx.stroke(
                            Path(ellipseIn: outerRect),
                            with: .linearGradient(
                                Gradient(stops: [
                                    .init(color: Color.black.opacity(dark ? 0.42 : 0.12), location: 0.0),
                                    .init(color: accent.opacity(isSinging ? 0.45 : 0.22), location: 0.48),
                                    .init(color: Color.white.opacity(dark ? 0.28 : 0.92), location: 1.0)
                                ]),
                                startPoint: CGPoint(x: cx, y: outerRect.minY),
                                endPoint: CGPoint(x: cx, y: outerRect.maxY)
                            ),
                            lineWidth: 1.05
                        )

                        // 2. Multi-layered soft luminous expanding sound waves when tapped
                        if let age = rippleAge {
                            let waveCenter = CGPoint(x: cx, y: size.height * 0.56)
                            let maxRx = size.width * 0.48
                            let maxRy = size.height * 0.42

                            for ring in 0..<3 {
                                let shifted = age - Double(ring) * 0.18
                                guard shifted > 0.0, shifted < 0.92 else { continue }
                                let norm = shifted / 0.92
                                let ease = 1.0 - pow(1.0 - norm, 2.2)
                                let fade = pow(1.0 - norm, 1.85)
                                let weight: Double = ring == 0 ? 1.0 : (ring == 1 ? 0.68 : 0.42)

                                let rx = maxRx * CGFloat(0.28 + ease * 0.72)
                                let ry = maxRy * CGFloat(0.26 + ease * 0.74)
                                let waveRect = CGRect(x: waveCenter.x - rx, y: waveCenter.y - ry, width: rx * 2, height: ry * 2)
                                let wavePath = Path(ellipseIn: waveRect)

                                // Soft luminous outer acoustic bloom band
                                ctx.stroke(
                                    wavePath,
                                    with: .color(accent.opacity(fade * 0.22 * weight)),
                                    lineWidth: CGFloat(5.2 - Double(ring) * 1.1)
                                )
                                // Glowing harmonic core ribbon
                                ctx.stroke(
                                    wavePath,
                                    with: .linearGradient(
                                        Gradient(colors: [
                                            Color.white.opacity(fade * (dark ? 0.52 : 0.65) * weight),
                                            accent.opacity(fade * 0.62 * weight)
                                        ]),
                                        startPoint: CGPoint(x: waveCenter.x, y: waveRect.minY),
                                        endPoint: CGPoint(x: waveCenter.x, y: waveRect.maxY)
                                    ),
                                    lineWidth: CGFloat(1.9 - Double(ring) * 0.35)
                                )
                            }
                        }
                    }
                    .frame(width: 92, height: 78)
                    .allowsHitTesting(false)

                    ChimmoFigureView(
                        member: member,
                        isNight: palette.isNight,
                        isMinor: false,
                        isSinging: isSinging,
                        focusedDegree: activeSingingDegree,
                        time: time
                    )
                    .frame(width: 60, height: 68)
                    .offset(y: -3)
                }
                .frame(height: 76)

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
