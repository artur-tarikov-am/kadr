import Foundation

/// Choices from the menu that outlive the app.
enum Preferences {
    static var shortcut: Shortcut {
        get {
            UserDefaults.standard.data(forKey: "shortcut")
                .flatMap { try? JSONDecoder().decode(Shortcut.self, from: $0) } ?? .standard
        }
        set { UserDefaults.standard.set(try? JSONEncoder().encode(newValue), forKey: "shortcut") }
    }

    nonisolated static var areAgentsAllowed: Bool {
        get { UserDefaults.standard.bool(forKey: "areAgentsAllowed") }
        set { UserDefaults.standard.set(newValue, forKey: "areAgentsAllowed") }
    }
}
