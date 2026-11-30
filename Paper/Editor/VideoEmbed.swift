import AppKit
import AVFoundation
import AVKit
import os
import UniformTypeIdentifiers

/// A video in a note: `![](clip.mp4)` alone on its line, written as an
/// image is. The image store reads a video's size and a frame from it, so
/// the band is laid out, drawn, exported and opened in Quick Look exactly
/// as an image's; the editor adds a play mark, and a click plays the video
/// in the band itself.
enum VideoFile {
    /// Whether `url` names a movie, by its type as the system knows it.
    nonisolated static func isVideo(_ url: URL) -> Bool {
        guard let type = UTType(filenameExtension: url.pathExtension.lowercased()) else { return false }
        return type.conforms(to: .movie)
    }

    /// The tallest a video's band is drawn: a phone's upright video at the
    /// measure's width would fill more than a screen.
    nonisolated static let maximumHeight: CGFloat = 540

    /// The size a video's band is drawn at before it is fitted to the
    /// measure: its upright picture, scaled down to `maximumHeight`.
    nonisolated static func drawnSize(_ natural: NSSize) -> NSSize {
        guard natural.height > maximumHeight else { return natural }
        let scale = maximumHeight / natural.height
        return NSSize(width: (natural.width * scale).rounded(), height: maximumHeight)
    }

    /// The upright size of the video's picture, from its header. The image
    /// store asks on the main actor, while styling, so the asset's own
    /// asynchronous loading is waited on here, for at most a second.
    nonisolated static func size(_ url: URL) -> NSSize? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let asset = AVURLAsset(url: url)
        let result = Box<NSSize?>(nil)
        let done = DispatchSemaphore(value: 0)
        Task.detached {
            defer { done.signal() }
            guard let track = try? await asset.loadTracks(withMediaType: .video).first,
                  let (natural, transform) = try? await track.load(.naturalSize, .preferredTransform)
            else { return }
            let upright = CGRect(origin: .zero, size: natural).applying(transform)
            result.value = NSSize(width: abs(upright.width).rounded(), height: abs(upright.height).rounded())
        }
        guard done.wait(timeout: .now() + 1) == .success, let size = result.value, size.width > 0, size.height > 0 else { return nil }
        return drawnSize(size)
    }

    /// A frame from the video to stand for it: a second in, or a tenth of
    /// the way for a short one, past the black a video often opens on.
    /// Off the main actor, as the image store decodes.
    nonisolated static func poster(_ url: URL, maximumPixelEdge: CGFloat) -> CGImage? {
        let asset = AVURLAsset(url: url)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: maximumPixelEdge, height: maximumPixelEdge)
        let result = Box<CGImage?>(nil)
        let done = DispatchSemaphore(value: 0)
        Task.detached {
            defer { done.signal() }
            let duration = (try? await asset.load(.duration)).map(\.seconds) ?? 0
            if duration.isFinite, duration > 0 { lengths.withLock { $0[url] = duration } }
            let seconds = duration.isFinite && duration > 0 ? min(1, duration / 10) : 0
            result.value = try? await generator.image(at: CMTime(seconds: seconds, preferredTimescale: 600)).image
        }
        guard done.wait(timeout: .now() + 10) == .success else { return nil }
        return result.value
    }

    /// Each video's length in seconds, kept when its frame is read, so the
    /// band can draw it without asking the file again.
    private static let lengths = OSAllocatedUnfairLock<[URL: Double]>(initialState: [:])

    nonisolated static func length(of url: URL) -> Double? { lengths.withLock { $0[url] } }

    /// `1:05`, or `1:02:05` past the hour.
    nonisolated static func clock(_ seconds: Double) -> String {
        let total = Int(seconds.rounded())
        let hours = total / 3600, minutes = total / 60 % 60, rest = total % 60
        return hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, rest)
            : String(format: "%d:%02d", minutes, rest)
    }

    /// A value handed back from a task the caller waits on.
    private final class Box<Value>: @unchecked Sendable {
        var value: Value
        init(_ value: Value) { self.value = value }
    }
}

/// The video playing in a band: the system's player view laid over the
/// band, with its own controls, following the band as the text moves. A
/// button at its top right, or a double-click, opens the full player.
@MainActor
final class InlineVideo: NSObject {
    let url: URL
    let view: AVPlayerView
    /// Opens the video in the full player (Quick Look).
    var expand: () -> Void = {}

    init(url: URL, frame: NSRect) {
        self.url = url
        view = AVPlayerView(frame: frame)
        super.init()
        view.controlsStyle = .floating
        view.showsFullScreenToggleButton = true
        view.videoGravity = .resizeAspect
        view.wantsLayer = true
        view.layer?.cornerRadius = Appearance.imageCornerRadius
        view.layer?.masksToBounds = true
        view.player = AVPlayer(url: url)

        let side: CGFloat = 28, inset: CGFloat = 8
        let button = NSButton(
            image: NSImage(systemSymbolName: "arrow.up.left.and.arrow.down.right", accessibilityDescription: "Open in full player")!,
            target: self, action: #selector(expandPressed)
        )
        button.isBordered = false
        button.contentTintColor = .white
        button.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 12, weight: .semibold)
        button.wantsLayer = true
        button.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.5).cgColor
        button.layer?.cornerRadius = 7
        button.toolTip = "Open in full player"
        // The player view is not flipped: its top is at the greater y.
        button.frame = NSRect(x: frame.width - side - inset, y: frame.height - side - inset, width: side, height: side)
        button.autoresizingMask = [.minXMargin, .minYMargin]
        view.addSubview(button)

        let doubleClick = NSClickGestureRecognizer(target: self, action: #selector(expandPressed))
        doubleClick.numberOfClicksRequired = 2
        doubleClick.delaysPrimaryMouseButtonEvents = false
        view.addGestureRecognizer(doubleClick)
    }

    @objc private func expandPressed() { expand() }
}

extension PaperTextView {
    /// A small dark pill at the foot of a video's band, as on the library's
    /// video tiles: a play mark and the video's length. It tells a frame
    /// from a picture without covering its middle.
    func drawPlayMark(in band: NSRect, url: URL) {
        let label = VideoFile.length(of: url).map(VideoFile.clock)
        let text = label.map {
            NSAttributedString(string: $0, attributes: [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .semibold),
                .foregroundColor: NSColor.white,
            ])
        }
        let textSize = text?.size() ?? .zero
        let triangle: CGFloat = 8, gap: CGFloat = text == nil ? 0 : 5, padX: CGFloat = 9, height: CGFloat = 22
        let width = padX * 2 + triangle + gap + textSize.width
        let inset: CGFloat = 10
        guard band.width > width + inset * 2, band.height > height + inset * 2 else { return }
        // The view is flipped: the band's foot is at its greater y.
        let pill = NSRect(x: band.minX + inset, y: band.maxY - inset - height, width: width, height: height)
        NSColor.black.withAlphaComponent(0.55).setFill()
        NSBezierPath(roundedRect: pill, xRadius: height / 2, yRadius: height / 2).fill()
        let mark = NSBezierPath()
        let left = pill.minX + padX
        mark.move(to: NSPoint(x: left, y: pill.midY - triangle / 2))
        mark.line(to: NSPoint(x: left + triangle * 0.9, y: pill.midY))
        mark.line(to: NSPoint(x: left, y: pill.midY + triangle / 2))
        mark.close()
        NSColor.white.setFill()
        mark.fill()
        text?.draw(at: NSPoint(x: left + triangle + gap, y: pill.midY - textSize.height / 2))
    }

    /// Plays the video at `url` in its band, or pauses and resumes it when
    /// it is already there.
    func playInline(_ url: URL) {
        if let inlineVideo, inlineVideo.url == url, let player = inlineVideo.view.player {
            player.timeControlStatus == .playing ? player.pause() : player.play()
            return
        }
        stopInlineVideo()
        guard let band = imageBands.first(where: { $0.url == url }) else { return }
        let video = InlineVideo(url: url, frame: band.rect)
        video.expand = { [weak self] in
            self?.stopInlineVideo()
            self?.preview(url)
        }
        addSubview(video.view)
        inlineVideo = video
        video.view.player?.play()
    }

    func pauseInlineVideo() {
        inlineVideo?.view.player?.pause()
    }

    func stopInlineVideo() {
        guard let inlineVideo else { return }
        inlineVideo.view.player?.pause()
        inlineVideo.view.removeFromSuperview()
        self.inlineVideo = nil
    }

    /// Keeps the player on its band as the text reflows; once its band is
    /// scrolled out of sight, or its line is gone, the player goes and the
    /// band shows its frame again.
    func syncInlineVideo() {
        guard let inlineVideo else { return }
        // Called while drawing: a player taken away waits for the draw to end.
        let stop = { DispatchQueue.main.async { [weak self] in
            if self?.inlineVideo === inlineVideo { self?.stopInlineVideo() }
        } }
        guard window != nil,
              let layoutManager = layoutManager as? PaperLayoutManager, let container = textContainer
        else { return stop() }
        let origin = textContainerOrigin
        let visible = visibleRect.offsetBy(dx: -origin.x, dy: -origin.y)
        let glyphs = layoutManager.glyphRange(forBoundingRect: visible, in: container)
        let band = layoutManager.imageBands(forGlyphRange: glyphs, width: MarkdownSyntaxStyler.measure(of: self))
            .first { $0.url == inlineVideo.url }
        guard let band else { return stop() }
        let placed = band.rect.offsetBy(dx: origin.x, dy: origin.y)
        guard placed.intersects(visibleRect) else { return stop() }
        if inlineVideo.view.frame != placed { inlineVideo.view.frame = placed }
    }
}
