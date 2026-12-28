import CoreGraphics

/// Sides of the selection that follow the pointer: one in the middle of a side, two at a corner.
/// The raw values are those of `NSCursor.FrameResizePosition`.
public struct Edges: OptionSet, Sendable {
    public let rawValue: UInt

    public static let top = Edges(rawValue: 1 << 0)
    public static let left = Edges(rawValue: 1 << 1)
    public static let bottom = Edges(rawValue: 1 << 2)
    public static let right = Edges(rawValue: 1 << 3)

    public init(rawValue: UInt) {
        self.rawValue = rawValue
    }
}

extension CGRect {
    public init(from start: CGPoint, to end: CGPoint) {
        self.init(
            x: min(start.x, end.x),
            y: min(start.y, end.y),
            width: abs(start.x - end.x),
            height: abs(start.y - end.y)
        )
    }

    public func edges(near point: CGPoint) -> Edges {
        let reach: CGFloat = 6
        guard insetBy(dx: -reach, dy: -reach).contains(point) else { return [] }
        let toLeft = abs(point.x - minX), toRight = abs(point.x - maxX)
        let toTop = abs(point.y - minY), toBottom = abs(point.y - maxY)
        var edges: Edges = []
        if min(toLeft, toRight) <= reach { edges.insert(toLeft < toRight ? .left : .right) }
        if min(toTop, toBottom) <= reach { edges.insert(toTop < toBottom ? .top : .bottom) }
        return edges
    }

    public func moving(_ edges: Edges, to point: CGPoint) -> CGRect {
        CGRect(
            from: CGPoint(x: edges.contains(.left) ? point.x : minX, y: edges.contains(.top) ? point.y : minY),
            to: CGPoint(x: edges.contains(.right) ? point.x : maxX, y: edges.contains(.bottom) ? point.y : maxY)
        )
    }

    /// Where to put a toolbar of this size: under the selection, else above it, else inside at the bottom.
    public func toolbarOrigin(_ toolbar: CGSize, beside selection: CGRect) -> CGPoint {
        let gap: CGFloat = 8
        let room = insetBy(dx: gap, dy: gap)
        let below = selection.maxY + gap
        let above = selection.minY - gap - toolbar.height
        let y = if below + toolbar.height <= room.maxY {
            below
        } else if above >= room.minY {
            above
        } else {
            min(selection.maxY, maxY) - gap - toolbar.height
        }
        return CGPoint(x: max(room.minX, min(selection.maxX, room.maxX) - toolbar.width), y: y)
    }
}
