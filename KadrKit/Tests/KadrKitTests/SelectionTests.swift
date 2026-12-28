import CoreGraphics
import KadrKit
import Testing

struct SelectionTests {
    private let selection = CGRect(x: 100, y: 100, width: 200, height: 80)
    private let display = CGRect(x: 0, y: 0, width: 1000, height: 600)

    @Test(arguments: [CGPoint(x: 300, y: 180), CGPoint(x: 20, y: 180), CGPoint(x: 20, y: 30), CGPoint(x: 300, y: 30)])
    func `a new selection can be dragged in any direction`(corner: CGPoint) {
        let start = CGPoint(x: 100, y: 100)

        let dragged = CGRect(origin: start, size: .zero).moving([.right, .bottom], to: corner)

        #expect(dragged == CGRect(from: start, to: corner))
    }

    @Test func `a side moves alone and a corner moves two sides`() {
        #expect(selection.moving(.left, to: CGPoint(x: 60, y: 500)) == CGRect(x: 60, y: 100, width: 240, height: 80))
        #expect(selection.moving([.top, .right], to: CGPoint(x: 400, y: 90)) == CGRect(x: 100, y: 90, width: 300, height: 90))
    }

    @Test func `a side dragged past the opposite one turns the selection over`() {
        #expect(selection.moving(.left, to: CGPoint(x: 350, y: 0)) == CGRect(x: 300, y: 100, width: 50, height: 80))
    }

    @Test func `the border is grabbed from both of its sides`() {
        #expect(selection.edges(near: CGPoint(x: 96, y: 140)) == .left)
        #expect(selection.edges(near: CGPoint(x: 104, y: 140)) == .left)
        #expect(selection.edges(near: CGPoint(x: 303, y: 183)) == [.right, .bottom])
        #expect(selection.edges(near: CGPoint(x: 200, y: 140)) == [])
        #expect(selection.edges(near: CGPoint(x: 80, y: 140)) == [])
    }

    @Test func `the nearest side of a thin selection is grabbed`() {
        let thin = CGRect(x: 100, y: 100, width: 8, height: 80)

        #expect(thin.edges(near: CGPoint(x: 107, y: 140)) == .right)
    }

    @Test func `the toolbar stays under the selection while it fits`() {
        let toolbar = CGSize(width: 150, height: 40)

        #expect(display.toolbarOrigin(toolbar, beside: selection) == CGPoint(x: 150, y: 188))
    }

    @Test func `the toolbar goes above a selection at the bottom and inside a full screen one`() {
        let toolbar = CGSize(width: 150, height: 40)

        let atBottom = CGRect(x: 100, y: 400, width: 200, height: 190)
        #expect(display.toolbarOrigin(toolbar, beside: atBottom) == CGPoint(x: 150, y: 352))
        #expect(display.toolbarOrigin(toolbar, beside: display) == CGPoint(x: 842, y: 552))
    }

    @Test func `the toolbar never leaves the display`() {
        let toolbar = CGSize(width: 150, height: 40)

        let inCorner = CGRect(x: 0, y: 0, width: 30, height: 30)
        #expect(display.toolbarOrigin(toolbar, beside: inCorner).x == 8)
    }
}
