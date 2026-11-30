import AppKit
import CoreImage
import ImageIO
import PDFKit
import UniformTypeIdentifiers

/// Print wear: an exported PDF made to look like a worn letterpress page.
/// Each page is drawn in gray at 288 dpi; the ink spreads and softens,
/// its edges wobble, it lies unevenly with specks where it missed, and the
/// paper takes a faint tint and grain. `strength` scales every part: 0.5
/// is a lightly worn page, 1 a heavily worn one.
///
/// The pages come out as pictures, so a worn PDF has no text to select or
/// search and no links, and is far larger than the clean one.
enum PrintWear {
    static let strengthRange: ClosedRange<Double> = 0...1

    /// Pixels to a point: 288 dpi.
    private static let scale: CGFloat = 4

    /// Rewrites the PDF at `url` in place, worn. Returns false, leaving
    /// the file as it was, when it cannot be read or written.
    @discardableResult
    static func apply(to url: URL, strength: Double) -> Bool {
        let k = min(max(strength, strengthRange.lowerBound), strengthRange.upperBound)
        guard k > 0, let input = PDFDocument(url: url), input.pageCount > 0,
              let first = input.page(at: 0) else { return false }
        let worn = url.deletingLastPathComponent().appendingPathComponent("worn-\(UUID().uuidString).pdf")
        var box = CGRect(origin: .zero, size: first.bounds(for: .mediaBox).size)
        guard let pdf = CGContext(worn as CFURL, mediaBox: &box, nil) else { return false }
        let context = CIContext(options: [.workingColorSpace: NSNull()])
        // A fixed seed: the same document wears the same way every time.
        var random = Random(state: 0x9E37_79B9_7F4A_7C15)
        for index in 0..<input.pageCount {
            guard let page = input.page(at: index),
                  let image = wornPage(page, index: index, strength: k, context: context, random: &random) else {
                pdf.closePDF()
                try? FileManager.default.removeItem(at: worn)
                return false
            }
            var pageBox = CGRect(origin: .zero, size: page.bounds(for: .mediaBox).size)
            pdf.beginPage(mediaBox: &pageBox)
            pdf.draw(image, in: pageBox)
            pdf.endPage()
        }
        pdf.closePDF()
        do {
            _ = try FileManager.default.replaceItemAt(url, withItemAt: worn)
            return true
        } catch {
            try? FileManager.default.removeItem(at: worn)
            return false
        }
    }

    private struct Random {
        var state: UInt64
        mutating func next() -> Double {
            state ^= state << 13
            state ^= state >> 7
            state ^= state << 17
            return Double(state % 1_000_000) / 1_000_000
        }
    }

    private static func smooth(_ edge0: Double, _ edge1: Double, _ x: Double) -> Double {
        let t = min(max((x - edge0) / (edge1 - edge0), 0), 1)
        return t * t * (3 - 2 * t)
    }

    /// Soft noise over the page: random values on a grid of `cell` pixels,
    /// blended between.
    private struct Field {
        let cell: Int
        let columns: Int
        let grid: [Double]

        init(cell: Int, width: Int, height: Int, random: inout Random) {
            self.cell = cell
            columns = width / cell + 2
            let rows = height / cell + 2
            var grid = [Double](repeating: 0, count: columns * rows)
            for index in grid.indices { grid[index] = random.next() }
            self.grid = grid
        }

        func value(_ x: Int, _ y: Int) -> Double {
            let fx = Double(x) / Double(cell), fy = Double(y) / Double(cell)
            let x0 = Int(fx), y0 = Int(fy), tx = fx - Double(x0), ty = fy - Double(y0)
            let a = grid[y0 * columns + x0], b = grid[y0 * columns + x0 + 1]
            let c = grid[(y0 + 1) * columns + x0], d = grid[(y0 + 1) * columns + x0 + 1]
            return (a * (1 - tx) + b * tx) * (1 - ty) + (c * (1 - tx) + d * tx) * ty
        }
    }

    private static func wornPage(
        _ page: PDFPage, index: Int, strength k: Double, context: CIContext, random: inout Random
    ) -> CGImage? {
        let gray = CGColorSpaceCreateDeviceGray()
        let size = page.bounds(for: .mediaBox).size
        let width = Int(size.width * scale), height = Int(size.height * scale)
        // The page in gray on white.
        guard width > 0, height > 0, let drawing = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width, space: gray, bitmapInfo: 0
        ) else { return nil }
        drawing.setFillColor(gray: 1, alpha: 1)
        drawing.fill(CGRect(x: 0, y: 0, width: width, height: height))
        drawing.scaleBy(x: scale, y: scale)
        page.draw(with: .mediaBox, to: drawing)
        guard let drawn = drawing.makeImage() else { return nil }
        var image = CIImage(cgImage: drawn)
        let extent = image.extent
        // Ink spread: the dark grows a little and its edges soften.
        image = image.applyingFilter("CIMorphologyMinimum", parameters: ["inputRadius": 0.9 * k])
        image = image.clampedToExtent()
            .applyingFilter("CIGaussianBlur", parameters: ["inputRadius": max(1.3 * k, 0.3)]).cropped(to: extent)
        // The edges wobble: displaced by soft noise, different on each page.
        if let noise = CIFilter(name: "CIRandomGenerator")?.outputImage {
            let soft = noise.transformed(by: CGAffineTransform(translationX: CGFloat(index * 977), y: 0))
                .applyingFilter("CIGaussianBlur", parameters: ["inputRadius": 2.2]).cropped(to: extent)
            image = image.clampedToExtent().applyingFilter("CIDisplacementDistortion", parameters: [
                "inputDisplacementImage": soft, "inputScale": 9.0 * k,
            ]).cropped(to: extent)
        }
        var buffer = [UInt8](repeating: 255, count: width * height)
        context.render(image, toBitmap: &buffer, rowBytes: width, bounds: extent, format: .L8, colorSpace: gray)
        // Uneven inking at two scales, a ragged edge, specks, paper grain.
        let small = Field(cell: 18, width: width, height: height, random: &random)
        let large = Field(cell: 220, width: width, height: height, random: &random)
        var out = [UInt8](repeating: 255, count: width * height)
        for y in 0..<height {
            for x in 0..<width {
                let value = Double(buffer[y * width + x]) / 255
                let ragged = value + (random.next() - 0.5) * 0.32 * k
                var ink = smooth(0.66, 0.40, ragged)
                ink *= 1 - k * (0.26 - 0.16 * small.value(x, y) - 0.10 * large.value(x, y))
                // Specks where the ink missed.
                if ink > 0.2, random.next() < 0.012 * k { ink *= 0.55 }
                let paper = 1 - k * (0.015 + random.next() * 0.035)
                let shade = paper * (1 - ink) + 0.07 * ink
                out[y * width + x] = UInt8(max(0, min(255, shade * 255)))
            }
        }
        guard let provider = CGDataProvider(data: Data(out) as CFData), let raw = CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: width, space: gray,
            bitmapInfo: CGBitmapInfo(rawValue: 0), provider: provider, decode: nil, shouldInterpolate: true,
            intent: .defaultIntent
        ) else { return nil }
        // As a JPEG, which the PDF embeds as it is: a tenth of the size.
        let jpeg = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(jpeg, UTType.jpeg.identifier as CFString, 1, nil) else { return raw }
        CGImageDestinationAddImage(destination, raw, [kCGImageDestinationLossyCompressionQuality: 0.82] as CFDictionary)
        guard CGImageDestinationFinalize(destination), let source = CGImageSourceCreateWithData(jpeg, nil),
              let encoded = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return raw }
        return encoded
    }
}
