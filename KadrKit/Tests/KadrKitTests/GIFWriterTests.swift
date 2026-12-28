import CoreGraphics
import Foundation
import ImageIO
import KadrKit
import Testing

struct GIFWriterTests {
    private let red = CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)
    private let blue = CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1)

    @Test func `every frame looks as it was shown`() throws {
        let shown = [
            page([]),
            page([(CGRect(x: 10, y: 5, width: 30, height: 20), red)]),
            page([(CGRect(x: 150, y: 70, width: 50, height: 30), blue)]),
            page([(CGRect(x: 199, y: 99, width: 1, height: 1), red)]),
        ]

        let animation = try record(shown.enumerated().map { ($1, Double($0) * 0.05) }, end: 0.2)

        #expect(animation.frames.map(pixels) == shown.map(pixels))
    }

    @Test func `a frame stays until something changes`() throws {
        let still = page([]), changed = page([(CGRect(x: 10, y: 10, width: 9, height: 9), red)])

        let animation = try record([(still, 7000.00), (still, 7000.05), (changed, 7000.31), (changed, 7000.36)], end: 7001.5)

        #expect(animation.durations == [0.31, 1.19])
    }

    @Test func `no frame is so short that browsers slow it down`() throws {
        let changed = page([(CGRect(x: 10, y: 10, width: 9, height: 9), red)])

        let animation = try record([(page([]), 0), (changed, 0.004)], end: 0.5)

        #expect(animation.durations.first == 0.02)
    }

    @Test func `the animation repeats forever`() throws {
        let animation = try record([(page([]), 0), (page([(CGRect(x: 0, y: 0, width: 9, height: 9), blue)]), 0.05)], end: 0.1)

        #expect(animation.loopCount == 0)
    }

    @Test func `a small change takes little space in the file`() throws {
        let noise = noise()
        let context = canvas()
        context.draw(noise, in: CGRect(x: 0, y: 0, width: 200, height: 100))
        context.setFillColor(red)
        context.fill([CGRect(x: 40, y: 40, width: 10, height: 10)])
        let changed = try #require(context.makeImage())

        let still = try record([(noise, 0)], end: 1).bytes
        let moving = try record([(noise, 0), (changed, 0.5)], end: 1).bytes

        #expect(moving - still < still / 20)
    }

    private struct Animation {
        let bytes: Int
        let frames: [CGImage]
        let durations: [Double]
        let loopCount: Int?
    }

    private func record(_ frames: [(CGImage, TimeInterval)], end: TimeInterval) throws -> Animation {
        let file = URL.temporaryDirectory.appending(path: "kadr-\(UUID().uuidString.prefix(8)).gif")
        defer { try? FileManager.default.removeItem(at: file) }
        let writer = try GIFWriter(file, width: 200, height: 100)
        for (frame, time) in frames { try writer.add(frame, at: time) }
        try writer.finish(at: end)

        let data = try Data(contentsOf: file)
        let source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
        let indices = 0..<CGImageSourceGetCount(source)
        return Animation(
            bytes: data.count,
            frames: try indices.map { try #require(CGImageSourceCreateImageAtIndex(source, $0, nil)) },
            durations: try indices.map {
                try #require(gif(CGImageSourceCopyPropertiesAtIndex(source, $0, nil))[kCGImagePropertyGIFUnclampedDelayTime] as? Double)
            },
            loopCount: gif(CGImageSourceCopyProperties(source, nil))[kCGImagePropertyGIFLoopCount] as? Int
        )
    }

    private func gif(_ properties: CFDictionary?) -> [CFString: Any] {
        (properties as? [CFString: Any])?[kCGImagePropertyGIFDictionary] as? [CFString: Any] ?? [:]
    }

    private func page(_ shapes: [(CGRect, CGColor)]) -> CGImage {
        let context = canvas()
        context.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
        context.fill([CGRect(x: 0, y: 0, width: 200, height: 100)])
        for (rect, color) in shapes {
            context.setFillColor(color)
            context.fill([rect])
        }
        return context.makeImage()!
    }

    private func noise() -> CGImage {
        let context = canvas()
        context.data!.assumingMemoryBound(to: UInt32.self).update(from: (0..<20_000).map { _ in .random(in: 0...(.max)) }, count: 20_000)
        return context.makeImage()!
    }

    private func canvas() -> CGContext {
        CGContext(
            data: nil, width: 200, height: 100, bitsPerComponent: 8, bytesPerRow: 800,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        )!
    }

    private func pixels(_ image: CGImage) -> [UInt8] {
        let context = canvas()
        context.draw(image, in: CGRect(x: 0, y: 0, width: 200, height: 100))
        let bytes = UnsafeRawBufferPointer(start: context.data, count: 80_000)
        return stride(from: 0, to: 80_000, by: 4).flatMap { bytes[$0..<$0 + 3] }
    }
}
