import AppKit
import KadrKit
import UniformTypeIdentifiers

/// The overlays on all displays, from the frozen picture to the clipboard, a file or the start of a recording.
final class CaptureSession {
    private let holder: PenHolder
    private var panels: [OverlayPanel] = []
    private var current: OverlayView?
    private var areaToRecord: ScreenArea?
    private var finish: CheckedContinuation<ScreenArea?, Never>?

    init(_ displays: [(display: NSScreen, snapshot: Snapshot)], holder: PenHolder) {
        self.holder = holder
        for (display, snapshot) in displays {
            let overlay = OverlayView(
                snapshot, safeArea: display.safeArea, holder: holder,
                perform: { [unowned self] in perform($0) }, didSelect: { [unowned self] in select($0) }
            )
            panels.append(OverlayPanel(covering: display, with: overlay))
        }
    }

    /// Returns when the overlays are gone, with an area if it has to be recorded.
    func run() async -> ScreenArea? {
        await withCheckedContinuation {
            finish = $0
            show()
        }
    }

    private func show() {
        // Hidden after its own dialog, or by ⌥⌘H in another app.
        NSApp.unhideWithoutActivation()
        for panel in panels { panel.orderFrontRegardless() }
        let pointer = NSEvent.mouseLocation
        guard let panel = panels.first(where: { $0.frame.contains(pointer) }) ?? panels.first else { return close() }
        panel.makeKey()
        if current == nil { current = panel.overlay }
        panel.overlay.updateCursor(at: panel.overlay.convert(panel.convertPoint(fromScreen: pointer), from: nil))
    }

    private func hide() {
        for panel in panels { panel.orderOut(nil) }
        NSCursor.arrow.set()
    }

    private func close() {
        hide()
        finish?.resume(returning: areaToRecord)
        finish = nil
    }

    private func select(_ overlay: OverlayView) {
        if overlay !== current { current?.deselect() }
        current = overlay
    }

    private func perform(_ command: Command) {
        switch command {
        case let .pick(tool): holder.pen.tool = tool
        case .undo: current?.undo()
        case .redo: current?.redo()
        case .selectAll: current?.selectAll()
        case .copy: copy()
        case .save: save()
        case .record: record()
        case .close: close()
        }
    }

    private func copy() {
        guard let overlay = current, let selection = overlay.selection else { return }
        hide()
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setData(
            overlay.snapshot.png(of: selection, with: overlay.sketch.annotations), forType: .png
        )
        close()
    }

    private func record() {
        guard let overlay = current, let selection = overlay.selection, overlay.sketch.isEmpty,
              let display = overlay.window?.screen
        else { return }
        areaToRecord = ScreenArea(display: display, rect: selection.integral)
        close()
    }

    private func save() {
        guard let overlay = current, let selection = overlay.selection else { return }
        hide()
        let dialog = NSSavePanel()
        dialog.allowedContentTypes = [.png]
        dialog.nameFieldStringValue = "Screenshot \(Date.now.formatted(.fileName))"
        guard NSApp.inFront({ dialog.runModal() }) == .OK, let file = dialog.url else { return show() }
        do {
            try overlay.snapshot.png(of: selection, with: overlay.sketch.annotations).write(to: file)
            close()
        } catch {
            NSApp.inFront { NSAlert(error: error).runModal() }
            show()
        }
    }
}

private extension NSScreen {
    /// The display without the camera notch, counted from its top left corner.
    var safeArea: CGRect {
        CGRect(x: 0, y: safeAreaInsets.top, width: frame.width, height: frame.height - safeAreaInsets.top)
    }
}
