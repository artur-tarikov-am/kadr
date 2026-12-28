import CoreGraphics
import KadrKit
import Testing

struct SketchTests {
    private let first = Annotation.censor(CGRect(x: 0, y: 0, width: 10, height: 10))
    private let second = Annotation.rectangle(CGRect(x: 5, y: 5, width: 20, height: 20), .red)

    @Test func `undo takes back the last mark and redo returns it`() {
        var sketch = Sketch()
        sketch.add(first)
        sketch.add(second)

        sketch.undo()
        #expect(sketch.annotations == [first])

        sketch.redo()
        #expect(sketch.annotations == [first, second])
    }

    @Test func `a new mark after undo forgets the undone ones`() {
        var sketch = Sketch()
        sketch.add(first)
        sketch.undo()
        sketch.add(second)

        sketch.redo()

        #expect(sketch.annotations == [second])
    }

    @Test func `a click without a drag draws nothing`() {
        let pen = Pen()

        #expect(pen.annotation(from: .zero, to: CGPoint(x: 1, y: 2)) == nil)
        #expect(pen.annotation(from: .zero, to: CGPoint(x: 30, y: 0)) == .arrow(from: .zero, to: CGPoint(x: 30, y: 0), .red))
    }
}
