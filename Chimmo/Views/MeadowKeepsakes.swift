import SwiftUI

// MARK: - Live Hum Capture & Symmetric Vocal Pitch Calibration Sheet

struct HumResonanceSheet: View {
    @ObservedObject var vm: ResonanceViewModel
    @ObservedObject var capturePipeline: HumCapturePipeline
    let palette: ChimmoPalette
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let quickPresets: [(hz: Double, key: String, fallback: String)] = [
        (131.0, "hum_preset_low", "低沉暖音"),
        (174.0, "hum_preset_warm", "柔和中音"),
        (220.0, "hum_preset_soft", "轻柔女声"),
        (256.0, "hum_preset_bright", "清亮高音")
    ]

    var body: some View {
        let accent = palette.celadonAccent

        NavigationStack {
            ZStack {
                AmbientPaperBackdrop(palette: palette, tint: accent)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        Text(String(localized: "hum_sheet_intro", defaultValue: "轻轻哼 2–3 秒任意舒服的单音，本机离线记住你的嗓音高度，让声波贴合你的声音。"))
                            .font(ChimmoTypography.body(.subheadline))
                            .lineSpacing(ChimmoTypography.bodyLineSpacing)
                            .foregroundStyle(palette.secondaryInk)
                            .fixedSize(horizontal: false, vertical: true)

                        VStack(spacing: 12) {
                            let animateRipples = capturePipeline.isRecording && !reduceMotion
                            TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: !animateRipples)) { timeline in
                                let t = animateRipples ? timeline.date.timeIntervalSinceReferenceDate : 0.0
                                ZStack(alignment: .topTrailing) {
                                    Canvas { ctx, size in
                                        let w = size.width
                                        let h = size.height
                                        let trace = capturePipeline.livePitchTrace
                                        let midY = h * 0.5
                                        let level = capturePipeline.isRecording ? capturePipeline.inputLevel : 0.08

                                        if capturePipeline.isRecording {
                                            let cx = w * 0.5
                                            let cy = midY
                                            let maxRx = w * 0.46
                                            let maxRy = h * 0.44
                                            for ring in 0..<3 {
                                                let phase = (t * 0.55 + Double(ring) / 3.0).truncatingRemainder(dividingBy: 1.0)
                                                let scale = CGFloat(0.22 + phase * 0.78) * CGFloat(0.72 + min(0.55, level * 0.65))
                                                let alpha = (1.0 - phase) * (1.0 - phase) * (0.20 + min(0.28, level * 0.35))
                                                let rx = maxRx * scale
                                                let ry = maxRy * scale
                                                let rect = CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2)
                                                ctx.stroke(Path(ellipseIn: rect), with: .color(accent.opacity(alpha)), lineWidth: 1.3)
                                            }
                                        }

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

                                    if capturePipeline.isRecording, let hz = capturePipeline.liveDetectedHz {
                                        Text(String(format: "~%.0f Hz", hz))
                                            .font(ChimmoTypography.metric(.caption2, weight: .bold))
                                            .foregroundStyle(accent)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 3)
                                            .background(Capsule().fill(palette.cardSurface.opacity(0.90)))
                                            .padding(8)
                                    }
                                }
                            }
                            .frame(height: 92)
                            .background(RoundedRectangle(cornerRadius: ChimmoRadius.inner, style: .continuous).fill(palette.insetStageSurface))
                            .accessibilityHidden(true)

                            if !capturePipeline.statusMessage.isEmpty {
                                Text(capturePipeline.statusMessage)
                                    .font(ChimmoTypography.caption(.caption, weight: .medium))
                                    .foregroundStyle(palette.homeAnchor)
                                    .fixedSize(horizontal: false, vertical: true)
                            } else if let msg = vm.humMatchMessage {
                                Text(msg)
                                    .font(ChimmoTypography.control(.caption, weight: .semibold))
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
                                            .font(ChimmoTypography.control(.subheadline, weight: .bold))
                                            .frame(maxWidth: .infinity)
                                    }
                                    .buttonStyle(.chimmoVinyl(palette: palette, tint: accent, prominent: true))

                                    Button {
                                        vm.cancelHumCapture()
                                    } label: {
                                        Text(String(localized: "action_cancel", defaultValue: "取消"))
                                            .font(ChimmoTypography.control(.subheadline, weight: .bold))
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
                                        .font(ChimmoTypography.control(.subheadline, weight: .bold))
                                        .frame(maxWidth: .infinity)
                                    }
                                    .buttonStyle(.chimmoVinyl(palette: palette, tint: accent, prominent: true))
                                    .disabled(capturePipeline.isStartingCapture)
                                }
                            }
                        }
                        .padding(16)
                        .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.card)

                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text(String(localized: "hum_quick_vocal_header", defaultValue: "直接选一种舒服的音高（再次轻点可恢复默认）"))
                                    .font(ChimmoTypography.control(.caption, weight: .bold))
                                    .foregroundStyle(palette.secondaryInk)
                                Spacer()
                                if vm.matchedHumHz != nil {
                                    Button {
                                        vm.clearMatchedHum()
                                    } label: {
                                        Text(String(localized: "hum_reset_default_btn", defaultValue: "恢复默认"))
                                            .font(ChimmoTypography.controlFixed(size: 11.5, weight: .bold))
                                            .foregroundStyle(accent)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 5)
                                            .chimmoTactileKeycap(palette: palette, tint: accent, isSelected: false, isCapsule: true)
                                    }
                                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                                }
                            }

                            ChimmoFlowRow(spacing: 8, lineSpacing: 8) {
                                ForEach(quickPresets, id: \.hz) { preset in
                                    let isPresetOn = vm.isQuickHumPresetActive(preset.hz)
                                    Button {
                                        vm.toggleQuickHumPresetHz(preset.hz)
                                    } label: {
                                        HStack(spacing: 4) {
                                            if isPresetOn {
                                                Image(systemName: "checkmark.circle.fill")
                                                    .font(.caption2.weight(.bold))
                                            }
                                            Text(Bundle.main.localizedString(forKey: preset.key, value: preset.fallback, table: nil))
                                                .font(ChimmoTypography.control(.caption, weight: .bold))
                                        }
                                    }
                                    .buttonStyle(.chimmoVinyl(palette: palette, tint: accent, prominent: isPresetOn))
                                    .accessibilityAddTraits(isPresetOn ? .isSelected : [])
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
                    .font(ChimmoTypography.control(.subheadline, weight: .semibold))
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

// MARK: - Meadow Keepsake Postcard Sheet (`草甸留影 · 一段时光` 1200x1540 PNG Export)

struct ResonanceCardShareSheet: View {
    @ObservedObject var vm: ResonanceViewModel
    let palette: ChimmoPalette
    @State private var frozen: ResonanceCardExporter.TidestonePostcardSpec

    init(vm: ResonanceViewModel, palette: ChimmoPalette, imprint: StarImprint) {
        self.vm = vm
        self.palette = palette
        _frozen = State(initialValue: .init(
            mode: vm.tidestoneMode, ebbProgress: imprint.sun, durationMinutes: vm.tidestoneFocusMinutes,
            completedCycles: max(1, vm.completedTidesToday), washKind: vm.washKind,
            activeSoundTitle: vm.activeMasterTitle, isNight: palette.isNight, scoreData: imprint.data
        ))
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var type
    @State private var renderedSpec: ResonanceCardExporter.TidestonePostcardSpec?
    @State private var renderedImage: UIImage? = nil
    @State private var exportedURL: URL? = nil
    @State private var feedbackMessage: String? = nil
    @State private var isSavingPhotos: Bool = false

    private var postcardSpec: ResonanceCardExporter.TidestonePostcardSpec {
        .init(mode: frozen.mode, ebbProgress: frozen.ebbProgress, durationMinutes: frozen.durationMinutes,
              completedCycles: frozen.completedCycles, washKind: frozen.washKind,
              activeSoundTitle: frozen.activeSoundTitle, inscription: vm.tidestonePostcardInscription,
              isNight: frozen.isNight, generatedDate: frozen.generatedDate, scoreData: frozen.scoreData)
    }

    var body: some View {
        let accent = palette.celadonAccent

        NavigationStack {
            ZStack {
                AmbientPaperBackdrop(palette: palette, tint: accent, weatherWash: vm.washKind)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        Group {
                            if let img = renderedImage {
                                Image(uiImage: img)
                                    .resizable()
                                    .scaledToFit()
                                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                    .shadow(color: palette.elevationShadow(dayOpacity: 0.14, nightOpacity: 0.36), radius: 14, y: 6)
                                    .accessibilityLabel(String(localized: "ts_postcard_preview_vo", defaultValue: "咩哞草甸留影卡片预览"))
                            } else {
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .fill(palette.cardSurface)
                                    .aspectRatio(1200.0 / 1540.0, contentMode: .fit)
                                    .overlay(ProgressView().tint(accent))
                            }
                        }
                        .frame(maxHeight: 390)

                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(String(localized: "ts_postcard_note_label", defaultValue: "给此刻留一句话"))
                                    .font(ChimmoTypography.control(.caption, weight: .bold))
                                    .foregroundStyle(palette.primaryInk)
                                Spacer()
                                Text("\(vm.tidestonePostcardInscription.count)/80")
                                    .font(ChimmoTypography.metric(.caption2))
                                    .foregroundStyle(palette.secondaryInk)
                            }

                            TextField(
                                String(localized: "ts_postcard_note_placeholder", defaultValue: "也可以留白。"),
                                text: Binding(
                                    get: { vm.tidestonePostcardInscription },
                                    set: { vm.tidestonePostcardInscription = String($0.prefix(80)) }
                                )
                            )
                            .font(ChimmoTypography.poetic(.subheadline, weight: .regular))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.insetStageSurface))
                        }
                        .padding(14)
                        .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.card)

                        if let feedbackMessage {
                            Text(feedbackMessage)
                                .font(ChimmoTypography.control(.caption, weight: .semibold))
                                .foregroundStyle(accent)
                                .multilineTextAlignment(.center)
                        }

                        Button {
                            keep(postcardSpec)
                            feedbackMessage = String(localized: "sky_kept", defaultValue: "留影已收好，可以从中取回旋律")
                        } label: {
                            Label(String(localized: "sky_keep", defaultValue: "收进本机手记"), systemImage: "book.closed")
                        }
                        .buttonStyle(.chimmoVinyl(palette: palette, tint: accent, prominent: false))
                        actionButtons(accent: accent)
                    }
                    .padding(18)
                }
            }
            .navigationTitle(String(localized: "ts_postcard_sheet_title", defaultValue: "草甸留影 · 一段时光"))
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
            .task(id: postcardSpec) {
                let currentSpec = postcardSpec
                if renderedImage != nil {
                    do { try await Task.sleep(for: .milliseconds(170)) } catch { return }
                }
                let img = await ResonanceCardExporter.renderTidestonePostcardImage(spec: currentSpec)
                guard !Task.isCancelled else { return }
                renderedImage = img
                renderedSpec = currentSpec
                exportedURL = nil
                do {
                    let url = try await ResonanceCardExporter.writePNGFile(
                        from: img,
                        band: vm.selectedBand,
                        date: currentSpec.generatedDate
                    )
                    guard !Task.isCancelled else { return }
                    exportedURL = url
                } catch {
                    feedbackMessage = error.localizedDescription
                }
            }
        }
    }

    private func keep(_ currentSpec: ResonanceCardExporter.TidestonePostcardSpec) {
        vm.stats.recordPostcardImprint(
            ResonanceStatsStore.TidestonePostcardRecord(
                createdAt: currentSpec.generatedDate,
                modeRawValue: currentSpec.mode.rawValue,
                ebbProgress: currentSpec.ebbProgress,
                durationMinutes: currentSpec.durationMinutes,
                washRawValue: currentSpec.washKind.rawValue,
                soundTitle: currentSpec.activeSoundTitle,
                inscription: currentSpec.inscription,
                isNight: currentSpec.isNight,
                scoreData: currentSpec.scoreData
            )
        )
    }

    @ViewBuilder
    private func actionButtons(accent: Color) -> some View {
        let saveBtn = Button {
            guard let img = renderedImage, let currentSpec = renderedSpec, currentSpec == postcardSpec, !isSavingPhotos else { return }
            isSavingPhotos = true
            Task {
                do {
                    try await ResonanceCardExporter.saveImageToPhotos(img)
                    keep(currentSpec)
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
                    : String(localized: "ts_postcard_save_btn", defaultValue: "保存留影"),
                systemImage: "square.and.arrow.down"
            )
            .font(ChimmoTypography.control(.subheadline, weight: .bold))
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.chimmoVinyl(palette: palette, tint: accent, prominent: true))
        .disabled(renderedImage == nil || renderedSpec != postcardSpec || isSavingPhotos)

        let shareSlot: AnyView = {
            if let url = exportedURL, renderedSpec == postcardSpec {
                return AnyView(
                    ShareLink(item: url) {
                        Label(String(localized: "card_share_btn", defaultValue: "分享卡片"), systemImage: "square.and.arrow.up")
                            .font(ChimmoTypography.control(.subheadline, weight: .bold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.chimmoVinyl(palette: palette, tint: accent, prominent: false))
                )
            } else {
                return AnyView(
                    Button {} label: {
                        Label(String(localized: "card_share_btn", defaultValue: "分享卡片"), systemImage: "square.and.arrow.up")
                            .font(ChimmoTypography.control(.subheadline, weight: .bold))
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

extension StarImprint {
    var title: String {
        switch piece {
        case let .suite(work, _):
            let duration = Int(work.fullDuration.rounded())
            let time = String(format: "%d:%02d", duration / 60, duration % 60)
            return work.source.title + " · " + (work.sectionCount > 1 ? time : SuiteScene.lake.name)
        case .atlas: return StarMovement.jade.worldName
        case .rail: return StarMovement.apricot.worldName
        case .reef: return StarMovement.iris.worldName
        case .sketch(_, let sky): return sky.title
        case .meadow: return String(localized: "wind_title", defaultValue: "风的乐谱")
        }
    }
}
