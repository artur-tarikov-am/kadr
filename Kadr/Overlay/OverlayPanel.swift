import AppKit

/// Covers a display and takes the keyboard.
final class OverlayPanel: ScreenPanel {
    let overlay: OverlayView

    init(covering display: NSScreen, with overlay: OverlayView) {
        self.overlay = overlay
        super.init(display.frame)
        allowsToolTipsWhenApplicationIsInactive = true
        contentView = overlay
        makeFirstResponder(overlay)
    }

    override var canBecomeKey: Bool { true }
}
