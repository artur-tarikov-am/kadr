import AppKit
import Carbon.HIToolbox

struct Shortcut: Codable {
    static let standard = Shortcut(keyCode: kVK_ANSI_9, modifiers: [.command, .shift], key: "9")

    let keyCode: Int
    /// The key as the menu shows it.
    let key: String
    private let rawModifiers: UInt

    var modifiers: NSEvent.ModifierFlags { NSEvent.ModifierFlags(rawValue: rawModifiers) }

    private init(keyCode: Int, modifiers: NSEvent.ModifierFlags, key: String) {
        self.keyCode = keyCode
        self.key = key
        rawModifiers = modifiers.rawValue
    }

    /// A function key is enough alone; any other key needs ⌘, ⌃ or ⌥, or it could no longer be typed.
    init?(_ event: NSEvent) {
        let modifiers = event.modifierFlags.intersection([.command, .shift, .option, .control])
        guard let key = event.characters(byApplyingModifiers: .command)?.lowercased(),
              let symbol = key.unicodeScalars.first
        else { return nil }
        let isFunctionKey = (NSF1FunctionKey...NSF35FunctionKey).contains(Int(symbol.value))
        guard isFunctionKey || !modifiers.isDisjoint(with: [.command, .control, .option]) else { return nil }
        self.init(keyCode: Int(event.keyCode), modifiers: modifiers, key: key)
    }
}
