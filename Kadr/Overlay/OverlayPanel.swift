import AppKit

/// Covers a display, takes the keyboard and leaves the app under it active.
final class OverlayPanel: NSPanel {
    let overlay: OverlayView

    init(covering display: NSScreen, with overlay: OverlayView) {
        self.overlay = overlay
        super.init(
            contentRect: display.frame, styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false
        )
        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        animationBehavior = .none
        hasShadow = false
        hidesOnDeactivate = false
        canHide = false
        isReleasedWhenClosed = false
        allowsToolTipsWhenApplicationIsInactive = true
        contentView = overlay
        makeFirstResponder(overlay)
    }

    override var canBecomeKey: Bool { true }
}
