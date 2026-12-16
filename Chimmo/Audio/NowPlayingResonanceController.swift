import Foundation
#if os(iOS)
import MediaPlayer
import UIKit
#endif

/// Offline Lock-Screen & Control Center media transport controller:
/// Benchmarked to Endel x Apple Music Classical — renders razor-sharp 1024x1024 full-bleed
/// Mint-Celadon prairie skylight artwork (zero mat frame, zero red square chop), interactive Lock Screen
/// scrubber seeking (`changePlaybackPositionCommand`), and non-redundant single-brand editorial metadata.
@MainActor
public final class NowPlayingResonanceController {
    private let enabled: Bool
    private var playTargetToken: Any?
    private var pauseTargetToken: Any?
    private var toggleTargetToken: Any?
    private var stopTargetToken: Any?
    private var nextTargetToken: Any?
    private var prevTargetToken: Any?
    private var seekTargetToken: Any?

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
            struct TokenCleanupPayload: @unchecked Sendable {
                let play: Any?
                let pause: Any?
                let toggle: Any?
                let stop: Any?
                let next: Any?
                let prev: Any?
                let seek: Any?
            }
            let payload = TokenCleanupPayload(
                play: playTargetToken,
                pause: pauseTargetToken,
                toggle: toggleTargetToken,
                stop: stopTargetToken,
                next: nextTargetToken,
                prev: prevTargetToken,
                seek: seekTargetToken
            )
            DispatchQueue.main.async {
                let center = MPRemoteCommandCenter.shared()
                if let t = payload.play { center.playCommand.removeTarget(t) }
                if let t = payload.pause { center.pauseCommand.removeTarget(t) }
                if let t = payload.toggle { center.togglePlayPauseCommand.removeTarget(t) }
                if let t = payload.stop { center.stopCommand.removeTarget(t) }
                if let t = payload.next { center.nextTrackCommand.removeTarget(t) }
                if let t = payload.prev { center.previousTrackCommand.removeTarget(t) }
                if let t = payload.seek { center.changePlaybackPositionCommand.removeTarget(t) }
            }
        }
        #endif
    }

    public func bindCommands(
        onPlay: @escaping @MainActor () -> Void,
        onPause: @escaping @MainActor () -> Void,
        onToggle: @escaping @MainActor () -> Void,
        onNextBand: (@MainActor () -> Void)? = nil,
        onPreviousBand: (@MainActor () -> Void)? = nil,
        onSeek: (@MainActor (Double) -> Void)? = nil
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
        center.changePlaybackPositionCommand.isEnabled = (onSeek != nil)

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
        if let onSeek {
            seekTargetToken = center.changePlaybackPositionCommand.addTarget { event in
                guard let posEvent = event as? MPChangePlaybackPositionCommandEvent else {
                    return .commandFailed
                }
                let targetTime = posEvent.positionTime
                guard targetTime.isFinite, targetTime >= 0 else { return .commandFailed }
                Task { @MainActor in onSeek(targetTime) }
                return .success
            }
        }
        #endif
    }

    public func updateNowPlaying(
        title: String,
        artist: String? = nil,
        bandLabel: String,
        isPlaying: Bool,
        durationSeconds: Double?,
        elapsedSeconds: Double?,
        accentHex: UInt32,
        isNight: Bool,
        ebbProgress: Double = 0.0,
        wash: TidestoneWashDescriptor = .kilnOvertone,
        canScrubPosition: Bool = false
    ) {
        guard enabled else { return }
        #if os(iOS)
        let centerCmd = MPRemoteCommandCenter.shared()
        if seekTargetToken != nil {
            centerCmd.changePlaybackPositionCommand.isEnabled = canScrubPosition && (durationSeconds ?? 0) > 1.0
        }

        let resolvedArtist = artist ?? String(localized: "brand_full_title", defaultValue: "野序 · Fieldscore")
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: title,
            MPMediaItemPropertyArtist: resolvedArtist,
            MPMediaItemPropertyAlbumTitle: bandLabel,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: 1.0,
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
        let bucket = Int((clampedEbb * 12.0).rounded())
        let key = "v41-\(accentHex)-\(isNight)-\(stage.rawValue)-\(bucket)-\(wash.rawValue)"
        if key != cachedArtworkKey || cachedArtwork == nil {
            cachedArtworkKey = key
            cachedArtwork = MPMediaItemArtwork(boundsSize: CGSize(width: 1024, height: 1024)) { size in
                let requested = max(size.width, size.height)
                let side = max(128.0, min(1024.0, requested.isFinite && requested > 0 ? requested : 1024.0))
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
        if let t = seekTargetToken { center.changePlaybackPositionCommand.removeTarget(t) }
        center.playCommand.isEnabled = false
        center.pauseCommand.isEnabled = false
        center.togglePlayPauseCommand.isEnabled = false
        center.stopCommand.isEnabled = false
        center.nextTrackCommand.isEnabled = false
        center.previousTrackCommand.isEnabled = false
        center.changePlaybackPositionCommand.isEnabled = false
        playTargetToken = nil
        pauseTargetToken = nil
        toggleTargetToken = nil
        stopTargetToken = nil
        nextTargetToken = nil
        prevTargetToken = nil
        seekTargetToken = nil
        #endif
    }

    #if os(iOS)
    /// Renders full-bleed edge-to-edge Retina Mint-Celadon prairie skylight artwork for iOS Lock Screen & Control Center.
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
        let clampedEbb = ebbProgress.isFinite ? max(0.0, min(1.0, ebbProgress)) : 0.48
        return renderer.image { ctx in
            let cg = ctx.cgContext
            let rect = CGRect(origin: .zero, size: size)

            let pxW = max(64, Int(size.width.rounded()))
            let pxH = max(64, Int(size.height.rounded()))
            if let metalArt = MeadowMetalOffscreenRenderer.renderPlateUIImage(
                pixelWidth: pxW,
                pixelHeight: pxH,
                ebbProgress: clampedEbb,
                isNight: isNight,
                phaseTime: 1.65 + clampedEbb * 2.1,
                wash: wash,
                isPlaying: true,
                compactDetail: sideIsCompact(size),
                audioEnergy: 0.25,
                fullBleedSquare: true
            ) {
                metalArt.draw(in: rect)
            } else {
                TidestoneCoreGraphicsRenderer.drawPlate(
                    in: cg,
                    rect: rect,
                    ebbProgress: clampedEbb,
                    isNight: isNight,
                    phaseTime: 1.35 + clampedEbb * 2.1,
                    wash: wash,
                    isPlaying: true,
                    compactDetail: sideIsCompact(size),
                    fullBleedSquare: true
                )
            }

            // Whisper-subtle porcelain inner glaze sheen border so iOS Lock Screen rounding feels like glazed celadon
            let inset = rect.insetBy(dx: 0.75, dy: 0.75)
            TidestoneCoreGraphicsRenderer.setStroke(cg, hex: isNight ? 0x7AD4C2 : 0xFAFDFB, alpha: isNight ? 0.14 : 0.30)
            cg.setLineWidth(max(1.0, min(size.width, size.height) * 0.0022))
            cg.stroke(inset)
        }
    }

    nonisolated private static func sideIsCompact(_ size: CGSize) -> Bool {
        min(size.width, size.height) < 180.0
    }
    #endif
}
