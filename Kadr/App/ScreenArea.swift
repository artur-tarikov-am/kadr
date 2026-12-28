import AppKit

/// A part of a display, in points from its top left corner.
struct ScreenArea {
    let display: NSScreen
    let rect: CGRect

    /// The same area in the coordinates of windows, which count from the bottom.
    var windowFrame: NSRect {
        NSRect(
            x: display.frame.minX + rect.minX, y: display.frame.maxY - rect.maxY,
            width: rect.width, height: rect.height
        )
    }
}
