import AppKit
import Carbon.HIToolbox
import KadrKit

/// The overlay of Kadr over a made-up desktop. Its panel stays off every display and never takes the keyboard.
final class Demo {
    private typealias Pull = (from: CGPoint, to: CGPoint)

    private static let size = CGSize(width: 1040, height: 624)
    private static let frameScale: CGFloat = 1.5
    private static let framesPerSecond = 25.0
    private static let windowOrigin = CGPoint(x: 70, y: 58)

    private let folder: URL
    private let holder = PenHolder()
    private lazy var desktop = draw("invoices.png", "letter.png")
    private lazy var overlay = OverlayView(
        Snapshot(image: desktop, scale: 2), safeArea: CGRect(origin: .zero, size: Self.size), holder: holder,
        perform: { [holder] in if case let .pick(tool) = $0 { holder.pen.tool = tool } }, didSelect: { _ in }
    )
    private lazy var panel = OverlayPanel(covering: NSScreen.screens[0], with: overlay)
    private lazy var frame = Self.bitmap(scale: Self.frameScale)
    private var pointer = place(430, 300)

    private let area: Pull = (place(276, 68), place(886, 452))
    private let total: Pull = (place(590, 434), place(777, 420))
    private let discount: Pull = (place(296, 355), place(866, 393))
    private let contact: Pull = (place(388, 157), place(650, 179))
    private let card: Pull = (place(388, 183), place(548, 205))

    init(folder: URL) {
        self.folder = folder
    }

    func copied() -> Data {
        desktop = draw("invoices.png")
        open()
        pull(area)
        pull(total)
        press(kVK_ANSI_2)
        pull(discount)
        press(kVK_ANSI_3)
        pull(contact)
        pull(card)
        return overlay.selection.map { overlay.snapshot.png(of: $0, with: overlay.sketch.annotations) } ?? Data()
    }

    func play() {
        open()
        move(to: Self.place(330, 120), 0.7, .arrow) { self.desktop }
        hold(desktop, 0.2, .arrow)
        hold(photograph(), 0.3)
        pull(area, 0.9, after: 0.35)
        pull(total, 0.55, after: 0.5)
        press(kVK_ANSI_2)
        pull(discount, 0.65, after: 0.55)
        press(kVK_ANSI_3)
        pull(contact, 0.45, after: 0.55)
        pull(card, 0.35, after: 0.35)
        go(to: Self.place(690, 230), 0.4)
        hold(photograph(), 1)
        hold(desktop, 0.3, .arrow)
        move(to: CGPoint(x: 292, y: 378), 0.6, .arrow) { self.desktop }
        hold(desktop, 0.2, .arrow)
        hold(draw("invoices.png", "letter-with-picture.png"), 2.2, .arrow)
    }

    /// A point of the window with the invoices.
    private static func place(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: windowOrigin.x + x, y: windowOrigin.y + y)
    }

    // MARK: Desktop

    private static func bitmap(scale: CGFloat) -> CGContext {
        let width = Int(size.width * scale), height = Int(size.height * scale)
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ) else { fatalError("No bitmap") }
        context.scaleBy(x: scale, y: scale)
        context.interpolationQuality = .high
        return context
    }

    /// Flat colors, because a GIF turns a gradient into stripes.
    private func draw(_ invoices: String, _ letter: String? = nil) -> CGImage {
        let context = Self.bitmap(scale: 2)
        let shapes: [(color: UInt32, frame: CGRect)] = [
            (0x9CC0E0, CGRect(x: -400, y: -400, width: 2000, height: 2000)),
            (0xF4CBA6, CGRect(x: 760, y: 330, width: 520, height: 520)),
            (0x7FA7CB, CGRect(x: -420, y: -900, width: 1500, height: 1060)),
            (0x6690B6, CGRect(x: 420, y: -760, width: 1300, height: 900)),
        ]
        for (color, frame) in shapes {
            context.setFillColor(CGColor(
                srgbRed: CGFloat(color >> 16 & 0xFF) / 255, green: CGFloat(color >> 8 & 0xFF) / 255,
                blue: CGFloat(color & 0xFF) / 255, alpha: 1
            ))
            context.fillEllipse(in: frame)
        }
        put(invoices, at: Self.windowOrigin, in: context)
        if let letter { put(letter, at: CGPoint(x: 22, y: 246), in: context) }
        return context.makeImage()!
    }

    private func put(_ window: String, at origin: CGPoint, in context: CGContext) {
        guard let picture = Snapshot(contentsOf: folder.appending(path: window)) else { fatalError("No \(window)") }
        let frame = CGRect(
            origin: CGPoint(x: origin.x, y: Self.size.height - origin.y - picture.size.height), size: picture.size
        )
        context.saveGState()
        context.setShadow(offset: CGSize(width: 0, height: -36), blur: 90, color: CGColor(gray: 0, alpha: 0.45))
        context.addPath(.window(frame))
        context.setFillColor(.white)
        context.fillPath()
        context.restoreGState()

        context.saveGState()
        context.addPath(.window(frame))
        context.clip()
        context.draw(picture.image, in: frame)
        context.restoreGState()

        context.addPath(.window(frame.insetBy(dx: -0.25, dy: -0.25)))
        context.setStrokeColor(CGColor(gray: 0, alpha: 0.25))
        context.setLineWidth(0.5)
        context.strokePath()
    }

    // MARK: Overlay

    private func open() {
        panel.setFrame(NSRect(origin: CGPoint(x: 0, y: -4000), size: Self.size), display: false)
        panel.orderFrontRegardless()
    }

    private func mouse(_ type: NSEvent.EventType, _ point: CGPoint) {
        guard let event = NSEvent.mouseEvent(
            with: type, location: CGPoint(x: point.x, y: Self.size.height - point.y), modifierFlags: [], timestamp: 0,
            windowNumber: panel.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
        ) else { return }
        panel.sendEvent(event)
    }

    private func press(_ key: Int) {
        guard let event = NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: panel.windowNumber,
            context: nil, characters: "", charactersIgnoringModifiers: "", isARepeat: false, keyCode: UInt16(key)
        ) else { return }
        overlay.keyDown(with: event)
    }

    private func pull(_ line: Pull) {
        mouse(.leftMouseDown, line.from)
        mouse(.leftMouseDragged, line.to)
        mouse(.leftMouseUp, line.to)
    }

    private func photograph() -> CGImage {
        RunLoop.main.run(until: .now + 0.03)
        overlay.layoutSubtreeIfNeeded()
        overlay.displayIfNeeded()
        CATransaction.flush()
        let context = Self.bitmap(scale: 2)
        context.translateBy(x: 0, y: Self.size.height)
        context.scaleBy(x: 1, y: -1)
        overlay.layer?.render(in: context)
        return context.makeImage()!
    }

    // MARK: Frames

    private func pull(_ line: Pull, _ seconds: Double, after pause: Double) {
        go(to: line.from, pause)
        mouse(.leftMouseDown, line.from)
        move(to: line.to, seconds) {
            self.mouse(.leftMouseDragged, self.pointer)
            return self.photograph()
        }
        mouse(.leftMouseUp, line.to)
    }

    private func go(to end: CGPoint, _ seconds: Double) {
        let picture = photograph()
        move(to: end, seconds) { picture }
    }

    private func move(to end: CGPoint, _ seconds: Double, _ cursor: NSCursor = .crosshair, picture: () -> CGImage) {
        let start = pointer, count = Int(seconds * Self.framesPerSecond)
        for number in 1...count {
            let time = CGFloat(number) / CGFloat(count), way = time * time * (3 - 2 * time)
            pointer = CGPoint(x: start.x + (end.x - start.x) * way, y: start.y + (end.y - start.y) * way)
            show(picture(), cursor)
        }
    }

    private func hold(_ picture: CGImage, _ seconds: Double, _ cursor: NSCursor = .crosshair) {
        for _ in 0..<Int(seconds * Self.framesPerSecond) { show(picture, cursor) }
    }

    private func show(_ picture: CGImage, _ cursor: NSCursor) {
        frame.draw(picture, in: CGRect(origin: .zero, size: Self.size))
        let size = cursor.image.size
        var sharp = CGRect(x: 0, y: 0, width: size.width * 4, height: size.height * 4)
        if let shape = cursor.image.cgImage(forProposedRect: &sharp, context: nil, hints: nil) {
            let corner = CGPoint(x: pointer.x - cursor.hotSpot.x, y: pointer.y - cursor.hotSpot.y + size.height)
            frame.draw(shape, in: CGRect(origin: CGPoint(x: corner.x, y: Self.size.height - corner.y), size: size))
        }
        write(Data(bytes: frame.data!, count: frame.bytesPerRow * frame.height))
    }
}

func rounded(_ file: URL) throws -> Data {
    guard let window = Snapshot(contentsOf: file), let context = CGContext(
        data: nil, width: window.image.width, height: window.image.height, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { throw CocoaError(.fileReadCorruptFile) }
    context.scaleBy(x: window.scale, y: window.scale)
    context.addPath(.window(window.bounds))
    context.clip()
    context.draw(window.image, in: window.bounds)
    return context.makeImage()!.png(dpi: 72 * window.scale)
}

private extension CGPath {
    static func window(_ frame: CGRect) -> CGPath {
        CGPath(roundedRect: frame, cornerWidth: 16, cornerHeight: 16, transform: nil)
    }
}
