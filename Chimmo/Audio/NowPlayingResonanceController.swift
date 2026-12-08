import Foundation
#if os(iOS)
import MediaPlayer
import UIKit
#endif

/// Offline lock-screen & Control Center media transport controller rendering live intertidal woodcut artwork.
@MainActor
public final class NowPlayingResonanceController {
    private let enabled: Bool
    private var playTargetToken: Any?
    private var pauseTargetToken: Any?
    private var toggleTargetToken: Any?
    private var stopTargetToken: Any?
    private var nextTargetToken: Any?
    private var prevTargetToken: Any?

    private var cachedArtworkKey: String = ""
    #if os(iOS)
    private var cachedArtwork: MPMediaItemArtwork?
    #endif

    public init(enabled: Bool = true) {
        self.enabled = enabled
    }

    deinit {
        #if os(iOS)
        if enabled {
            let capturedPlay = playTargetToken
            let capturedPause = pauseTargetToken
            let capturedToggle = toggleTargetToken
            let capturedStop = stopTargetToken
            let capturedNext = nextTargetToken
            let capturedPrev = prevTargetToken
            DispatchQueue.main.async {
                let center = MPRemoteCommandCenter.shared()
                if let t = capturedPlay { center.playCommand.removeTarget(t) }
                if let t = capturedPause { center.pauseCommand.removeTarget(t) }
                if let t = capturedToggle { center.togglePlayPauseCommand.removeTarget(t) }
                if let t = capturedStop { center.stopCommand.removeTarget(t) }
                if let t = capturedNext { center.nextTrackCommand.removeTarget(t) }
                if let t = capturedPrev { center.previousTrackCommand.removeTarget(t) }
            }
        }
        #endif
    }

    public func bindCommands(
        onPlay: @escaping @MainActor () -> Void,
        onPause: @escaping @MainActor () -> Void,
        onToggle: @escaping @MainActor () -> Void,
        onNextBand: (@MainActor () -> Void)? = nil,
        onPreviousBand: (@MainActor () -> Void)? = nil
    ) {
        guard enabled else { return }
        #if os(iOS)
        unbindCommands()
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.isEnabled = true
        center.pauseCommand.isEnabled = true
        center.togglePlayPauseCommand.isEnabled = true
        center.stopCommand.isEnabled = true
        center.nextTrackCommand.isEnabled = (onNextBand != nil)
        center.previousTrackCommand.isEnabled = (onPreviousBand != nil)

        playTargetToken = center.playCommand.addTarget { _ in
            Task { @MainActor in onPlay() }
            return .success
        }
        pauseTargetToken = center.pauseCommand.addTarget { _ in
            Task { @MainActor in onPause() }
            return .success
        }
        toggleTargetToken = center.togglePlayPauseCommand.addTarget { _ in
            Task { @MainActor in onToggle() }
            return .success
        }
        stopTargetToken = center.stopCommand.addTarget { _ in
            Task { @MainActor in onPause() }
            return .success
        }
        if let onNextBand {
            nextTargetToken = center.nextTrackCommand.addTarget { _ in
                Task { @MainActor in onNextBand() }
                return .success
            }
        }
        if let onPreviousBand {
            prevTargetToken = center.previousTrackCommand.addTarget { _ in
                Task { @MainActor in onPreviousBand() }
                return .success
            }
        }
        #endif
    }

    public func updateNowPlaying(
        title: String,
        bandLabel: String,
        isPlaying: Bool,
        durationSeconds: Double?,
        elapsedSeconds: Double?,
        accentHex: UInt32,
        isNight: Bool,
        ebbProgress: Double = 0.0,
        wash: TidestoneWashDescriptor = .kilnOvertone
    ) {
        guard enabled else { return }
        #if os(iOS)
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: title,
            MPMediaItemPropertyArtist: String(localized: "brand_full_title", defaultValue: "咩哞 · Mie & Mou"),
            MPMediaItemPropertyAlbumTitle: bandLabel,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0,
            MPNowPlayingInfoPropertyIsLiveStream: durationSeconds == nil
        ]
        if let durationSeconds, durationSeconds.isFinite, durationSeconds > 0 {
            info[MPMediaItemPropertyPlaybackDuration] = durationSeconds
        }
        if let elapsedSeconds, elapsedSeconds.isFinite, elapsedSeconds >= 0 {
            info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = elapsedSeconds
        }

        let clampedEbb = ebbProgress.isFinite ? max(0.0, min(1.0, ebbProgress)) : 0.0
        let stage = TidestoneStage.from(ebbProgress: clampedEbb)
        let bucket = Int((clampedEbb * 10.0).rounded())
        let key = "\(accentHex)-\(isNight)-\(stage.rawValue)-\(bucket)-\(wash.rawValue)"
        if key != cachedArtworkKey || cachedArtwork == nil {
            cachedArtworkKey = key
            cachedArtwork = MPMediaItemArtwork(boundsSize: CGSize(width: 320, height: 320)) { size in
                let side = max(96.0, min(512.0, min(size.width, size.height)))
                return Self.renderLockscreenArtwork(
                    size: CGSize(width: side, height: side),
                    accentHex: accentHex,
                    isNight: isNight,
                    ebbProgress: clampedEbb,
                    wash: wash
                )
            }
        }
        if let artwork = cachedArtwork {
            info[MPMediaItemPropertyArtwork] = artwork
        }
        let center = MPNowPlayingInfoCenter.default()
        center.nowPlayingInfo = info
        center.playbackState = isPlaying ? .playing : .paused
        #endif
    }

    /// Clears lock-screen banner while preserving bound remote commands so external play still works.
    public func clearNowPlayingInfo() {
        guard enabled else { return }
        #if os(iOS)
        let center = MPNowPlayingInfoCenter.default()
        center.nowPlayingInfo = nil
        center.playbackState = .stopped
        #endif
    }

    public func unbindCommands() {
        #if os(iOS)
        let center = MPRemoteCommandCenter.shared()
        if let t = playTargetToken { center.playCommand.removeTarget(t) }
        if let t = pauseTargetToken { center.pauseCommand.removeTarget(t) }
        if let t = toggleTargetToken { center.togglePlayPauseCommand.removeTarget(t) }
        if let t = stopTargetToken { center.stopCommand.removeTarget(t) }
        if let t = nextTargetToken { center.nextTrackCommand.removeTarget(t) }
        if let t = prevTargetToken { center.previousTrackCommand.removeTarget(t) }
        center.playCommand.isEnabled = false
        center.pauseCommand.isEnabled = false
        center.togglePlayPauseCommand.isEnabled = false
        center.stopCommand.isEnabled = false
        center.nextTrackCommand.isEnabled = false
        center.previousTrackCommand.isEnabled = false
        playTargetToken = nil
        pauseTargetToken = nil
        toggleTargetToken = nil
        stopTargetToken = nil
        nextTargetToken = nil
        prevTargetToken = nil
        #endif
    }

    #if os(iOS)
    /// Renders a gallery-mounted Tidestone woodcut print matching the exact live intertidal water level & natural soundscape.
    nonisolated public static func renderLockscreenArtwork(
        size: CGSize,
        accentHex: UInt32,
        isNight: Bool,
        ebbProgress: Double = 0.48,
        wash: TidestoneWashDescriptor = .kilnOvertone
    ) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            let rect = CGRect(origin: .zero, size: size)
            let pal = TidestonePrintColors(isNight: isNight)

            TidestoneCoreGraphicsRenderer.setFill(cg, hex: pal.mountPaperHex)
            cg.fill(rect)

            let pad = max(8.0, min(size.width, size.height) * 0.068)
            let bottomMat = max(14.0, min(size.width, size.height) * 0.145)
            let plateRect = CGRect(
                x: pad,
                y: pad,
                width: max(32.0, size.width - pad * 2.0),
                height: max(32.0, size.height - pad - bottomMat)
            )

            TidestoneCoreGraphicsRenderer.drawPlate(
                in: cg,
                rect: plateRect,
                ebbProgress: ebbProgress,
                isNight: isNight,
                phaseTime: 1.2,
                wash: wash,
                isPlaying: true,
                compactDetail: sideIsCompact(size)
            )

            TidestoneCoreGraphicsRenderer.setStroke(cg, hex: pal.borderLineHex, alpha: 0.92)
            cg.setLineWidth(max(1.0, min(size.width, size.height) * 0.004))
            cg.stroke(plateRect)

            // Bottom colophon tide ruler line + cinnabar chop mark
            let rulerY = plateRect.maxY + (size.height - plateRect.maxY) * 0.52
            let chopSide = max(10.0, min(size.width, size.height) * 0.062)
            let chopCenter = CGPoint(x: plateRect.maxX - chopSide * 0.55, y: rulerY)

            let rulerEnd = chopCenter.x - chopSide * 0.95
            if rulerEnd > plateRect.minX + 16 {
                TidestoneCoreGraphicsRenderer.setStroke(cg, hex: pal.borderLineHex, alpha: 0.85)
                cg.setLineWidth(max(1.0, size.width * 0.004))
                cg.move(to: CGPoint(x: plateRect.minX, y: rulerY))
                cg.addLine(to: CGPoint(x: rulerEnd, y: rulerY))
                cg.strokePath()

                let markerX = plateRect.minX + CGFloat(max(0.0, min(1.0, ebbProgress))) * (rulerEnd - plateRect.minX)
                TidestoneCoreGraphicsRenderer.setFill(cg, hex: accentHex)
                let dotR = max(2.2, size.width * 0.014)
                cg.fillEllipse(in: CGRect(x: markerX - dotR, y: rulerY - dotR, width: dotR * 2, height: dotR * 2))
            }

            // Cinnabar artist chop square
            cg.saveGState()
            cg.translateBy(x: chopCenter.x, y: chopCenter.y)
            cg.rotate(by: -4.0 * .pi / 180.0)
            let chopBox = CGRect(x: -chopSide * 0.5, y: -chopSide * 0.5, width: chopSide, height: chopSide)
            TidestoneCoreGraphicsRenderer.setFill(cg, hex: pal.chopRustHex)
            cg.fill(chopBox)
            cg.restoreGState()
        }
    }

    nonisolated private static func sideIsCompact(_ size: CGSize) -> Bool {
        min(size.width, size.height) < 180.0
    }
    #endif
}
