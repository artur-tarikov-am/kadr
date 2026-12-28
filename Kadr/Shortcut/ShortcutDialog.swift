import AppKit

enum ShortcutDialog {
    static func ask() -> Shortcut? {
        let alert = NSAlert()
        alert.messageText = "Press the new shortcut"
        alert.informativeText = "It needs ⌘, ⌃ or ⌥. A function key, F1 to F20, also works alone."
        alert.addButton(withTitle: "Cancel").keyEquivalent = "\u{1B}"

        var shortcut: Shortcut?
        let monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard let pressed = Shortcut(event) else { return event }
            shortcut = pressed
            NSApp.stopModal()
            return nil
        }
        defer { monitor.map(NSEvent.removeMonitor) }
        NSApp.inFront { alert.runModal() }
        return shortcut
    }
}
