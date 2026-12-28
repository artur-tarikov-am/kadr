import AppKit

/// A red line around the area being recorded. Clicks go through it.
final class RecordingFrame: ScreenPanel {
    init(around area: ScreenArea) {
        let line: CGFloat = 2
        super.init(area.windowFrame.insetBy(dx: -line, dy: -line).intersection(area.display.frame))
        ignoresMouseEvents = true
        isOpaque = false
        backgroundColor = .clear
        let border = NSView()
        border.wantsLayer = true
        border.layer?.borderWidth = line
        border.layer?.borderColor = NSColor.systemRed.cgColor
        contentView = border
    }
}
