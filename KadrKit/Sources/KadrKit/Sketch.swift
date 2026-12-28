/// Everything drawn on the screenshot, with undo and redo.
public struct Sketch: Sendable {
    public private(set) var annotations: [Annotation] = []
    private var undone: [Annotation] = []

    public init() {}

    public var canUndo: Bool { !annotations.isEmpty }

    public mutating func add(_ annotation: Annotation) {
        annotations.append(annotation)
        undone.removeAll()
    }

    public mutating func undo() {
        guard let last = annotations.popLast() else { return }
        undone.append(last)
    }

    public mutating func redo() {
        guard let last = undone.popLast() else { return }
        annotations.append(last)
    }
}
