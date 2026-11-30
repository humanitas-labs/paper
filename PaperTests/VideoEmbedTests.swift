import AppKit
import AVFoundation
import Testing
@testable import Paper

/// Videos in a note (.plan/library-media.md, part C): `![](clip.mp4)` alone
/// on a line reserves a band the size of the video, as an image does, and
/// draws a frame from it; a dropped video already beside the note is
/// linked where it is.
@MainActor
@Suite(.serialized)
struct VideoEmbedTests {
    private let folder: URL = {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("paper-video-tests-\(UUID().uuidString)", isDirectory: true)
        try! FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }()

    private var documentURL: URL { folder.appendingPathComponent("doc.md") }

    /// A short silent video of solid frames, made here so the tests carry
    /// no media of their own.
    private func writeVideo(_ name: String, width: Int, height: Int, frames: Int = 30) async throws -> URL {
        let url = folder.appendingPathComponent(name)
        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: width, AVVideoHeightKey: height,
        ])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: width, kCVPixelBufferHeightKey as String: height,
        ])
        writer.add(input)
        writer.startWriting()
        writer.startSession(atSourceTime: .zero)
        for index in 0..<frames {
            while !input.isReadyForMoreMediaData { try await Task.sleep(for: .milliseconds(5)) }
            var buffer: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil, try #require(adaptor.pixelBufferPool), &buffer)
            let pixels = try #require(buffer)
            CVPixelBufferLockBaseAddress(pixels, [])
            memset(CVPixelBufferGetBaseAddress(pixels), 0x80, CVPixelBufferGetDataSize(pixels))
            CVPixelBufferUnlockBaseAddress(pixels, [])
            adaptor.append(pixels, withPresentationTime: CMTime(value: CMTimeValue(index), timescale: 30))
        }
        input.markAsFinished()
        await writer.finishWriting()
        #expect(writer.status == .completed)
        return url
    }

    private func styledView(_ text: String) -> PaperTextView {
        let textView = PaperTextView()
        textView.frame = NSRect(x: 0, y: 0, width: 800, height: 600)
        textView.documentURL = documentURL
        textView.string = text
        textView.syntaxStyler.apply(to: textView)
        return textView
    }

    @Test
    func videosAreToldFromImagesByType() {
        #expect(VideoFile.isVideo(URL(fileURLWithPath: "/tmp/a.mp4")))
        #expect(VideoFile.isVideo(URL(fileURLWithPath: "/tmp/a.MOV")))
        #expect(VideoFile.isVideo(URL(fileURLWithPath: "/tmp/a.m4v")))
        #expect(!VideoFile.isVideo(URL(fileURLWithPath: "/tmp/a.png")))
        #expect(!VideoFile.isVideo(URL(fileURLWithPath: "/tmp/a.mp3")))
    }

    /// The band is the video's own size, and the store decodes a frame.
    @Test
    func aVideoLineReservesABandAndDecodesAFrame() async throws {
        let video = try await writeVideo("clip.mp4", width: 320, height: 180)
        ImageStore.shared.forget(video)
        let size = try #require(ImageStore.shared.dimensions(for: video)).naturalSize
        #expect(size == NSSize(width: 320, height: 180))
        let textView = styledView("Before\n\n![](clip.mp4)\n\nAfter")
        let line = (textView.string as NSString).range(of: "![](clip.mp4)")
        let style = try #require(textView.textStorage?.attribute(.paragraphStyle, at: line.location, effectiveRange: nil) as? NSParagraphStyle)
        #expect(style.paragraphSpacing == 180 + Appearance.paragraphSpacing)
        let frame = try #require(ImageStore.shared.entry(for: video))
        #expect(frame.naturalSize == NSSize(width: 320, height: 180))
        #expect(frame.image.size.width > 0)
    }

    @Test
    func tallVideosAreDrawnNoTallerThanTheCap() {
        #expect(VideoFile.drawnSize(NSSize(width: 1080, height: 1920)) == NSSize(width: 304, height: 540))
        #expect(VideoFile.drawnSize(NSSize(width: 640, height: 360)) == NSSize(width: 640, height: 360))
    }

    @Test
    func aMissingVideoStandsAsItsText() {
        let textView = styledView("![clip](gone.mp4)")
        let line = (textView.string as NSString).range(of: "![clip](gone.mp4)")
        let style = textView.textStorage?.attribute(.paragraphStyle, at: line.location, effectiveRange: nil) as? NSParagraphStyle
        #expect((style?.paragraphSpacing ?? 0) < 40)
    }

    /// A video beside the note or below it is linked where it is; one
    /// elsewhere is not, and is copied instead.
    @Test
    func aVideoInTheNotesFolderIsLinkedInPlace() {
        let note = URL(fileURLWithPath: "/tmp/notes/doc.md")
        #expect(ImagePaste.destinationInPlace(for: URL(fileURLWithPath: "/tmp/notes/clip.mp4"), beside: note) == "clip.mp4")
        #expect(ImagePaste.destinationInPlace(for: URL(fileURLWithPath: "/tmp/notes/media/my clip.mp4"), beside: note) == "media/my%20clip.mp4")
        #expect(ImagePaste.destinationInPlace(for: URL(fileURLWithPath: "/tmp/other/clip.mp4"), beside: note) == nil)
        #expect(ImagePaste.destinationInPlace(for: URL(fileURLWithPath: "/tmp/notes-2/clip.mp4"), beside: note) == nil)
    }

    /// A note with a video, drawn offscreen for review, from a real file
    /// named in `video.txt` in the probe directory.
    @Test
    func probeVideoBand() async throws {
        guard let dir = RenderProbeTests.probeDirectory,
              let path = try? String(contentsOf: dir.appendingPathComponent("video.txt"), encoding: .utf8)
        else { return }
        let video = URL(fileURLWithPath: path.trimmingCharacters(in: .whitespacesAndNewlines))
        let textView = PaperTextView()
        textView.frame = NSRect(x: 0, y: 0, width: 760, height: 900)
        textView.documentURL = folder.appendingPathComponent("note.md")
        textView.string = "# Piedra y Luz\n\nAn essay on stones, in the voice of Octavio Paz.\n\n![](\(video.path))\n\nThe style could be adapted for some of the Renaissance videos."
        textView.syntaxStyler.apply(to: textView)
        _ = ImageStore.shared.entry(for: video)
        textView.syntaxStyler.apply(to: textView)
        textView.layoutManager?.ensureLayout(for: textView.textContainer!)
        let bounds = textView.bounds
        let rep = try #require(textView.bitmapImageRepForCachingDisplay(in: bounds))
        textView.cacheDisplay(in: bounds, to: rep)
        try #require(rep.representation(using: .png, properties: [:])).write(to: dir.appendingPathComponent("note-video.png"))
    }

    /// A click on the band plays it in place: the player is laid over the
    /// band, and a second click pauses it.
    @Test
    func aClickPlaysTheVideoInItsBand() async throws {
        _ = try await writeVideo("play.mp4", width: 320, height: 180)
        let textView = styledView("![](play.mp4)\n\nAfter")
        let band = try #require(textView.imageBands.first)
        textView.playInline(band.url)
        let inline = try #require(textView.inlineVideo)
        #expect(inline.view.superview === textView)
        #expect(inline.view.frame == band.rect)
        textView.stopInlineVideo()
        #expect(textView.inlineVideo == nil)
    }
}
