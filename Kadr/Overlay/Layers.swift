import AppKit
import KadrKit

/// Shows a part of the snapshot without redrawing it: on a large display redrawing would lag behind the mouse.
final class PictureView: NSView {
    private let snapshot: Snapshot
    var area: CGRect { didSet { needsDisplay = true } }

    init(_ snapshot: Snapshot) {
        self.snapshot = snapshot
        area = snapshot.bounds
        super.init(frame: snapshot.bounds)
        wantsLayer = true
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }
    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        layer?.contents = snapshot.image
        layer?.contentsRect = CGRect(
            x: area.minX / snapshot.size.width,
            y: area.minY / snapshot.size.height,
            width: area.width / snapshot.size.width,
            height: area.height / snapshot.size.height
        )
    }
}

/// Draws the marks; its coordinates are those of the snapshot, whatever part of it is selected.
final class MarksView: NSView {
    private let snapshot: Snapshot
    var annotations: [Annotation] = [] { didSet { needsDisplay = true } }

    init(_ snapshot: Snapshot) {
        self.snapshot = snapshot
        super.init(frame: snapshot.bounds)
        wantsLayer = true
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        for annotation in annotations { snapshot.draw(annotation, in: context) }
    }
}

/// The line around the selection and the grips on it.
final class BorderView: NSView {
    private let shape = CAShapeLayer()

    var selection = CGRect.zero {
        didSet {
            let line = CGPath(rect: selection.insetBy(dx: -0.5, dy: -0.5), transform: nil)
                .copy(strokingWithWidth: 1, lineCap: .butt, lineJoin: .miter, miterLimit: 10)
            shape.path = grips.reduce(line) { $0.union(CGPath(rect: $1, transform: nil)) }
        }
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        shape.fillColor = .white
        shape.strokeColor = CGColor(gray: 0, alpha: 0.35)
        shape.lineWidth = 0.5
        layer?.addSublayer(shape)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }

    private var grips: [CGRect] {
        [selection.minX, selection.midX, selection.maxX].flatMap { x in
            [selection.minY, selection.midY, selection.maxY].map { y in CGPoint(x: x, y: y) }
        }
        .filter { $0 != CGPoint(x: selection.midX, y: selection.midY) }
        .map { CGRect(x: $0.x - 3, y: $0.y - 3, width: 6, height: 6) }
    }
}
