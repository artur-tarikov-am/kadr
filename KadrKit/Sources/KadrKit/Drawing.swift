import CoreGraphics

extension CGContext {
    static func opaqueBitmap(width: Int, height: Int) -> CGContext {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                  data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
              )
        else { preconditionFailure("No bitmap of \(width)×\(height)") }
        return context
    }

    var picture: CGImage {
        guard let image = makeImage() else { preconditionFailure("No picture of \(width)×\(height)") }
        return image
    }

    /// `draw(_:in:)` turns pictures upside down in a context that counts from the top.
    func drawUpright(_ image: CGImage, size: CGSize) {
        saveGState()
        translateBy(x: 0, y: size.height)
        scaleBy(x: 1, y: -1)
        draw(image, in: CGRect(origin: .zero, size: size))
        restoreGState()
    }
}

extension CGPath {
    static func arrow(from tail: CGPoint, to tip: CGPoint) -> CGPath {
        let length = hypot(tip.x - tail.x, tip.y - tail.y)
        let head = min(24, length * 0.55)
        let neck = length - head * 0.82
        let outline = [
            CGPoint(x: 0, y: -head * 0.05),
            CGPoint(x: neck, y: -head * 0.14),
            CGPoint(x: length - head, y: -head * 0.46),
            CGPoint(x: length, y: 0),
            CGPoint(x: length - head, y: head * 0.46),
            CGPoint(x: neck, y: head * 0.14),
            CGPoint(x: 0, y: head * 0.05),
        ]
        let path = CGMutablePath()
        path.addLines(
            between: outline,
            transform: CGAffineTransform(translationX: tail.x, y: tail.y)
                .rotated(by: atan2(tip.y - tail.y, tip.x - tail.x))
        )
        path.closeSubpath()
        return path
    }
}

extension CGImage {
    /// Coarse blocks, each taken from a random neighbour. An even mosaic keeps big letters readable,
    /// and small ones can be guessed by pixelating the same font.
    func scrambledMosaic(blockSide: CGFloat) -> CGImage {
        let columns = max(1, Int((CGFloat(width) / blockSide).rounded()))
        let rows = max(1, Int((CGFloat(height) / blockSide).rounded()))
        let context = CGContext.opaqueBitmap(width: columns, height: rows)
        context.interpolationQuality = .high
        context.draw(self, in: CGRect(x: 0, y: 0, width: columns, height: rows))
        guard let blocks = context.data?.assumingMemoryBound(to: UInt32.self) else {
            preconditionFailure("No blocks in a bitmap of \(columns)×\(rows)")
        }
        let stride = context.bytesPerRow / MemoryLayout<UInt32>.stride
        let original = Array(UnsafeBufferPointer(start: blocks, count: stride * rows))
        for row in 0..<rows {
            for column in 0..<columns {
                let sourceRow = min(max(row + .random(in: -1...1), 0), rows - 1)
                let sourceColumn = min(max(column + .random(in: -2...2), 0), columns - 1)
                blocks[row * stride + column] = original[sourceRow * stride + sourceColumn]
            }
        }
        return context.picture
    }
}
