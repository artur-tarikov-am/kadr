import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Writes an animation to a file frame by frame, so a long one takes no more memory than a short one.
/// Of each frame only the part that has changed gets into the file.
public final class GIFWriter {
    private struct Frame {
        let picture: CompressedPicture
        let area: CGRect
        let start: TimeInterval
    }

    private let file: FileHandle
    private var shown: CGContext
    private var incoming: CGContext
    private var last: Frame?

    public init(_ file: URL, width: Int, height: Int) throws {
        try Data().write(to: file)
        self.file = try FileHandle(forWritingTo: file)
        shown = .opaqueBitmap(width: width, height: height)
        incoming = .opaqueBitmap(width: width, height: height)

        var beginning = Data("GIF89a".utf8)
        beginning.append(shorts: width, height)
        let noSharedColors: UInt8 = 0, background: UInt8 = 0, squarePixels: UInt8 = 0
        beginning.append(contentsOf: [noSharedColors, background, squarePixels])
        let repeatForever = Data([Mark.note, 0xFF, 11]) + Data("NETSCAPE2.0".utf8) + Data([3, 1, 0, 0, 0])
        try self.file.write(contentsOf: beginning + repeatForever)
    }

    public var isEmpty: Bool { last == nil }

    public func add(_ image: CGImage, at time: TimeInterval) throws {
        let whole = CGRect(x: 0, y: 0, width: incoming.width, height: incoming.height)
        incoming.draw(image, in: whole)
        guard let changed = isEmpty ? whole : incoming.difference(from: shown) else { return }
        try writeLast(until: time)
        last = Frame(picture: CompressedPicture(incoming.picture, area: changed), area: changed, start: time)
        swap(&shown, &incoming)
    }

    public func finish(at time: TimeInterval) throws {
        try writeLast(until: time)
        try file.write(contentsOf: [Mark.end])
        try file.close()
    }

    /// How long a frame stays is written before its pixels, so each one waits here for the next.
    private func writeLast(until end: TimeInterval) throws {
        guard let last else { return }
        let duration = hundredths(end) - hundredths(last.start)
        let shortestBrowsersKeep = 2
        let drawOverPrevious: UInt8 = 0x04, noTransparentColor: UInt8 = 0
        var frame = Data([Mark.note, 0xF9, 4, drawOverPrevious])
        frame.append(shorts: min(max(duration, shortestBrowsersKeep), Int(UInt16.max)))
        frame.append(contentsOf: [noTransparentColor, 0, Mark.picture])
        frame.append(shorts: Int(last.area.minX), Int(last.area.minY), Int(last.area.width), Int(last.area.height))
        frame.append(last.picture.layout)
        frame.append(last.picture.colors)
        frame.append(last.picture.pixels)
        try file.write(contentsOf: frame)
    }

    private func hundredths(_ time: TimeInterval) -> Int {
        Int((time * 100).rounded())
    }
}

private enum Mark {
    static let note: UInt8 = 0x21
    static let picture: UInt8 = 0x2C
    static let end: UInt8 = 0x3B
}

/// The bits that tell how the colors and the pixels of a picture are stored.
private struct Layout {
    static let colorsFollow: UInt8 = 0x80
    static let interlaced: UInt8 = 0x40
    static let colorCount: UInt8 = 0x07

    let bits: UInt8

    var colorBytes: Int { bits & Self.colorsFollow == 0 ? 0 : 3 << (Int(bits & Self.colorCount) + 1) }
}

/// The colors and the pixels of a still GIF made by the system, ready to become a frame of an animation.
private struct CompressedPicture {
    let layout: UInt8
    let colors: Data
    let pixels: Data

    init(_ image: CGImage, area: CGRect) {
        let data = NSMutableData()
        guard let part = image.cropping(to: area),
              let destination = CGImageDestinationCreateWithData(data, UTType.gif.identifier as CFString, 1, nil)
        else { preconditionFailure("No GIF encoder") }
        CGImageDestinationAddImage(destination, part, nil)
        CGImageDestinationFinalize(destination)
        self.init(still: data as Data)
    }

    /// The system puts the colors of a still GIF at its beginning, where an animation can have only one set for all frames.
    private init(still gif: Data) {
        let headerLength = 13, pictureHeaderLength = 10
        let shared = Layout(bits: gif[headerLength - 3])
        var position = headerLength + shared.colorBytes
        while gif[position] == Mark.note { position = Self.endOfBlocks(in: gif, from: position + 2) }
        let own = Layout(bits: gif[position + pictureHeaderLength - 1])
        position += pictureHeaderLength

        let used = own.colorBytes == 0 ? shared : own
        let colorsStart = own.colorBytes == 0 ? headerLength : position
        layout = Layout.colorsFollow | own.bits & Layout.interlaced | used.bits & Layout.colorCount
        colors = gif[colorsStart..<colorsStart + used.colorBytes]
        position += own.colorBytes
        pixels = gif[position..<Self.endOfBlocks(in: gif, from: position + 1)]
    }

    private static func endOfBlocks(in gif: Data, from start: Int) -> Int {
        var position = start
        while gif[position] != 0 { position += Int(gif[position]) + 1 }
        return position + 1
    }
}

private extension Data {
    mutating func append(shorts numbers: Int...) {
        for number in numbers {
            append(UInt8(number & 0xFF))
            append(UInt8(number >> 8))
        }
    }
}

private extension CGContext {
    /// The smallest area with every pixel that differs from the other bitmap of the same size.
    func difference(from other: CGContext) -> CGRect? {
        guard let pixels = data?.assumingMemoryBound(to: UInt32.self),
              let others = other.data?.assumingMemoryBound(to: UInt32.self)
        else { preconditionFailure("No pixels in a bitmap of \(width)×\(height)") }
        let stride = bytesPerRow / MemoryLayout<UInt32>.stride
        var left = width, right = 0, top = height, bottom = 0
        for y in 0..<height {
            let row = pixels + y * stride, otherRow = others + y * stride
            guard memcmp(row, otherRow, width * MemoryLayout<UInt32>.stride) != 0 else { continue }
            top = min(top, y)
            bottom = y + 1
            var first = 0, last = width - 1
            while row[first] == otherRow[first] { first += 1 }
            while row[last] == otherRow[last] { last -= 1 }
            left = min(left, first)
            right = max(right, last + 1)
        }
        return bottom == 0 ? nil : CGRect(x: left, y: top, width: right - left, height: bottom - top)
    }
}
