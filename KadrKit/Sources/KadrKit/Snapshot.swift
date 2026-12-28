import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// A display or a window at the moment of the shot. Coordinates are in points from its top left corner.
public final class Snapshot {
    public let image: CGImage
    public let scale: CGFloat
    public let size: CGSize
    private lazy var mosaic = image.scrambledMosaic(blockSide: 12 * scale)

    public init(image: CGImage, scale: CGFloat) {
        self.image = image
        self.scale = scale
        size = CGSize(width: CGFloat(image.width) / scale, height: CGFloat(image.height) / scale)
    }

    public convenience init?(contentsOf file: URL) {
        guard let source = CGImageSourceCreateWithURL(file as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { return nil }
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let dpi = properties?[kCGImagePropertyDPIWidth] as? CGFloat ?? 72
        self.init(image: image, scale: max(1, dpi / 72))
    }

    public var bounds: CGRect { CGRect(origin: .zero, size: size) }

    /// The nearest area with whole pixels at the edges.
    public func aligned(_ area: CGRect) -> CGRect {
        let left = (area.minX * scale).rounded(), right = (area.maxX * scale).rounded()
        let top = (area.minY * scale).rounded(), bottom = (area.maxY * scale).rounded()
        return CGRect(x: left / scale, y: top / scale, width: (right - left) / scale, height: (bottom - top) / scale)
            .intersection(bounds)
    }

    /// The context has to count from the top left corner of the snapshot as well.
    public func draw(_ annotation: Annotation, in context: CGContext) {
        switch annotation {
        case let .arrow(tail, tip, ink):
            context.addPath(.arrow(from: tail, to: tip))
            context.setFillColor(ink.color)
            context.setStrokeColor(ink.color)
            context.setLineWidth(2)
            context.setLineJoin(.round)
            context.drawPath(using: .fillStroke)
        case let .rectangle(rect, ink):
            let radius = min(4, rect.width / 2, rect.height / 2)
            context.addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
            context.setStrokeColor(ink.color)
            context.setLineWidth(3)
            context.strokePath()
        case let .censor(rect):
            context.saveGState()
            context.clip(to: rect)
            context.interpolationQuality = .none
            context.drawUpright(mosaic, size: size)
            context.restoreGState()
        }
    }

    public func png(of area: CGRect, with annotations: [Annotation]) -> Data {
        let area = aligned(area)
        let context = CGContext.opaqueBitmap(
            width: Int((area.width * scale).rounded()),
            height: Int((area.height * scale).rounded())
        )
        context.translateBy(x: 0, y: CGFloat(context.height))
        context.scaleBy(x: scale, y: -scale)
        context.translateBy(x: -area.minX, y: -area.minY)
        context.drawUpright(image, size: size)
        for annotation in annotations { draw(annotation, in: context) }
        return context.picture.png(dpi: 72 * scale)
    }
}

extension CGImage {
    /// The same picture, made smaller if its long side is over the limit.
    public func fitted(longSide: Int) -> CGImage {
        let ratio = min(1, CGFloat(longSide) / CGFloat(max(width, height)))
        guard ratio < 1 else { return self }
        let context = CGContext.opaqueBitmap(
            width: Int((CGFloat(width) * ratio).rounded()), height: Int((CGFloat(height) * ratio).rounded())
        )
        context.interpolationQuality = .high
        context.draw(self, in: CGRect(x: 0, y: 0, width: context.width, height: context.height))
        return context.picture
    }

    public func png(dpi: CGFloat = 72) -> Data {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else {
            preconditionFailure("No PNG encoder")
        }
        let resolution = [kCGImagePropertyDPIWidth: dpi, kCGImagePropertyDPIHeight: dpi]
        CGImageDestinationAddImage(destination, self, resolution as CFDictionary)
        CGImageDestinationFinalize(destination)
        return data as Data
    }
}
