import AppKit
import KadrKit
import ServiceManagement

@main
final class KadrApp: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private static let app = KadrApp()

    private let holder = PenHolder()
    private var capture: Task<Void, Never>?
    private lazy var statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private lazy var hotKey = HotKey { [unowned self] in takeScreenshot() }
    private lazy var agents = AgentService(tools: AgentTools { [unowned self] in blink() })

    static func main() {
        if CommandLine.arguments.dropFirst().first == "mcp" { return AgentPipe.run() }
        NSApplication.shared.delegate = app
        NSApplication.shared.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        allowCursorChangesInBackground()
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        statusItem.button?.image = icon("rectangle.dashed")
        hotKey.register(Preferences.shortcut)
        report { try agents.followPreferences() }
        CGRequestScreenCaptureAccess()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        let shot = item("Capture Area", #selector(takeScreenshot), key: Preferences.shortcut.key)
        shot.keyEquivalentModifierMask = Preferences.shortcut.modifiers
        let login = item("Open at Login", #selector(toggleLoginItem))
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        let agents = item("Allow Agents (MCP)", #selector(toggleAgents))
        agents.state = Preferences.areAgentsAllowed ? .on : .off
        menu.items = [
            shot,
            item("Change Shortcut…", #selector(changeShortcut)),
            .separator(),
            agents,
            login,
            .separator(),
            NSMenuItem(title: "Quit Kadr", action: #selector(NSApplication.terminate), keyEquivalent: "q"),
        ]
    }

    private func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }

    @objc private func takeScreenshot() {
        guard capture == nil, NSApp.modalWindow == nil else { return }
        guard Camera.isAllowed else { return explainAccess() }
        capture = Task {
            do {
                await CaptureSession(try await Camera.displays(), holder: holder).run()
            } catch {
                show(error)
            }
            capture = nil
        }
    }

    @objc private func changeShortcut() {
        hotKey.unregister()
        if let shortcut = ShortcutDialog.ask() { Preferences.shortcut = shortcut }
        hotKey.register(Preferences.shortcut)
    }

    @objc private func toggleAgents() {
        Preferences.areAgentsAllowed.toggle()
        report { try agents.followPreferences() }
    }

    @objc private func toggleLoginItem() {
        report {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        }
    }

    private func explainAccess() {
        let alert = NSAlert()
        alert.messageText = "Kadr can't see the screen yet"
        alert.informativeText = "Turn on Kadr under Screen & System Audio Recording and let macOS restart it."
        alert.addButton(withTitle: "Open System Settings")
        alert.addButton(withTitle: "Cancel")
        guard NSApp.inFront({ alert.runModal() }) == .alertFirstButtonReturn,
              let settings = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")
        else { return }
        NSWorkspace.shared.open(settings)
    }

    /// Shows that an agent has just taken a picture.
    private func blink() {
        statusItem.button?.image = icon("camera.fill")
        Task {
            try? await Task.sleep(for: .seconds(1))
            statusItem.button?.image = icon("rectangle.dashed")
        }
    }

    private func icon(_ symbol: String) -> NSImage? {
        NSImage(systemSymbolName: symbol, accessibilityDescription: "Kadr")
    }

    private func report(_ action: () throws -> Void) {
        do { try action() } catch { show(error) }
    }

    private func show(_ error: any Error) {
        NSApp.inFront { NSAlert(error: error).runModal() }
    }
}
