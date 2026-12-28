import AppKit
import Carbon.HIToolbox

/// Calls the action when the shortcut is pressed in any app.
final class HotKey {
    private let action: () -> Void
    private var registration: EventHotKeyRef?

    init(action: @escaping () -> Void) {
        self.action = action
        var pressed = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, _, hotKey in
                guard let hotKey else { return OSStatus(eventNotHandledErr) }
                Unmanaged<HotKey>.fromOpaque(hotKey).takeUnretainedValue().action()
                return noErr
            },
            1, &pressed, Unmanaged.passUnretained(self).toOpaque(), nil
        )
    }

    func register(_ shortcut: Shortcut) {
        unregister()
        let carbonKeys: [(NSEvent.ModifierFlags, Int)] = [
            (.command, cmdKey), (.shift, shiftKey), (.option, optionKey), (.control, controlKey),
        ]
        let modifiers = carbonKeys.filter { shortcut.modifiers.contains($0.0) }.reduce(0) { $0 | $1.1 }
        RegisterEventHotKey(
            UInt32(shortcut.keyCode), UInt32(modifiers), EventHotKeyID(signature: 0x4B61_6472, id: 1),
            GetApplicationEventTarget(), 0, &registration
        )
    }

    func unregister() {
        if let registration { UnregisterEventHotKey(registration) }
        registration = nil
    }
}
