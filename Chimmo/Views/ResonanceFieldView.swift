import QuartzCore
import SwiftUI
#if os(iOS)
import UIKit
#endif

/// Primary Listening View:
/// Distraction-free porcelain acoustic console centered on the three highest-frequency controls:
/// White Noise (Rain/Wind/Warm/Mist) · Sound Wave (Rhythm) · Music (Chamber Melody),
/// coupled 1:1 with a real-time geometric Trio Acoustic Visualizer Canvas.
public struct ResonanceFieldView: View {
    @ObservedObject public var vm: ResonanceViewModel
    public let palette: ChimmoPalette

    @Namespace private var moodNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.scenePhase) private var scenePhase

    @GestureState private var isDraggingCanvas: Bool = false
    @State private var dragStartBeatHz: Double? = nil
    @State private var burstStartTime: TimeInterval = 0.0
    @State private var isBurstAnimating: Bool = false
    @State private var burstStopTask: Task<Void, Never>? = nil
    @State private var noteRippleStartTime: TimeInterval = 0.0
    @State private var accumulatedPhaseTime: Double = 0.0
    @State private var animResumeDate: Date? = nil

    public init(vm: ResonanceViewModel, palette: ChimmoPalette) {
        self.vm = vm
        self.palette = palette
    }

    private var bandAccent: Color {
        vm.selectedBand.accentColor(isNight: palette.isNight)
    }

    private var isForegroundUnoccluded: Bool {
        scenePhase == .active
            && vm.selectedTab == .field
            && !vm.isNightLampPresented
            && !vm.isHumSheetPresented
            && !vm.isCardSharePresented
    }

    private var isCanvasAnimating: Bool {
        !reduceMotion
            && isForegroundUnoccluded
            && (vm.isResonancePlaying || isDraggingCanvas || isBurstAnimating)
    }

    public var body: some View {
        ZStack {
            AmbientPaperBackdrop(palette: palette, tint: bandAccent, bandAccent: bandAccent)

            GeometryReader { geo in
                let compactScreen = type >= .xxLarge || geo.size.height < 640 || (vm.isSpecimenPlaying && geo.size.height < 690)
                Group {
                    if compactScreen {
                        ScrollView(showsIndicators: false) {
                            VStack(spacing: 14) {
                                minimalHeaderBar
                                if vm.isSpecimenPlaying {
                                    activeSpecimenBanner
                                }
                                heroTrioCanvas(side: max(188, min(232, geo.size.width - 108)))
                                naturalSoundPebbleStrip
                                trioMixerPanel
                                primaryBottomBar
                            }
                            .padding(.horizontal, 18)
                            .padding(.top, 8)
                            .padding(.bottom, 22)
                        }
                    } else {
                        let dialSide = max(196, min(266, min(geo.size.width - 96, geo.size.height * 0.34)))
                        VStack(spacing: 0) {
                            minimalHeaderBar
                            if vm.isSpecimenPlaying {
                                activeSpecimenBanner
                                    .padding(.top, 8)
                            }
                            Spacer(minLength: 10)
                            heroTrioCanvas(side: dialSide)
                            Spacer(minLength: 14)
                            naturalSoundPebbleStrip
                            Spacer(minLength: 12)
                            trioMixerPanel
                            Spacer(minLength: 12)
                            primaryBottomBar
                        }
                        .padding(.horizontal, 18)
                        .padding(.top, 8)
                        .padding(.bottom, 16)
                    }
                }
            }
        }
        .sheet(isPresented: Binding(get: { !vm.hasCompletedOnboarding }, set: { if !$0 { vm.hasCompletedOnboarding = true } })) {
            OnboardingIntentSheet(vm: vm, palette: palette)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .onAppear {
            if isCanvasAnimating && animResumeDate == nil {
                animResumeDate = Date()
            }
        }
        .onDisappear {
            burstStopTask?.cancel()
            burstStopTask = nil
            isBurstAnimating = false
            if let start = animResumeDate {
                accumulatedPhaseTime += max(0.0, Date().timeIntervalSince(start))
                animResumeDate = nil
            }
        }
        .onChange(of: isCanvasAnimating) { _, animating in
            if animating {
                if animResumeDate == nil {
                    animResumeDate = Date()
                }
            } else if let start = animResumeDate {
                accumulatedPhaseTime += max(0.0, Date().timeIntervalSince(start))
                animResumeDate = nil
            }
        }
        .onChange(of: vm.frissonBurstPulse) { _, _ in
            burstStartTime = CACurrentMediaTime()
            isBurstAnimating = true
            burstStopTask?.cancel()
            burstStopTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 1_050_000_000)
                guard !Task.isCancelled else { return }
                isBurstAnimating = false
            }
        }
        .onChange(of: vm.musicNotePulse) { _, _ in
            noteRippleStartTime = CACurrentMediaTime()
        }
        .onChange(of: isDraggingCanvas) { _, dragging in
            if !dragging {
                dragStartBeatHz = nil
            }
        }
    }

    // MARK: - Minimal Distraction-Free Header

    private var minimalHeaderBar: some View {
        let timerActive = (vm.sleepTimerMinutes != nil && vm.sleepRemainingSeconds > 0)
        let timerText: String = {
            if timerActive {
                let m = vm.sleepRemainingSeconds / 60
                let s = vm.sleepRemainingSeconds % 60
                return String(format: "%02d:%02d", m, s)
            }
            return String(localized: "field_timer_off", defaultValue: "定时")
        }()

        return HStack(spacing: 8) {
            HStack(spacing: 8) {
                KilnDuoBrandCrestView(palette: palette, size: 22)
                Text(String(localized: "app_short_name", defaultValue: "咩哞"))
                    .font(.system(.headline, design: .rounded).weight(.bold))
                    .foregroundStyle(palette.primaryInk)
            }
            .accessibilityElement(children: .combine)

            Spacer(minLength: 8)

            Menu {
                ForEach([15, 30, 45, 60], id: \.self) { mins in
                    Button {
                        vm.setSleepTimer(minutes: mins)
                    } label: {
                        let title = String(format: String(localized: "timer_menu_mins_fmt", defaultValue: "%lld 分钟后渐弱停止"), mins)
                        if vm.sleepTimerMinutes == mins {
                            Label(title, systemImage: "checkmark")
                        } else {
                            Text(title)
                        }
                    }
                }
                if vm.sleepTimerMinutes != nil {
                    Divider()
                    Button(role: .destructive) {
                        vm.setSleepTimer(minutes: nil)
                    } label: {
                        Text(String(localized: "timer_menu_cancel", defaultValue: "取消定时"))
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    ChimmoCraftMark(.sleepTimer, color: timerActive ? bandAccent : palette.primaryInk)
                        .frame(width: 15, height: 15)
                    Text(timerText)
                        .font(.system(.caption, design: .rounded).weight(.bold).monospacedDigit())
                        .foregroundStyle(timerActive ? bandAccent : palette.primaryInk)
                        .lineLimit(1)
                }
                .padding(.horizontal, 12)
                .frame(height: 40)
                .frame(minHeight: 44)
                .background(
                    Capsule()
                        .fill(palette.insetStageSurface)
                        .overlay(
                            Capsule()
                                .strokeBorder(timerActive ? bandAccent.opacity(0.42) : Color.clear, lineWidth: 1)
                        )
                )
            }
            .accessibilityLabel(String(localized: "field_timer_vo", defaultValue: "设置定时关闭"))
            .accessibilityValue(timerText)

            Button {
                vm.isNightLampPresented = true
            } label: {
                ChimmoCraftMark(.nightLampHalo, color: palette.nightLampGold)
                    .frame(width: 20, height: 20)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(palette.insetStageSurface))
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.2))
            .accessibilityLabel(String(localized: "field_night_lamp_vo", defaultValue: "开启夜间暗屏模式"))
        }
    }

    // MARK: - Active Library Preview Banner

    private var activeSpecimenBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "music.note")
                .font(.caption.weight(.bold))
                .foregroundStyle(bandAccent)

            Text(String(format: String(localized: "field_specimen_banner_fmt", defaultValue: "正在试听：%@"), vm.activeMasterTitle))
                .font(.caption.weight(.semibold))
                .foregroundStyle(palette.primaryInk)
                .lineLimit(1)

            Spacer(minLength: 4)

            Button {
                vm.stopSpecimenPlayback()
            } label: {
                Image(systemName: "pause.circle.fill")
                    .font(.title3)
                    .foregroundStyle(bandAccent)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
            .accessibilityLabel(String(localized: "action_pause_specimen", defaultValue: "停止试听"))
        }
        .padding(.leading, 14)
        .padding(.trailing, 4)
        .frame(minHeight: 44)
        .background(
            Capsule()
                .fill(palette.cardSurface)
                .overlay(Capsule().strokeBorder(bandAccent.opacity(0.28), lineWidth: 1))
        )
    }

    // MARK: - Real-Time Trio Acoustic Visualizer Canvas (Noise + Wave + Music)

    private func heroTrioCanvas(side: CGFloat) -> some View {
        let increased = (contrast == .increased)
        let shouldAnimate = isCanvasAnimating
        let noiseLvl = vm.noiseLevel
        let waveLvl = vm.effectiveWaveLevel
        let musicLvl = vm.musicLevel

        let centerTitle: String = {
            if noiseLvl > 0.02 {
                return vm.washKind.title
            }
            if waveLvl > 0.02 {
                return vm.selectedBand.shortActionLabel
            }
            if musicLvl > 0.02 {
                return vm.currentMusicCapsule.shortName
            }
            return vm.washKind.title
        }()

        return TimelineView(.animation(minimumInterval: reduceMotion ? 0.5 : 1.0 / 60.0, paused: !shouldAnimate)) { timeline in
            let delta = shouldAnimate ? (animResumeDate.map { max(0.0, timeline.date.timeIntervalSince($0)) } ?? 0.0) : 0.0
            let now = accumulatedPhaseTime + delta
            let env = vm.isResonancePlaying ? vm.synth.currentAcousticEnvelope() : .silent
            let scale = ResonanceKinematics.orbPulseScale(
                phaseTime: now,
                beatHz: vm.beatHz,
                energy: env.rmsEnergy,
                frissonCharge: 0.0,
                reduceMotion: reduceMotion || !shouldAnimate
            )
            let burstProgress: Double = {
                guard isBurstAnimating, burstStartTime > 0, !reduceMotion else { return 0.0 }
                let dt = CACurrentMediaTime() - burstStartTime
                return (dt >= 0 && dt < 0.95) ? dt / 0.95 : 0.0
            }()
            let noteRippleProgress: Double = {
                guard vm.isResonancePlaying, musicLvl > 0.02, noteRippleStartTime > 0, !reduceMotion else { return 0.0 }
                let dt = CACurrentMediaTime() - noteRippleStartTime
                return (dt >= 0 && dt < 0.85) ? dt / 0.85 : 0.0
            }()

            ZStack {
                // Soft borderless breathing pond halo
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                bandAccent.opacity(vm.isResonancePlaying ? (palette.isNight ? 0.18 : 0.11) : 0.04),
                                Color.clear
                            ],
                            center: .center,
                            startRadius: side * 0.25,
                            endRadius: side * 0.56 * scale
                        )
                    )
                    .frame(width: side * 1.12, height: side * 1.12)

                Circle()
                    .fill(palette.cardSurface.opacity(palette.isNight ? 0.92 : 0.96))
                    .frame(width: side, height: side)
                    .shadow(color: palette.elevationShadow(dayOpacity: 0.08, nightOpacity: 0.34), radius: 24, y: 8)
                    .overlay(
                        Circle()
                            .strokeBorder(
                                increased ? bandAccent.opacity(0.85) : Color.clear,
                                lineWidth: increased ? 2.0 : 0.0
                            )
                    )

                Canvas { ctx, size in
                    let outerR = min(size.width, size.height) * 0.485
                    if noiseLvl > 0.02 {
                        drawNoiseLayer(in: ctx, size: size, outerR: outerR, noiseLvl: noiseLvl, now: now)
                    }
                    if waveLvl > 0.02 {
                        drawWaveLayer(
                            in: ctx,
                            size: size,
                            outerR: outerR,
                            waveLvl: waveLvl,
                            scale: scale,
                            shimmerEnergy: env.shimmerEnergy,
                            now: now
                        )
                    }
                    drawMusicAndRipples(
                        in: ctx,
                        size: size,
                        outerR: outerR,
                        musicLvl: musicLvl,
                        now: now,
                        noteRippleProgress: noteRippleProgress,
                        burstProgress: burstProgress
                    )
                }
                .frame(width: side, height: side)
                .allowsHitTesting(false)

                // Clean visual core: Play/Pause glyph + single 2-char mood label
                VStack(spacing: 6) {
                    ZStack {
                        Circle()
                            .fill(vm.isResonancePlaying ? bandAccent.opacity(palette.isNight ? 0.20 : 0.12) : palette.insetStageSurface)
                            .frame(width: 58, height: 58)
                        Image(systemName: vm.isResonancePlaying ? "pause.fill" : "play.fill")
                            .font(.title2.weight(.bold))
                            .foregroundStyle(vm.isResonancePlaying ? bandAccent : palette.primaryInk)
                            .offset(x: vm.isResonancePlaying ? 0 : 1.5)
                    }

                    Text(centerTitle)
                        .font(.system(.title3, design: .rounded).weight(.bold))
                        .foregroundStyle(palette.primaryInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    // 3 tiny visual activity dots: Noise / Wave / Music
                    HStack(spacing: 6) {
                        Circle()
                            .fill(noiseLvl > 0.02 ? palette.celadonAccent : palette.divider)
                            .frame(width: 6, height: 6)
                        Circle()
                            .fill(waveLvl > 0.02 ? bandAccent : palette.divider)
                            .frame(width: 6, height: 6)
                        Circle()
                            .fill(musicLvl > 0.02 ? palette.nightLampGold : palette.divider)
                            .frame(width: 6, height: 6)
                    }
                    .padding(.top, 1)
                }
                .allowsHitTesting(false)
            }
            .contentShape(Circle())
            .onTapGesture {
                vm.toggleResonancePlayback()
            }
            .onLongPressGesture(minimumDuration: 0.55) {
                vm.triggerGentleMusicalSpark()
            }
            .simultaneousGesture(
                DragGesture(minimumDistance: 14)
                    .updating($isDraggingCanvas) { _, state, _ in
                        state = true
                    }
                    .onChanged { value in
                        guard vm.effectiveWaveLevel > 0.02 else { return }
                        let anchorHz = dragStartBeatHz ?? vm.beatHz
                        if dragStartBeatHz == nil {
                            dragStartBeatHz = anchorHz
                        }
                        let deltaHz = Double(value.translation.width) * 0.14
                        let next = ResonanceKinematics.clampedBeatHz(anchorHz + deltaHz)
                        let rounded = (next * 2.0).rounded() / 2.0
                        if abs(rounded - vm.beatHz) >= 0.49 {
                            vm.updateInteractiveDial(beatHz: rounded)
                        }
                    }
                    .onEnded { _ in
                        dragStartBeatHz = nil
                    }
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(String(localized: "field_dial_vo_label", defaultValue: "声音画布"))
            .accessibilityValue(
                String(
                    format: String(localized: "trio_canvas_vo_fmt", defaultValue: "%@，%@"),
                    centerTitle,
                    vm.isResonancePlaying ? String(localized: "state_playing", defaultValue: "正在播放") : String(localized: "state_paused", defaultValue: "已暂停")
                )
            )
            .accessibilityHint(String(localized: "trio_canvas_vo_hint", defaultValue: "轻点播放或暂停，长按弹出一串轻柔琴声"))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction {
                vm.toggleResonancePlayback()
            }
            .accessibilityAction(named: String(localized: "trio_spark_vo", defaultValue: "弹一串轻柔琴声")) {
                vm.triggerGentleMusicalSpark()
            }
        }
    }

    private func drawNoiseLayer(
        in ctx: GraphicsContext,
        size: CGSize,
        outerR: CGFloat,
        noiseLvl: Double,
        now: Double
    ) {
        let cx = size.width * 0.5
        let cy = size.height * 0.5
        let clipCircle = Path(ellipseIn: CGRect(x: cx - outerR, y: cy - outerR, width: outerR * 2, height: outerR * 2))
        var clipped = ctx
        clipped.clip(to: clipCircle)

        let noiseColor = palette.celadonAccent
        let nAlpha = (vm.isResonancePlaying ? 0.46 : 0.22) * noiseLvl

        switch vm.washKind {
        case .rainBrown:
            drawRainLayer(in: &clipped, size: size, noiseColor: noiseColor, noiseLvl: noiseLvl, nAlpha: nAlpha, now: now)
        case .streamWater:
            drawStreamLayer(in: &clipped, cx: cx, cy: cy, outerR: outerR, noiseColor: noiseColor, noiseLvl: noiseLvl, nAlpha: nAlpha, now: now)
        case .breezePink:
            drawWindLayer(in: &clipped, cx: cx, cy: cy, outerR: outerR, noiseColor: noiseColor, noiseLvl: noiseLvl, nAlpha: nAlpha, now: now)
        case .distantThunder:
            drawThunderLayer(in: &clipped, size: size, cx: cx, cy: cy, outerR: outerR, noiseColor: noiseColor, noiseLvl: noiseLvl, nAlpha: nAlpha, now: now)
        case .kilnOvertone:
            drawOceanWaveLayer(in: &clipped, cx: cx, cy: cy, outerR: outerR, noiseColor: noiseColor, noiseLvl: noiseLvl, nAlpha: nAlpha, now: now)
        case .mistWhite:
            drawVelvetMistLayer(in: &clipped, cx: cx, cy: cy, outerR: outerR, noiseColor: noiseColor, noiseLvl: noiseLvl, nAlpha: nAlpha, now: now)
        }
    }

    private func drawRainLayer(in ctx: inout GraphicsContext, size: CGSize, noiseColor: Color, noiseLvl: Double, nAlpha: Double, now: Double) {
        let dropCount = max(8, Int(26 * noiseLvl))
        for idx in 0..<dropCount {
            let seed = Double(idx) * 1.6180339
            let xFrac = seed.truncatingRemainder(dividingBy: 1.0) * 0.86 + 0.07
            let speed = 0.26 + Double(idx % 5) * 0.065
            let yFrac = (seed * 3.1 + now * speed).truncatingRemainder(dividingBy: 1.2) - 0.1
            let x0 = size.width * CGFloat(xFrac)
            let y0 = size.height * CGFloat(yFrac)
            let len = CGFloat(10 + (idx % 4) * 4)
            var drop = Path()
            drop.move(to: CGPoint(x: x0, y: y0))
            drop.addLine(to: CGPoint(x: x0 - 3.2, y: y0 + len))
            ctx.stroke(drop, with: .color(noiseColor.opacity(nAlpha)), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
        }
    }

    private func drawStreamLayer(in ctx: inout GraphicsContext, cx: CGFloat, cy: CGFloat, outerR: CGFloat, noiseColor: Color, noiseLvl: Double, nAlpha: Double, now: Double) {
        for idx in 0..<3 {
            let yBase = cy + CGFloat(idx - 1) * outerR * 0.34
            var ribbon = Path()
            for s in 0...32 {
                let u = CGFloat(s) / 32.0
                let x = (cx - outerR) + u * outerR * 2.0
                let phase = u * .pi * 3.0 + CGFloat(now * 1.15) + CGFloat(idx) * 1.2
                let waveY = sin(phase) * (7.0 * CGFloat(noiseLvl))
                let pt = CGPoint(x: x, y: yBase + waveY)
                if s == 0 { ribbon.move(to: pt) } else { ribbon.addLine(to: pt) }
            }
            ctx.stroke(ribbon, with: .color(noiseColor.opacity(nAlpha * 0.72)), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
        }
        let bubbleCount = max(5, Int(10 * noiseLvl))
        for idx in 0..<bubbleCount {
            let seed = Double(idx) * 2.236067
            let phase = (seed + now * (0.18 + Double(idx % 3) * 0.05)).truncatingRemainder(dividingBy: 1.0)
            let bx = cx + CGFloat(sin(seed * 4.0) * 0.62) * outerR
            let by = cy + outerR * 0.68 - CGFloat(phase) * outerR * 1.36
            let br = CGFloat(2.5 + Double(idx % 3) * 1.4)
            let rect = CGRect(x: bx - br, y: by - br, width: br * 2, height: br * 2)
            ctx.stroke(Path(ellipseIn: rect), with: .color(noiseColor.opacity(nAlpha * (1.0 - abs(phase - 0.5) * 1.6))), lineWidth: 1.3)
        }
    }

    private func drawWindLayer(in ctx: inout GraphicsContext, cx: CGFloat, cy: CGFloat, outerR: CGFloat, noiseColor: Color, noiseLvl: Double, nAlpha: Double, now: Double) {
        for idx in 0..<3 {
            let yBase = cy + CGFloat(idx - 1) * outerR * 0.36
            var ribbon = Path()
            let steps = 40
            for s in 0...steps {
                let u = CGFloat(s) / CGFloat(steps)
                let x = (cx - outerR) + u * outerR * 2.0
                let phase = u * .pi * 2.2 + CGFloat(now * 0.72) + CGFloat(idx) * 1.5
                let waveY = sin(phase) * (10.5 * CGFloat(noiseLvl))
                let pt = CGPoint(x: x, y: yBase + waveY)
                if s == 0 { ribbon.move(to: pt) } else { ribbon.addLine(to: pt) }
            }
            ctx.stroke(ribbon, with: .color(noiseColor.opacity(nAlpha * 0.85)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
        }
    }

    private func drawThunderLayer(in ctx: inout GraphicsContext, size: CGSize, cx: CGFloat, cy: CGFloat, outerR: CGFloat, noiseColor: Color, noiseLvl: Double, nAlpha: Double, now: Double) {
        let glowPulse = 0.25 + 0.75 * pow(max(0.0, sin(now * 0.55)), 4.0)
        let glowR = outerR * (0.72 + 0.14 * CGFloat(glowPulse))
        let glowRect = CGRect(x: cx - glowR, y: cy - glowR, width: glowR * 2, height: glowR * 2)
        ctx.fill(Path(ellipseIn: glowRect), with: .color(palette.nightLampGold.opacity(nAlpha * 0.22 * glowPulse)))
        drawRainLayer(in: &ctx, size: size, noiseColor: noiseColor, noiseLvl: noiseLvl * 0.75, nAlpha: nAlpha * 0.85, now: now * 0.85)
    }

    private func drawOceanWaveLayer(in ctx: inout GraphicsContext, cx: CGFloat, cy: CGFloat, outerR: CGFloat, noiseColor: Color, noiseLvl: Double, nAlpha: Double, now: Double) {
        for idx in 0..<3 {
            let progress = (now / 9.2 + Double(idx) * 0.33).truncatingRemainder(dividingBy: 1.0)
            let r = outerR * CGFloat(0.28 + 0.62 * progress)
            let fade = sin(progress * .pi)
            let rect = CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)
            ctx.stroke(
                Path(ellipseIn: rect),
                with: .color(noiseColor.opacity(nAlpha * 0.85 * fade)),
                style: StrokeStyle(lineWidth: 2.0 * CGFloat(max(0.4, noiseLvl)))
            )
        }
    }

    private func drawVelvetMistLayer(in ctx: inout GraphicsContext, cx: CGFloat, cy: CGFloat, outerR: CGFloat, noiseColor: Color, noiseLvl: Double, nAlpha: Double, now: Double) {
        let moteCount = max(10, Int(24 * noiseLvl))
        for idx in 0..<moteCount {
            let seed = Double(idx) * 2.39996
            let ang = CGFloat(seed + now * (0.06 + Double(idx % 3) * 0.03))
            let rad = outerR * CGFloat(0.40 + Double(idx % 7) / 7.0 * 0.44)
            let px = cx + cos(ang) * rad
            let py = cy + sin(ang) * rad
            let mr = CGFloat(2.0 + Double(idx % 3) * 1.1)
            let rect = CGRect(x: px - mr, y: py - mr, width: mr * 2, height: mr * 2)
            ctx.fill(Path(ellipseIn: rect), with: .color(noiseColor.opacity(nAlpha * 0.72)))
        }
    }

    private func drawWaveLayer(
        in ctx: GraphicsContext,
        size: CGSize,
        outerR: CGFloat,
        waveLvl: Double,
        scale: CGFloat,
        shimmerEnergy: Double,
        now: Double
    ) {
        let cx = size.width * 0.5
        let cy = size.height * 0.5
        let baseR = outerR * 0.56 * scale
        let lobes = CGFloat(4 + vm.selectedBand.bandIndex * 2)
        let speedFactor = max(0.35, min(2.2, vm.beatHz * 0.08))

        for ring in 0..<3 {
            let rBase = baseR + CGFloat(ring) * 12.0
            let amp = CGFloat((2.4 + waveLvl * 4.4) - Double(ring) * 0.7 + shimmerEnergy * 3.2)
            let phaseOffset = CGFloat(now * (speedFactor + Double(ring) * 0.25))
            var p = Path()
            let steps = 84
            for s in 0...steps {
                let theta = CGFloat(s) / CGFloat(steps) * CGFloat.pi * 2.0
                let r = rBase + sin(theta * lobes + phaseOffset) * amp
                let pt = CGPoint(x: cx + cos(theta) * r, y: cy + sin(theta) * r)
                if s == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
            p.closeSubpath()
            let baseAlpha = vm.isResonancePlaying ? 0.52 : 0.22
            let alpha = max(0.06, (baseAlpha - Double(ring) * 0.11) * max(0.28, waveLvl))
            ctx.stroke(p, with: .color(bandAccent.opacity(alpha)), lineWidth: ring == 0 ? 2.2 : 1.2)
        }
    }

    private func drawMusicAndRipples(
        in ctx: GraphicsContext,
        size: CGSize,
        outerR: CGFloat,
        musicLvl: Double,
        now: Double,
        noteRippleProgress: Double,
        burstProgress: Double
    ) {
        let cx = size.width * 0.5
        let cy = size.height * 0.5

        if musicLvl > 0.02 {
            let orbCount = 5
            let orbitR = outerR * 0.72
            let baseAlpha = (vm.isResonancePlaying ? 0.85 : 0.35) * max(0.3, musicLvl)
            let dotR = CGFloat(2.8 + musicLvl * 2.6)
            let haloR = dotR * 2.2
            for idx in 0..<orbCount {
                let angle = CGFloat(now * 0.28) + CGFloat(idx) * (.pi * 2.0 / CGFloat(orbCount))
                let radialWave = sin(CGFloat(now * 0.9) + CGFloat(idx) * 1.3) * 6.0 * CGFloat(musicLvl)
                let r = orbitR + radialWave
                let px = cx + cos(angle) * r
                let py = cy + sin(angle) * r
                let orbColor = idx.isMultiple(of: 2) ? palette.nightLampGold : palette.harmonyWash
                let haloRect = CGRect(x: px - haloR, y: py - haloR, width: haloR * 2, height: haloR * 2)
                let dotRect = CGRect(x: px - dotR, y: py - dotR, width: dotR * 2, height: dotR * 2)
                ctx.fill(Path(ellipseIn: haloRect), with: .color(orbColor.opacity(baseAlpha * 0.24)))
                ctx.fill(Path(ellipseIn: dotRect), with: .color(orbColor.opacity(baseAlpha)))
            }
        }

        if noteRippleProgress > 0.001 && noteRippleProgress < 1.0 {
            let r = outerR * (0.34 + CGFloat(noteRippleProgress) * 0.44)
            let alpha = (1.0 - noteRippleProgress) * 0.36 * musicLvl
            let rect = CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)
            ctx.stroke(Path(ellipseIn: rect), with: .color(palette.nightLampGold.opacity(alpha)), lineWidth: 1.8)
        }

        if burstProgress > 0.001 && burstProgress < 1.0 {
            let burstR = outerR * (0.32 + CGFloat(burstProgress) * 0.64)
            let burstAlpha = (1.0 - burstProgress) * 0.72
            let rect = CGRect(x: cx - burstR, y: cy - burstR, width: burstR * 2, height: burstR * 2)
            let lw = 3.2 * (1.0 - CGFloat(burstProgress) * 0.5)
            ctx.stroke(
                Path(ellipseIn: rect),
                with: .color(palette.nightLampGold.opacity(burstAlpha)),
                style: StrokeStyle(lineWidth: lw, lineCap: .round)
            )
        }
    }

    // MARK: - 6-Sound Natural Pebble Strip (Rain · Stream · Wind · Thunder · Waves · White)

    @ViewBuilder
    private var naturalSoundPebbleStrip: some View {
        let increased = (contrast == .increased)

        let pebbles = ForEach(AcousticWashKind.allCases) { kind in
            let selected = (vm.washKind == kind && vm.noiseLevel > 0.02)
            let pebbleColor = palette.celadonAccent

            Button {
                withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.78)) {
                    vm.selectWashKind(kind)
                }
            } label: {
                VStack(spacing: 4) {
                    Image(systemName: kind.iconName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(selected ? palette.contrastInkOnAccent : pebbleColor)
                    Text(kind.title)
                        .font(.system(.caption2, design: .rounded).weight(.bold))
                        .foregroundStyle(selected ? palette.contrastInkOnAccent : palette.primaryInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .frame(maxWidth: .infinity)
                .frame(minHeight: 54)
                .padding(.horizontal, 4)
                .background {
                    if selected {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(pebbleColor)
                            .matchedGeometryEffect(id: "ActiveMoodPill", in: moodNamespace)
                            .shadow(color: palette.elevationShadow(dayOpacity: 0.14, nightOpacity: 0.28), radius: 6, y: 2)
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(increased ? palette.primaryInk : Color.clear, lineWidth: increased ? 2.0 : 0)
                            )
                    } else {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(palette.cardSurface.opacity(palette.isNight ? 0.55 : 0.65))
                    }
                }
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
            .accessibilityLabel(kind.title)
            .accessibilityAddTraits(selected ? .isSelected : [])
        }

        if type >= .xxLarge {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
                pebbles
            }
            .padding(5)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(palette.insetStageSurface))
        } else {
            HStack(spacing: 5) {
                pebbles
            }
            .padding(5)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(palette.insetStageSurface))
        }
    }

    // MARK: - Core 3-Track Visual Mixer (White Noise · Gentle Wave · Music)

    private var trioMixerPanel: some View {
        VStack(spacing: 0) {
            // Track 1: White Noise (Rain / Stream / Wind / Thunder / Waves / White)
            VisualTrioFaderRow(
                iconName: vm.washKind.iconName,
                shortLabel: vm.washKind.title,
                value: vm.noiseLevel,
                accent: palette.celadonAccent,
                pattern: .noise(vm.washKind),
                palette: palette,
                onIconTap: {
                    vm.cycleWashKind()
                },
                onValueChange: { next in
                    vm.setNoiseLevel(next, autoStart: true)
                },
                trailingAction: nil,
                iconAccessibilityLabel: String(format: String(localized: "trio_noise_switch_vo", defaultValue: "切换自然声，当前：%@"), vm.washKind.title),
                sliderAccessibilityLabel: String(localized: "trio_noise_label", defaultValue: "白噪音音量")
            )

            Divider().overlay(palette.divider).padding(.horizontal, 14)

            // Track 2: Gentle Wave (Cycles Sleep/Unwind/Flow/Focus mood on tap)
            VisualTrioFaderRow(
                iconName: "waveform.path",
                shortLabel: vm.effectiveWaveLevel > 0.02
                    ? vm.selectedBand.shortActionLabel
                    : String(localized: "trio_wave_short", defaultValue: "柔波"),
                value: vm.effectiveWaveLevel,
                accent: bandAccent,
                pattern: .wave(lobes: 2 + vm.selectedBand.bandIndex),
                palette: palette,
                onIconTap: {
                    vm.cycleWaveMood()
                },
                onValueChange: { next in
                    vm.setWaveLevel(next, autoStart: true)
                },
                trailingAction: nil,
                iconAccessibilityLabel: String(
                    format: String(localized: "trio_wave_switch_vo", defaultValue: "切换柔和声波节奏，当前：%@"),
                    vm.selectedBand.shortActionLabel
                ),
                sliderAccessibilityLabel: String(localized: "trio_wave_label", defaultValue: "声波强度")
            )

            Divider().overlay(palette.divider).padding(.horizontal, 14)

            // Track 3: Music (Chamber Melody + Instant Chord Spark)
            VisualTrioFaderRow(
                iconName: "music.note",
                shortLabel: vm.currentMusicCapsule.shortName,
                value: vm.musicLevel,
                accent: palette.nightLampGold,
                pattern: .music(vm.currentMusicCapsule.sparklinePoints),
                palette: palette,
                onIconTap: {
                    vm.cycleMusicTrack()
                },
                onValueChange: { next in
                    vm.setMusicLevel(next, autoStart: true)
                },
                trailingAction: (
                    icon: "sparkles",
                    label: String(localized: "trio_spark_vo", defaultValue: "弹一串轻柔琴声"),
                    handler: {
                        vm.triggerGentleMusicalSpark()
                    }
                ),
                iconAccessibilityLabel: String(format: String(localized: "trio_music_switch_vo", defaultValue: "切换轻音乐，当前：%@"), vm.currentMusicCapsule.shortName),
                sliderAccessibilityLabel: String(localized: "trio_music_label", defaultValue: "轻音乐音量")
            )
        }
        .padding(.vertical, 4)
        .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.card)
    }

    // MARK: - Single Serene Bottom Play Capsule

    private var primaryBottomBar: some View {
        Button {
            vm.toggleResonancePlayback()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: vm.isResonancePlaying ? "pause.fill" : "play.fill")
                    .font(.body.weight(.bold))
                Text(vm.isResonancePlaying
                     ? String(localized: "action_pause", defaultValue: "暂停")
                     : String(localized: "action_start", defaultValue: "开始放松"))
                    .font(.system(.headline, design: .rounded).weight(.bold))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 54)
            .foregroundStyle(palette.contrastInkOnAccent)
            .background(
                Capsule()
                    .fill(bandAccent)
                    .shadow(color: bandAccent.opacity(palette.isNight ? 0.28 : 0.22), radius: 10, y: 4)
            )
        }
        .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.4))
        .accessibilityLabel(vm.isResonancePlaying
                            ? String(localized: "action_pause_sound", defaultValue: "暂停播放")
                            : String(localized: "action_play_sound", defaultValue: "开始播放"))
    }
}

// MARK: - Tactile Visual Fader Row (Icon Switcher + Custom Textured Scrub Bar)

private struct VisualTrioFaderRow: View {
    enum VisualPattern {
        case noise(AcousticWashKind)
        case wave(lobes: Int)
        case music([Double])
    }

    let iconName: String
    let shortLabel: String
    let value: Double
    let accent: Color
    let pattern: VisualPattern
    let palette: ChimmoPalette
    let onIconTap: () -> Void
    let onValueChange: (Double) -> Void
    let trailingAction: (icon: String, label: String, handler: () -> Void)?
    let iconAccessibilityLabel: String
    let sliderAccessibilityLabel: String

    @State private var lastEdgeHaptic: Int = 0
    @Environment(\.dynamicTypeSize) private var type

    private var isActive: Bool { value > 0.02 }

    var body: some View {
        HStack(spacing: 10) {
            Button(action: onIconTap) {
                HStack(spacing: 5) {
                    Image(systemName: iconName)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(isActive ? accent : palette.secondaryInk)
                    Text(shortLabel)
                        .font(.system(.caption, design: .rounded).weight(.bold))
                        .foregroundStyle(isActive ? palette.primaryInk : palette.secondaryInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .padding(.horizontal, 10)
                .frame(width: type >= .xxLarge ? 98 : 80, height: 38, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(isActive ? accent.opacity(palette.isNight ? 0.18 : 0.11) : palette.insetStageSurface)
                )
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
            .frame(minHeight: ChimmoAffordance.minHitTarget)
            .accessibilityLabel(iconAccessibilityLabel)

            GeometryReader { geo in
                let width = max(1, geo.size.width)
                let height = geo.size.height
                let clamped = max(0.0, min(1.0, value))
                let fillW = max(clamped > 0.02 ? 16 : 0, width * CGFloat(clamped))

                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(palette.insetStageSurface)

                    // Textured visual meter showing the live sonic character of each track
                    Canvas { ctx, size in
                        let w = size.width
                        let h = size.height
                        let midY = h * 0.5
                        let activeRect = CGRect(x: 0, y: 0, width: fillW, height: h)
                        let pill = RoundedRectangle(cornerRadius: 11, style: .continuous).path(in: activeRect)

                        if clamped > 0.02 {
                            ctx.fill(pill, with: .color(accent.opacity(palette.isNight ? 0.28 : 0.18)))
                        }

                        var clipped = ctx
                        clipped.clip(to: RoundedRectangle(cornerRadius: 11, style: .continuous).path(in: CGRect(origin: .zero, size: size)))

                        switch pattern {
                        case .noise:
                            let count = 16
                            for idx in 0..<count {
                                let x = (CGFloat(idx) + 0.5) / CGFloat(count) * w
                                let inside = x <= fillW
                                let lineH: CGFloat = idx.isMultiple(of: 2) ? 10 : 6
                                var drop = Path()
                                drop.move(to: CGPoint(x: x + 1.5, y: midY - lineH * 0.5))
                                drop.addLine(to: CGPoint(x: x - 1.5, y: midY + lineH * 0.5))
                                clipped.stroke(
                                    drop,
                                    with: .color(inside ? accent.opacity(0.85) : palette.secondaryInk.opacity(0.22)),
                                    style: StrokeStyle(lineWidth: 1.6, lineCap: .round)
                                )
                            }

                        case .wave(let lobes):
                            var wave = Path()
                            let steps = 48
                            let amp = max(2.2, (h * 0.28) * CGFloat(max(0.18, clamped)))
                            for s in 0...steps {
                                let u = CGFloat(s) / CGFloat(steps)
                                let x = u * w
                                let y = midY + sin(u * .pi * 2.0 * CGFloat(lobes)) * amp
                                if s == 0 { wave.move(to: CGPoint(x: x, y: y)) } else { wave.addLine(to: CGPoint(x: x, y: y)) }
                            }
                            clipped.stroke(
                                wave,
                                with: .color(clamped > 0.02 ? accent.opacity(0.82) : palette.secondaryInk.opacity(0.26)),
                                style: StrokeStyle(lineWidth: 1.8, lineCap: .round)
                            )

                        case .music(let points):
                            let count = max(1, points.count)
                            let barW: CGFloat = 3.0
                            for (idx, ptVal) in points.enumerated() {
                                let x = (CGFloat(idx) + 0.5) / CGFloat(count) * w
                                let inside = x <= fillW
                                let barH = max(5.0, (h - 12.0) * CGFloat(ptVal))
                                let rect = CGRect(x: x - barW * 0.5, y: midY - barH * 0.5, width: barW, height: barH)
                                clipped.fill(
                                    Capsule().path(in: rect),
                                    with: .color(inside ? accent.opacity(0.90) : palette.secondaryInk.opacity(0.24))
                                )
                            }
                        }
                    }
                    .allowsHitTesting(false)

                    // Precision handle thumb
                    let thumbX = max(10, min(width - 10, width * CGFloat(clamped)))
                    Capsule()
                        .fill(isActive ? accent : palette.secondaryInk.opacity(0.45))
                        .frame(width: 5, height: max(16, height * 0.52))
                        .position(x: thumbX, y: height * 0.5)
                        .allowsHitTesting(false)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { drag in
                            let raw = Double(drag.location.x / width)
                            let snapped = raw < 0.05 ? 0.0 : min(1.0, raw)
                            onValueChange(snapped)
                            let edge: Int = snapped <= 0.001 ? -1 : (snapped >= 0.99 ? 1 : 0)
                            if edge != 0 && edge != lastEdgeHaptic {
                                lastEdgeHaptic = edge
                                AcousticHapticsEngine.shared.playScrubTick()
                            } else if edge == 0 {
                                lastEdgeHaptic = 0
                            }
                        }
                        .onEnded { _ in
                            lastEdgeHaptic = 0
                        }
                )
            }
            .frame(height: 38)
            .frame(minHeight: ChimmoAffordance.minHitTarget)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(sliderAccessibilityLabel)
            .accessibilityValue("\(Int((value * 100).rounded()))%")
            .accessibilityAdjustableAction { dir in
                let delta = dir == .increment ? 0.15 : -0.15
                onValueChange(max(0.0, min(1.0, value + delta)))
            }

            if let trailing = trailingAction {
                Button(action: trailing.handler) {
                    Image(systemName: trailing.icon)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(accent)
                        .frame(width: 38, height: 38)
                        .background(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(accent.opacity(palette.isNight ? 0.18 : 0.11))
                        )
                }
                .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.2))
                .frame(minWidth: 40, minHeight: ChimmoAffordance.minHitTarget)
                .accessibilityLabel(trailing.label)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
    }
}

// MARK: - Live Hum Capture & Root Calibration Sheet (Housed in Tab 3 Tools)

struct HumResonanceSheet: View {
    @ObservedObject var vm: ResonanceViewModel
    @ObservedObject var capturePipeline: HumCapturePipeline
    let palette: ChimmoPalette
    @Environment(\.dismiss) private var dismiss

    private let quickPresets: [(hz: Double, key: String, fallback: String)] = [
        (131.0, "hum_preset_low", "低沉暖音"),
        (174.0, "hum_preset_warm", "柔和中音"),
        (220.0, "hum_preset_soft", "轻柔女声"),
        (256.0, "hum_preset_bright", "清亮高音")
    ]

    var body: some View {
        let accent = vm.selectedBand.accentColor(isNight: palette.isNight)

        NavigationStack {
            ZStack {
                AmbientPaperBackdrop(palette: palette, tint: accent)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        Text(String(localized: "hum_sheet_intro", defaultValue: "轻轻哼 2–3 秒任意舒服的单音，本机离线记住你的嗓音高度，让声波贴合你的声音。"))
                            .font(.subheadline)
                            .foregroundStyle(palette.secondaryInk)
                            .fixedSize(horizontal: false, vertical: true)

                        VStack(spacing: 12) {
                            Canvas { ctx, size in
                                let w = size.width
                                let h = size.height
                                let trace = capturePipeline.livePitchTrace
                                let midY = h * 0.5

                                var baseline = Path()
                                baseline.move(to: CGPoint(x: 10, y: midY))
                                baseline.addLine(to: CGPoint(x: w - 10, y: midY))
                                ctx.stroke(baseline, with: .color(palette.divider), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))

                                if trace.count >= 2 {
                                    var curve = Path()
                                    for (idx, val) in trace.enumerated() {
                                        let x = 12 + (w - 24) * CGFloat(idx) / CGFloat(max(1, trace.count - 1))
                                        let y = h - (14 + CGFloat(val) * (h - 28))
                                        if idx == 0 { curve.move(to: CGPoint(x: x, y: y)) } else { curve.addLine(to: CGPoint(x: x, y: y)) }
                                    }
                                    ctx.stroke(curve, with: .color(accent), style: StrokeStyle(lineWidth: 3.0, lineCap: .round, lineJoin: .round))
                                } else {
                                    let barCount = 18
                                    let level = capturePipeline.isRecording ? capturePipeline.inputLevel : 0.08
                                    for b in 0..<barCount {
                                        let frac = CGFloat(b) / CGFloat(barCount - 1)
                                        let env = sin(frac * .pi)
                                        let bh = max(6.0, (h - 24) * CGFloat(level) * env)
                                        let bx = 14 + frac * (w - 28)
                                        let rect = CGRect(x: bx - 2.5, y: midY - bh * 0.5, width: 5, height: bh)
                                        ctx.fill(Capsule().path(in: rect), with: .color(accent.opacity(capturePipeline.isRecording ? 0.78 : 0.25)))
                                    }
                                }
                            }
                            .frame(height: 82)
                            .background(RoundedRectangle(cornerRadius: ChimmoRadius.inner, style: .continuous).fill(palette.insetStageSurface))
                            .accessibilityHidden(true)

                            if !capturePipeline.statusMessage.isEmpty {
                                Text(capturePipeline.statusMessage)
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(palette.homeAnchor)
                                    .fixedSize(horizontal: false, vertical: true)
                            } else if let msg = vm.humMatchMessage {
                                Text(msg)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(accent)
                            }

                            HStack(spacing: 10) {
                                if capturePipeline.isRecording {
                                    Button {
                                        Task {
                                            let matched = await vm.finishHumResonance()
                                            if matched {
                                                dismiss()
                                            }
                                        }
                                    } label: {
                                        Text(String(localized: "hum_btn_finish", defaultValue: "完成匹配"))
                                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                                            .frame(maxWidth: .infinity)
                                    }
                                    .buttonStyle(.chimmoVinyl(palette: palette, tint: accent, prominent: true))

                                    Button {
                                        vm.cancelHumCapture()
                                    } label: {
                                        Text(String(localized: "action_cancel", defaultValue: "取消"))
                                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                                    }
                                    .buttonStyle(.chimmoVinyl(palette: palette, tint: palette.secondaryInk, prominent: false))
                                } else {
                                    Button {
                                        vm.beginHumCalibration()
                                    } label: {
                                        Label(
                                            capturePipeline.isStartingCapture
                                                ? String(localized: "hum_btn_starting", defaultValue: "正在准备麦克风...")
                                                : String(localized: "hum_btn_start", defaultValue: "开始轻哼"),
                                            systemImage: "mic.fill"
                                        )
                                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                                        .frame(maxWidth: .infinity)
                                    }
                                    .buttonStyle(.chimmoVinyl(palette: palette, tint: accent, prominent: true))
                                    .disabled(capturePipeline.isStartingCapture)
                                }
                            }
                        }
                        .padding(16)
                        .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.card)

                        VStack(alignment: .leading, spacing: 8) {
                            Text(String(localized: "hum_quick_vocal_header", defaultValue: "直接选一种舒服的音高（无需麦克风）"))
                                .font(.caption.weight(.bold))
                                .foregroundStyle(palette.secondaryInk)

                            ChimmoFlowRow(spacing: 8, lineSpacing: 8) {
                                ForEach(quickPresets, id: \.hz) { preset in
                                    Button {
                                        vm.applyQuickHumPresetHz(preset.hz)
                                        dismiss()
                                    } label: {
                                        Text(Bundle.main.localizedString(forKey: preset.key, value: preset.fallback, table: nil))
                                            .font(.system(.caption, design: .rounded).weight(.bold))
                                    }
                                    .buttonStyle(.chimmoVinyl(palette: palette, tint: accent, prominent: false))
                                }
                            }
                        }
                    }
                    .padding(18)
                }
            }
            .navigationTitle(String(localized: "hum_sheet_title", defaultValue: "跟着轻哼调音高"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(String(localized: "action_done", defaultValue: "完成")) {
                        dismiss()
                    }
                    .frame(minWidth: 44, minHeight: 44)
                }
            }
            .onDisappear {
                if capturePipeline.isRecording || capturePipeline.isStartingCapture {
                    vm.cancelHumCapture()
                }
            }
        }
    }
}

// MARK: - Async PNG Keepsake Card Share Sheet (Housed in Tab 3 Tools)

struct ResonanceCardShareSheet: View {
    @ObservedObject var vm: ResonanceViewModel
    let palette: ChimmoPalette

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var type
    @State private var generatedDate: Date = Date()
    @State private var renderedImage: UIImage? = nil
    @State private var exportedURL: URL? = nil
    @State private var feedbackMessage: String? = nil
    @State private var isSavingPhotos: Bool = false

    private var spec: ResonanceCardExporter.Spec {
        ResonanceCardExporter.Spec(
            band: vm.selectedBand,
            beatHz: vm.beatHz,
            carrierHz: vm.carrierHz,
            washKind: vm.washKind,
            presetTitle: vm.activeMasterTitle,
            totalMinutes: vm.stats.snapshot.totalMinutes,
            isNight: palette.isNight,
            generatedDate: generatedDate,
            pureAmbientWashOnly: vm.pureAmbientWashOnly || vm.effectiveWaveLevel <= 0.02
        )
    }

    var body: some View {
        let accent = vm.selectedBand.accentColor(isNight: palette.isNight)

        NavigationStack {
            ZStack {
                AmbientPaperBackdrop(palette: palette, tint: accent)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        Group {
                            if let img = renderedImage {
                                Image(uiImage: img)
                                    .resizable()
                                    .scaledToFit()
                                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                                    .shadow(color: palette.elevationShadow(dayOpacity: 0.14, nightOpacity: 0.36), radius: 14, y: 6)
                                    .accessibilityLabel(
                                        spec.pureAmbientWashOnly
                                            ? vm.washKind.title
                                            : String(format: String(localized: "card_preview_vo_fmt", defaultValue: "今日聆听卡片预览，%@"), vm.activeMasterTitle)
                                    )
                            } else {
                                RoundedRectangle(cornerRadius: 22, style: .continuous)
                                    .fill(palette.cardSurface)
                                    .aspectRatio(1080.0 / 1350.0, contentMode: .fit)
                                    .overlay(ProgressView().tint(accent))
                            }
                        }
                        .frame(maxHeight: 420)

                        if let feedbackMessage {
                            Text(feedbackMessage)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(accent)
                                .multilineTextAlignment(.center)
                        }

                        actionButtons(accent: accent)
                    }
                    .padding(18)
                }
            }
            .navigationTitle(String(localized: "card_sheet_title", defaultValue: "今日聆听卡片"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(String(localized: "action_done", defaultValue: "完成")) {
                        dismiss()
                    }
                    .frame(minWidth: 44, minHeight: 44)
                }
            }
            .task(id: spec) {
                let currentSpec = spec
                let img = await ResonanceCardExporter.renderCardImage(spec: currentSpec)
                guard !Task.isCancelled else { return }
                renderedImage = img
                do {
                    exportedURL = try await ResonanceCardExporter.writePNGFile(
                        from: img,
                        band: currentSpec.band,
                        date: currentSpec.generatedDate
                    )
                } catch {
                    feedbackMessage = error.localizedDescription
                }
            }
        }
    }

    @ViewBuilder
    private func actionButtons(accent: Color) -> some View {
        let saveBtn = Button {
            guard let img = renderedImage, !isSavingPhotos else { return }
            isSavingPhotos = true
            Task {
                do {
                    try await ResonanceCardExporter.saveImageToPhotos(img)
                    feedbackMessage = String(localized: "card_saved_ok", defaultValue: "已保存到手机相册")
                } catch {
                    feedbackMessage = error.localizedDescription
                }
                isSavingPhotos = false
            }
        } label: {
            Label(
                isSavingPhotos
                    ? String(localized: "card_saving", defaultValue: "保存中...")
                    : String(localized: "card_save_photos", defaultValue: "存入相册"),
                systemImage: "square.and.arrow.down"
            )
            .font(.system(.subheadline, design: .rounded).weight(.bold))
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.chimmoVinyl(palette: palette, tint: accent, prominent: true))
        .disabled(renderedImage == nil || isSavingPhotos)

        let shareSlot: AnyView = {
            if let url = exportedURL {
                return AnyView(
                    ShareLink(item: url) {
                        Label(String(localized: "card_share_btn", defaultValue: "分享卡片"), systemImage: "square.and.arrow.up")
                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.chimmoVinyl(palette: palette, tint: accent, prominent: false))
                )
            } else {
                return AnyView(
                    Button {} label: {
                        Label(String(localized: "card_share_btn", defaultValue: "分享卡片"), systemImage: "square.and.arrow.up")
                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.chimmoVinyl(palette: palette, tint: accent, prominent: false))
                    .disabled(true)
                )
            }
        }()

        if type >= .xxLarge {
            VStack(spacing: 10) {
                saveBtn
                shareSlot
            }
        } else {
            HStack(spacing: 12) {
                saveBtn
                shareSlot
            }
        }
    }
}

// MARK: - 5-Second Visual-First Intent Picker

struct OnboardingIntentSheet: View {
    @ObservedObject var vm: ResonanceViewModel
    let palette: ChimmoPalette
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let accent = vm.selectedBand.accentColor(isNight: palette.isNight)

        ZStack {
            AmbientPaperBackdrop(palette: palette, tint: accent)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            KilnDuoBrandCrestView(palette: palette, size: 22)
                            Text(String(localized: "onboard_eyebrow", defaultValue: "咩哞 · 100% 本地离线"))
                                .font(.caption.weight(.bold))
                                .foregroundStyle(accent)
                        }

                        Text(String(localized: "onboard_title", defaultValue: "此刻想听什么？"))
                            .font(.system(.title, design: .rounded).weight(.bold))
                            .foregroundStyle(palette.primaryInk)
                            .fixedSize(horizontal: false, vertical: true)

                        Text(String(localized: "onboard_sub", defaultValue: "点一张卡片立即出声，雨声、声波与轻音乐都可自由调配。"))
                            .font(.subheadline)
                            .foregroundStyle(palette.secondaryInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, 8)

                    VStack(spacing: 12) {
                        intentCard(
                            intent: .sleep,
                            icon: "cloud.rain.fill",
                            title: String(localized: "onboard_sleep_title", defaultValue: "夜雨伴眠"),
                            subtitle: String(localized: "onboard_sleep_sub", defaultValue: "细雨声 · 极轻慢波 · 温暖钢琴"),
                            bars: (noise: 0.72, wave: 0.30, music: 0.38),
                            tint: BrainwaveBand.delta.accentColor(isNight: palette.isNight)
                        )
                        intentCard(
                            intent: .unwind,
                            icon: "drop.fill",
                            title: String(localized: "onboard_unwind_title", defaultValue: "溪流放空"),
                            subtitle: String(localized: "onboard_unwind_sub", defaultValue: "山涧溪流 · 缓波 · 轻柔大提琴"),
                            bars: (noise: 0.64, wave: 0.32, music: 0.50),
                            tint: BrainwaveBand.theta.accentColor(isNight: palette.isNight)
                        )
                        intentCard(
                            intent: .focus,
                            icon: "wind",
                            title: String(localized: "onboard_focus_title", defaultValue: "山风轻读"),
                            subtitle: String(localized: "onboard_focus_sub", defaultValue: "林间风声 · 舒缓节律 · 极淡琴音"),
                            bars: (noise: 0.58, wave: 0.32, music: 0.44),
                            tint: BrainwaveBand.alpha.accentColor(isNight: palette.isNight)
                        )
                        intentCard(
                            intent: .pureRain,
                            icon: "cloud.bolt.rain.fill",
                            title: String(localized: "onboard_rain_title", defaultValue: "夜雨远雷"),
                            subtitle: String(localized: "onboard_rain_sub", defaultValue: "夜雨配天边远雷 · 纯自然声不加声波"),
                            bars: (noise: 0.78, wave: 0.0, music: 0.0),
                            tint: BrainwaveBand.gamma.accentColor(isNight: palette.isNight)
                        )
                    }

                    Button {
                        vm.hasCompletedOnboarding = true
                        dismiss()
                    } label: {
                        Text(String(localized: "onboard_skip", defaultValue: "先自己逛逛"))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(palette.secondaryInk)
                            .frame(maxWidth: .infinity, minHeight: ChimmoAffordance.minHitTarget)
                    }
                    .padding(.top, 2)
                }
                .padding(20)
            }
        }
    }

    private func intentCard(
        intent: ResonanceViewModel.OnboardingIntent,
        icon: String,
        title: String,
        subtitle: String,
        bars: (noise: Double, wave: Double, music: Double),
        tint: Color
    ) -> some View {
        Button {
            vm.applyOnboardingIntent(intent)
            dismiss()
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(tint.opacity(palette.isNight ? 0.22 : 0.14))
                        .frame(width: 46, height: 46)
                    Image(systemName: icon)
                        .font(.body.weight(.bold))
                        .foregroundStyle(tint)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(.headline, design: .rounded).weight(.bold))
                        .foregroundStyle(palette.primaryInk)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(palette.secondaryInk)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                MiniTrioBarsView(
                    noise: bars.noise,
                    wave: bars.wave,
                    music: bars.music,
                    noiseColor: palette.celadonAccent,
                    waveColor: tint,
                    musicColor: palette.nightLampGold,
                    trackColor: palette.insetStageSurface
                )
            }
            .padding(14)
            .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.card, tint: tint)
        }
        .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.2))
    }
}

/// Compact 3-bar visual signature (White Noise · Wave · Music) reusable across onboarding, library & mini bar.
public struct MiniTrioBarsView: View {
    public let noise: Double
    public let wave: Double
    public let music: Double
    public let noiseColor: Color
    public let waveColor: Color
    public let musicColor: Color
    public let trackColor: Color
    public var barWidth: CGFloat = 5
    public var barHeight: CGFloat = 24
    public var barSpacing: CGFloat = 4

    public init(
        noise: Double,
        wave: Double,
        music: Double,
        noiseColor: Color,
        waveColor: Color,
        musicColor: Color,
        trackColor: Color,
        barWidth: CGFloat = 5,
        barHeight: CGFloat = 24,
        barSpacing: CGFloat = 4
    ) {
        self.noise = noise
        self.wave = wave
        self.music = music
        self.noiseColor = noiseColor
        self.waveColor = waveColor
        self.musicColor = musicColor
        self.trackColor = trackColor
        self.barWidth = barWidth
        self.barHeight = barHeight
        self.barSpacing = barSpacing
    }

    public var body: some View {
        HStack(alignment: .bottom, spacing: barSpacing) {
            bar(value: noise, color: noiseColor)
            bar(value: wave, color: waveColor)
            bar(value: music, color: musicColor)
        }
        .frame(height: barHeight, alignment: .bottom)
        .accessibilityHidden(true)
    }

    private func bar(value: Double, color: Color) -> some View {
        let clamped = max(0.0, min(1.0, value))
        let minH = max(3, barHeight * 0.22)
        return RoundedRectangle(cornerRadius: barWidth * 0.5, style: .continuous)
            .fill(clamped > 0.02 ? color : trackColor)
            .frame(width: barWidth, height: max(minH, barHeight * CGFloat(clamped)))
    }
}
