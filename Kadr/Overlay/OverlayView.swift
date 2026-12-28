import AppKit
import KadrKit
import SwiftUI

/// One frozen display: the area is selected and drawn on here.
final class OverlayView: NSView {
    private enum Drag {
        case framing(CGRect, Edges, before: CGRect?)
        case drawing(from: CGPoint)
    }

    let snapshot: Snapshot
    private let holder: PenHolder
    private let safeArea: CGRect
    private let perform: (Command) -> Void
    private let didSelect: (OverlayView) -> Void

    private(set) var selection: CGRect? { didSet { layoutSelection() } }
    private(set) var sketch = Sketch() { didSet { showMarks() } }
    private var draft: Annotation? { didSet { showMarks() } }
    private var drag: Drag? { didSet { layoutSelection() } }

    private let selected: PictureView
    private let marks: MarksView
    private let border: BorderView
    private let sizeLabel = NSHostingView(rootView: SizeLabel(pixels: .zero))
    private let toolbar: NSHostingView<Toolbar>

    init(
        _ snapshot: Snapshot, safeArea: CGRect, holder: PenHolder,
        perform: @escaping (Command) -> Void, didSelect: @escaping (OverlayView) -> Void
    ) {
        self.snapshot = snapshot
        self.safeArea = safeArea
        self.holder = holder
        self.perform = perform
        self.didSelect = didSelect
        selected = PictureView(snapshot)
        marks = MarksView(snapshot)
        border = BorderView(frame: snapshot.bounds)
        toolbar = NSHostingView(rootView: Toolbar(holder: holder, isSketchEmpty: true, perform: perform))
        super.init(frame: snapshot.bounds)

        let shade = NSView(frame: snapshot.bounds)
        shade.wantsLayer = true
        shade.layer?.backgroundColor = CGColor(gray: 0, alpha: 0.45)
        selected.addSubview(marks)
        subviews = [PictureView(snapshot), shade, selected, border, sizeLabel, toolbar]
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.activeAlways, .mouseMoved, .inVisibleRect], owner: self))
        layoutSelection()
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let hit = super.hitTest(point)
        return hit?.isDescendant(of: toolbar) == true ? hit : self
    }

    func selectAll() {
        selection = bounds
        didSelect(self)
    }

    func deselect() {
        selection = nil
    }

    func undo() {
        sketch.undo()
    }

    func redo() {
        sketch.redo()
    }

    func updateCursor(at point: CGPoint) {
        cursor(at: point).set()
    }

    // MARK: Mouse and keyboard

    override func mouseMoved(with event: NSEvent) {
        updateCursor(at: location(of: event))
    }

    override func mouseDown(with event: NSEvent) {
        let point = location(of: event)
        guard !isOverToolbar(point) else { return }
        guard let selection else { return drag = newFrame(at: point) }
        let edges = selection.edges(near: point)
        drag = if !edges.isEmpty {
            .framing(selection, edges, before: selection)
        } else if selection.contains(point) {
            .drawing(from: point)
        } else {
            newFrame(at: point)
        }
    }

    override func mouseDragged(with event: NSEvent) {
        let point = location(of: event)
        switch drag {
        case let .framing(frame, edges, _): selection = snapshot.aligned(frame.moving(edges, to: point))
        case let .drawing(start): draft = holder.pen.annotation(from: start, to: point)
        case nil: break
        }
    }

    override func mouseUp(with event: NSEvent) {
        if case let .framing(_, _, before) = drag, let selection {
            if min(selection.width, selection.height) < 8 { self.selection = before } else { didSelect(self) }
        }
        if let draft { sketch.add(draft) }
        draft = nil
        drag = nil
        updateCursor(at: location(of: event))
    }

    override func keyDown(with event: NSEvent) {
        if let command = Command(event) { perform(command) }
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard let command = Command(event) else { return false }
        perform(command)
        return true
    }

    private func newFrame(at point: CGPoint) -> Drag {
        .framing(CGRect(origin: point, size: .zero), [.right, .bottom], before: selection)
    }

    private func location(of event: NSEvent) -> CGPoint {
        convert(event.locationInWindow, from: nil)
    }

    private func isOverToolbar(_ point: CGPoint) -> Bool {
        !toolbar.isHidden && toolbar.frame.contains(point)
    }

    private func cursor(at point: CGPoint) -> NSCursor {
        if isOverToolbar(point) { return .arrow }
        let edges = selection?.edges(near: point) ?? []
        guard let position = NSCursor.FrameResizePosition(rawValue: edges.rawValue) else { return .crosshair }
        return .frameResize(position: position, directions: .all)
    }

    // MARK: Layout

    private var isFraming: Bool {
        if case .framing = drag { true } else { false }
    }

    private func layoutSelection() {
        selected.isHidden = selection == nil
        border.isHidden = selection == nil
        sizeLabel.isHidden = selection == nil || !isFraming
        toolbar.isHidden = selection == nil || isFraming
        guard let selection else { return }

        selected.frame = selection
        selected.area = selection
        marks.frame = CGRect(origin: .zero, size: selection.size)
        marks.bounds = selection
        border.selection = selection

        sizeLabel.rootView = SizeLabel(pixels: CGSize(
            width: selection.width * snapshot.scale, height: selection.height * snapshot.scale
        ))
        let label = sizeLabel.fittingSize
        let above = selection.minY - label.height - 6
        let labelOrigin = above >= safeArea.minY
            ? CGPoint(x: selection.minX, y: above)
            : CGPoint(x: selection.minX + 6, y: max(selection.minY, safeArea.minY) + 6)
        sizeLabel.frame = CGRect(origin: labelOrigin, size: label)
        toolbar.frame = CGRect(
            origin: safeArea.toolbarOrigin(toolbar.fittingSize, beside: selection), size: toolbar.fittingSize
        )
    }

    private func showMarks() {
        marks.annotations = sketch.annotations + [draft].compactMap(\.self)
        toolbar.rootView = Toolbar(holder: holder, isSketchEmpty: sketch.isEmpty, perform: perform)
    }
}
