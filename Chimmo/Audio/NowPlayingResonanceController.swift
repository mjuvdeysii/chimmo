import Foundation
#if os(iOS)
import MediaPlayer
import UIKit
#endif

/// Offline lock-screen & Control Center media transport controller.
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
        isNight: Bool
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

        let key = "\(accentHex)-\(isNight)"
        if key != cachedArtworkKey || cachedArtwork == nil {
            cachedArtworkKey = key
            cachedArtwork = MPMediaItemArtwork(boundsSize: CGSize(width: 240, height: 240)) { size in
                let side = max(64.0, min(512.0, min(size.width, size.height)))
                return Self.renderLockscreenArtwork(
                    size: CGSize(width: side, height: side),
                    accentHex: accentHex,
                    isNight: isNight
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
    nonisolated private static func renderLockscreenArtwork(
        size: CGSize,
        accentHex: UInt32,
        isNight: Bool
    ) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            let rect = CGRect(origin: .zero, size: size)
            let bgColor = isNight
                ? UIColor(red: 8 / 255.0, green: 11 / 255.0, blue: 18 / 255.0, alpha: 1.0)
                : UIColor(red: 245 / 255.0, green: 247 / 255.0, blue: 250 / 255.0, alpha: 1.0)
            let dishColor = isNight
                ? UIColor(red: 18 / 255.0, green: 24 / 255.0, blue: 38 / 255.0, alpha: 1.0)
                : UIColor(red: 236 / 255.0, green: 239 / 255.0, blue: 246 / 255.0, alpha: 1.0)
            let grooveInk = isNight
                ? UIColor(red: 241 / 255.0, green: 245 / 255.0, blue: 249 / 255.0, alpha: 0.16)
                : UIColor(red: 15 / 255.0, green: 23 / 255.0, blue: 42 / 255.0, alpha: 0.12)
            bgColor.setFill()
            ctx.fill(rect)

            let r = CGFloat((accentHex >> 16) & 0xFF) / 255.0
            let g = CGFloat((accentHex >> 8) & 0xFF) / 255.0
            let b = CGFloat(accentHex & 0xFF) / 255.0
            let accent = UIColor(red: r, green: g, blue: b, alpha: 1.0)

            let center = CGPoint(x: rect.midX, y: rect.midY)
            let minSide = min(size.width, size.height)

            // Recessed porcelain acoustic resonance chamber (matching Direction B icon)
            let dishR = minSide * 0.37
            dishColor.setFill()
            UIBezierPath(ovalIn: CGRect(x: center.x - dishR, y: center.y - dishR, width: dishR * 2, height: dishR * 2)).fill()

            // Precision concentric standing-wave grooves
            for idx in 0..<5 {
                let rad = minSide * (0.14 + CGFloat(idx) * 0.052)
                let ring = UIBezierPath(ovalIn: CGRect(x: center.x - rad, y: center.y - rad, width: rad * 2, height: rad * 2))
                (idx == 0 ? accent.withAlphaComponent(0.45) : grooveInk).setStroke()
                ring.lineWidth = max(1.2, minSide * (idx == 0 ? 0.012 : 0.007))
                ring.stroke()
            }

            // 12 radial calibration ticks around the porcelain dial perimeter
            let tickOuter = minSide * 0.445
            let tickInner = minSide * 0.405
            cg.setStrokeColor(grooveInk.cgColor)
            cg.setLineWidth(max(1.2, minSide * 0.008))
            cg.setLineCap(.round)
            for i in 0..<12 {
                let angle = CGFloat(i) * (CGFloat.pi * 2.0 / 12.0) - CGFloat.pi * 0.5
                cg.move(to: CGPoint(x: center.x + cos(angle) * tickInner, y: center.y + sin(angle) * tickInner))
                cg.addLine(to: CGPoint(x: center.x + cos(angle) * tickOuter, y: center.y + sin(angle) * tickOuter))
            }
            cg.strokePath()

            // Center glazed ceramic resonance bead
            let beadR = minSide * 0.095
            accent.setFill()
            UIBezierPath(ovalIn: CGRect(x: center.x - beadR, y: center.y - beadR, width: beadR * 2, height: beadR * 2)).fill()
            let innerBeadR = beadR * 0.58
            UIColor(red: 20 / 255.0, green: 36 / 255.0, blue: 92 / 255.0, alpha: isNight ? 0.45 : 0.65).setFill()
            UIBezierPath(ovalIn: CGRect(x: center.x - innerBeadR, y: center.y - innerBeadR, width: innerBeadR * 2, height: innerBeadR * 2)).fill()
        }
    }
    #endif
}
