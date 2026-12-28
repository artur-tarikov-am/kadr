import AppKit
import KadrKit
import ScreenCaptureKit

/// Takes pictures of displays and windows. Kadr's own windows never get into them.
enum Camera {
    enum Failure: LocalizedError {
        case notAllowed
        case noDisplay(CGDirectDisplayID)
        case noWindow(CGWindowID)

        var errorDescription: String? {
            switch self {
            case .notAllowed:
                "Kadr may not see the screen yet. The user has to turn it on in System Settings → Privacy & Security → Screen & System Audio Recording and restart Kadr."
            case let .noDisplay(id): "There is no display \(id). Call list_windows for the current ids."
            case let .noWindow(id): "There is no window \(id). Call list_windows for the current ids."
            }
        }
    }

    static var isAllowed: Bool { CGPreflightScreenCaptureAccess() }

    static func content() async throws -> SCShareableContent {
        guard isAllowed else { throw Failure.notAllowed }
        return try await .current
    }

    /// Every display at the same moment.
    static func displays() async throws -> [(display: NSScreen, snapshot: Snapshot)] {
        let content = try await content()
        let shots = NSScreen.screens.compactMap { display in
            content.displays.first { $0.displayID == display.displayID }.map { source in
                (display: display, picture: Task { try await picture(of: filter(source, in: content)) })
            }
        }
        var snapshots: [(display: NSScreen, snapshot: Snapshot)] = []
        for shot in shots { snapshots.append((shot.display, Snapshot(try await shot.picture.value))) }
        return snapshots
    }

    static func display(_ id: CGDirectDisplayID) async throws -> Snapshot {
        Snapshot(try await picture(of: filter(id)))
    }

    static func window(_ id: CGWindowID) async throws -> Snapshot {
        guard let window = try await content().windows.first(where: { $0.windowID == id }) else {
            throw Failure.noWindow(id)
        }
        return Snapshot(try await picture(of: SCContentFilter(desktopIndependentWindow: window)))
    }

    static func filter(_ id: CGDirectDisplayID) async throws -> SCContentFilter {
        let content = try await content()
        guard let display = content.displays.first(where: { $0.displayID == id }) else { throw Failure.noDisplay(id) }
        return filter(display, in: content)
    }

    static func windowsFrontToBack() -> [CGWindowID] {
        let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[CFString: Any]] ?? []
        return windows.compactMap { $0[kCGWindowNumber] as? CGWindowID }
    }

    fileprivate struct Picture {
        let image: CGImage
        let scale: CGFloat
    }

    private static func filter(_ display: SCDisplay, in content: SCShareableContent) -> SCContentFilter {
        let kadr = content.applications.filter { $0.processID == getpid() }
        return SCContentFilter(display: display, excludingApplications: kadr, exceptingWindows: [])
    }

    private static func picture(of filter: SCContentFilter) async throws -> Picture {
        let scale = CGFloat(filter.pointPixelScale)
        let configuration = SCStreamConfiguration()
        configuration.width = Int(filter.contentRect.width * scale)
        configuration.height = Int(filter.contentRect.height * scale)
        configuration.captureResolution = .best
        configuration.showsCursor = false
        configuration.ignoreShadowsSingleWindow = true
        configuration.shouldBeOpaque = true
        let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration)
        return Picture(image: image, scale: scale)
    }
}

private extension Snapshot {
    convenience init(_ picture: Camera.Picture) {
        self.init(image: picture.image, scale: picture.scale)
    }
}

extension NSScreen {
    var displayID: CGDirectDisplayID {
        deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID ?? kCGNullDirectDisplay
    }
}
