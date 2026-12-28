import AppKit
import KadrKit
import Testing
import Vision

struct SnapshotTests {
    private let selection = CGRect(x: 40, y: 20, width: 220, height: 90)

    @Test func `an untouched area is copied pixel for pixel`() throws {
        let snapshot = Snapshot(image: page([Line("Invoice 4242", size: 72)]), scale: 2)

        let copy = try bitmap(snapshot.png(of: selection, with: []))

        #expect(copy.pixelsWide == 440 && copy.pixelsHigh == 180)
        let expected = NSBitmapImageRep(cgImage: try #require(
            snapshot.image.cropping(to: CGRect(x: 80, y: 40, width: 440, height: 180))
        ))
        #expect(pixels(copy) == pixels(expected))
    }

    @Test func `a Retina shot keeps its size on screen when pasted`() throws {
        let snapshot = Snapshot(image: page([]), scale: 2)

        #expect(try bitmap(snapshot.png(of: selection, with: [])).size == selection.size)
    }

    @Test func `a saved shot opens in the same scale`() throws {
        let file = URL.temporaryDirectory.appending(path: "kadr-\(UUID().uuidString.prefix(8)).png")
        defer { try? FileManager.default.removeItem(at: file) }
        let snapshot = Snapshot(image: page([]), scale: 2)
        try snapshot.png(of: selection, with: []).write(to: file)

        let opened = try #require(Snapshot(contentsOf: file))

        #expect(opened.scale == 2)
        #expect(opened.size == selection.size)
    }

    @Test func `an area over the edge is cut to the picture`() {
        let snapshot = Snapshot(image: page([]), scale: 2)

        #expect(snapshot.aligned(CGRect(x: 500.2, y: -30, width: 300, height: 60)) == CGRect(x: 500, y: 0, width: 100, height: 30))
        #expect(snapshot.aligned(CGRect(x: 700, y: 0, width: 50, height: 50)).isEmpty)
    }

    @Test func `only a large picture is made smaller`() {
        let image = page([])

        #expect(image.fitted(longSide: 2000) === image)
        let small = image.fitted(longSide: 300)
        #expect(small.width == 300 && small.height == 160)
    }

    @Test func `marks land where they were drawn`() throws {
        let snapshot = Snapshot(image: page([]), scale: 2)
        let arrow = Annotation.arrow(from: CGPoint(x: 60, y: 40), to: CGPoint(x: 160, y: 40), .blue)

        let copy = try bitmap(snapshot.png(of: selection, with: [arrow]))

        #expect(isBlue(copy, at: CGPoint(x: 150 - 40, y: 40 - 20)))
        #expect(!isBlue(copy, at: CGPoint(x: 150 - 40, y: 70 - 20)))
    }

    @Test func `censored text cannot be read in any size`() throws {
        let sizes: [CGFloat] = [11, 13, 24, 40, 72]
        let snapshot = Snapshot(image: page(sizes.map { Line("4242 7915", size: $0) }), scale: 2)
        let everything = CGRect(origin: .zero, size: snapshot.size)

        #expect(try numbers(in: snapshot.png(of: everything, with: [])) == Array(repeating: "42427915", count: sizes.count))
        let censored = try numbers(in: snapshot.png(of: everything, with: [.censor(everything)])).joined()
        #expect(!censored.contains("4242") && !censored.contains("7915"))
    }

    private struct Line {
        let text: String
        let font: NSFont

        init(_ text: String, size: CGFloat) {
            self.text = text
            font = .systemFont(ofSize: size)
        }
    }

    private func page(_ lines: [Line]) -> CGImage {
        let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: 1200, pixelsHigh: 640, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        )!.retagging(with: .sRGB)!
        bitmap.size = NSSize(width: 600, height: 320)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        NSColor.white.setFill()
        NSRect(origin: .zero, size: bitmap.size).fill()
        var y: CGFloat = 12
        for line in lines {
            line.text.draw(at: NSPoint(x: 50, y: y), withAttributes: [.font: line.font])
            y += line.font.pointSize * 1.2 + 18
        }
        NSGraphicsContext.restoreGraphicsState()
        return bitmap.cgImage!
    }

    private func bitmap(_ png: Data) throws -> NSBitmapImageRep {
        try #require(NSBitmapImageRep(data: png))
    }

    private func pixels(_ bitmap: NSBitmapImageRep) -> [NSColor?] {
        (0..<bitmap.pixelsHigh).flatMap { y in
            stride(from: 0, to: bitmap.pixelsWide, by: 3).map { x in bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) }
        }
    }

    private func isBlue(_ bitmap: NSBitmapImageRep, at point: CGPoint) -> Bool {
        guard let color = bitmap.colorAt(x: Int(point.x * 2), y: Int(point.y * 2)) else { return false }
        return color.blueComponent > 0.9 && color.redComponent < 0.2
    }

    private func numbers(in png: Data) throws -> [String] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        try VNImageRequestHandler(data: png).perform([request])
        return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string.filter(\.isNumber) }
    }
}
