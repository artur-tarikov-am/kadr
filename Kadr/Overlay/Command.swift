import AppKit
import Carbon.HIToolbox
import KadrKit

enum Command {
    case pick(Tool), undo, redo, selectAll, copy, save, record, close

    init?(_ event: NSEvent) {
        let modifiers = event.modifierFlags.intersection([.command, .shift, .option, .control])
        // With ⌘ held, layouts such as Russian type Latin letters too.
        let letter = event.characters(byApplyingModifiers: .command)
        switch (modifiers, Int(event.keyCode), letter) {
        case ([], kVK_ANSI_1, _): self = .pick(.arrow)
        case ([], kVK_ANSI_2, _): self = .pick(.rectangle)
        case ([], kVK_ANSI_3, _): self = .pick(.censor)
        case ([], kVK_Return, _), ([], kVK_ANSI_KeypadEnter, _): self = .copy
        case ([], kVK_Escape, _): self = .close
        case (.command, _, "z"): self = .undo
        case ([.command, .shift], _, "z"): self = .redo
        case (.command, _, "a"): self = .selectAll
        case (.command, _, "c"): self = .copy
        case (.command, _, "s"): self = .save
        case (.command, _, "r"): self = .record
        default: return nil
        }
    }
}
