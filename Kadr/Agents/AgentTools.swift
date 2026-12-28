import AppKit
import KadrKit
import ScreenCaptureKit

/// What an agent can ask for.
final class AgentTools {
    nonisolated static let json = #"""
    [
      {
        "name": "list_windows",
        "title": "List windows",
        "description": "Lists the displays and windows of this Mac with the ids take_screenshot takes. Sizes are in points. The front window comes first; windows on other desktops and hidden ones come last, with is_on_screen false.",
        "inputSchema": { "type": "object", "properties": {}, "additionalProperties": false },
        "annotations": { "readOnlyHint": true, "openWorldHint": false }
      },
      {
        "name": "take_screenshot",
        "title": "Take a screenshot",
        "description": "Photographs the main display, another display or one window and returns the picture and the path of the PNG in full resolution. A window is photographed whole even when others cover it: there is no need to bring it to the front. The picture you see is at most 1568 pixels on the long side, so pass area to read small print.",
        "inputSchema": {
          "type": "object",
          "properties": {
            "window_id": { "type": "integer", "description": "A window from list_windows." },
            "display_id": { "type": "integer", "description": "A display from list_windows. Without it and without window_id the main display is taken." },
            "area": {
              "type": "object",
              "description": "Only this part of the display or window, in points from its top left corner.",
              "properties": {
                "x": { "type": "number" },
                "y": { "type": "number" },
                "width": { "type": "number", "exclusiveMinimum": 0 },
                "height": { "type": "number", "exclusiveMinimum": 0 }
              },
              "required": ["x", "y", "width", "height"],
              "additionalProperties": false
            }
          },
          "additionalProperties": false
        },
        "annotations": { "readOnlyHint": true, "openWorldHint": false }
      },
      {
        "name": "mark_screenshot",
        "title": "Mark a screenshot",
        "description": "Draws arrows and rectangles on a picture, hides parts of it, and saves the result as a new PNG; the original stays as it was. Hide emails, names, card numbers and keys with censor before a picture goes to other people: what was under it cannot be restored.",
        "inputSchema": {
          "type": "object",
          "properties": {
            "path": { "type": "string", "description": "A picture from take_screenshot or any other image file." },
            "marks": {
              "type": "array",
              "minItems": 1,
              "items": {
                "type": "object",
                "description": "An arrow points from x1, y1 to its tip at x2, y2. A rectangle and a hidden part lie between these two corners. Coordinates are in pixels of the picture as this server showed it.",
                "properties": {
                  "type": { "type": "string", "enum": ["arrow", "rectangle", "censor"] },
                  "x1": { "type": "number" },
                  "y1": { "type": "number" },
                  "x2": { "type": "number" },
                  "y2": { "type": "number" },
                  "color": { "type": "string", "enum": ["red", "yellow", "green", "blue"], "default": "red" }
                },
                "required": ["type", "x1", "y1", "x2", "y2"],
                "additionalProperties": false
              }
            }
          },
          "required": ["path", "marks"],
          "additionalProperties": false
        },
        "annotations": { "readOnlyHint": false, "destructiveHint": false, "openWorldHint": false }
      }
    ]
    """#

    private enum Failure: LocalizedError {
        case emptyArea(CGSize)
        case noPicture(String)
        case tinyMark(Int)

        var errorDescription: String? {
            switch self {
            case let .emptyArea(size): "The area is outside the picture, which is \(Int(size.width)) × \(Int(size.height)) points."
            case let .noPicture(path): "There is no picture at \(path)."
            case let .tinyMark(number): "Mark \(number) is too small to be seen."
            }
        }
    }

    private static let shownLongSide = 1568
    private let didTakePicture: () -> Void

    init(didTakePicture: @escaping () -> Void) {
        self.didTakePicture = didTakePicture
    }

    func answer(_ call: ToolCall) async -> ToolResult {
        do {
            switch call.tool {
            case "list_windows": return try await listWindows()
            case "take_screenshot": return try await takeScreenshot(arguments(of: call))
            case "mark_screenshot": return try markScreenshot(arguments(of: call))
            default: return ToolResult(failure: "Kadr has no tool \(call.tool).")
            }
        } catch let error as DecodingError {
            return ToolResult(failure: "Wrong arguments: \(error)")
        } catch {
            return ToolResult(failure: error.localizedDescription)
        }
    }

    private func arguments<Arguments: Decodable>(of call: ToolCall) throws -> Arguments {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(Arguments.self, from: call.arguments)
    }

    // MARK: list_windows

    private struct Listing: Encodable {
        struct Display: Encodable {
            let id: CGDirectDisplayID
            let name: String
            let width, height: Int
            let isMain: Bool
        }

        struct Window: Encodable {
            let id: CGWindowID
            let app, title: String
            let width, height: Int
            let isOnScreen: Bool
        }

        let displays: [Display]
        let windows: [Window]
    }

    private func listWindows() async throws -> ToolResult {
        let content = try await Camera.content()
        let names = Dictionary(NSScreen.screens.map { ($0.displayID, $0.localizedName) }) { $1 }
        let displays = content.displays.map {
            Listing.Display(
                id: $0.displayID, name: names[$0.displayID] ?? "", width: $0.width, height: $0.height,
                isMain: $0.displayID == CGMainDisplayID()
            )
        }
        let frontToBack = Dictionary(uniqueKeysWithValues: Camera.windowsFrontToBack().enumerated().map { ($1, $0) })
        let windows = content.windows
            .filter(\.isWorthListing)
            .sorted { frontToBack[$0.windowID] ?? .max < frontToBack[$1.windowID] ?? .max }
            .map {
                Listing.Window(
                    id: $0.windowID, app: $0.owningApplication?.applicationName ?? "", title: $0.title ?? "",
                    width: Int($0.frame.width), height: Int($0.frame.height), isOnScreen: $0.isOnScreen
                )
            }
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let listing = try encoder.encode(Listing(displays: displays, windows: windows))
        return ToolResult([.text(String(decoding: listing, as: UTF8.self))])
    }

    // MARK: take_screenshot

    private struct Shot: Decodable {
        struct Area: Decodable {
            let x, y, width, height: CGFloat
        }

        let windowId: CGWindowID?
        let displayId: CGDirectDisplayID?
        let area: Area?
    }

    private func takeScreenshot(_ shot: Shot) async throws -> ToolResult {
        let snapshot = if let window = shot.windowId {
            try await Camera.window(window)
        } else {
            try await Camera.display(shot.displayId ?? CGMainDisplayID())
        }
        didTakePicture()
        let area = shot.area.map { CGRect(x: $0.x, y: $0.y, width: $0.width, height: $0.height) } ?? snapshot.bounds
        guard !snapshot.aligned(area).isEmpty else { throw Failure.emptyArea(snapshot.size) }
        return try publish(snapshot.png(of: area, with: []))
    }

    // MARK: mark_screenshot

    private struct Marking: Decodable {
        struct Mark: Decodable {
            let type: Tool
            let x1, y1, x2, y2: CGFloat
            let color: Ink?
        }

        let path: String
        let marks: [Mark]
    }

    private func markScreenshot(_ marking: Marking) throws -> ToolResult {
        guard let snapshot = Snapshot(contentsOf: URL(filePath: marking.path)) else {
            throw Failure.noPicture(marking.path)
        }
        let shown = snapshot.image.fitted(longSide: Self.shownLongSide)
        let scale = snapshot.size.width / CGFloat(shown.width)
        let annotations = try marking.marks.enumerated().map { index, mark in
            var pen = Pen()
            pen.tool = mark.type
            pen.ink = mark.color ?? pen.ink
            let start = CGPoint(x: mark.x1 * scale, y: mark.y1 * scale)
            let end = CGPoint(x: mark.x2 * scale, y: mark.y2 * scale)
            guard let annotation = pen.annotation(from: start, to: end) else { throw Failure.tinyMark(index + 1) }
            return annotation
        }
        return try publish(snapshot.png(of: snapshot.bounds, with: annotations))
    }

    private func publish(_ png: Data) throws -> ToolResult {
        let folder = URL.temporaryDirectory.appending(path: "Kadr")
        let file = folder.appending(path: "kadr-\(UUID().uuidString.prefix(8)).png")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try png.write(to: file)
        guard let picture = Snapshot(contentsOf: file)?.image else { throw Failure.noPicture(file.path) }
        let shown = picture.fitted(longSide: Self.shownLongSide)
        return ToolResult([
            .image(png: shown.png()),
            .text("""
            Shown at \(shown.width) × \(shown.height) pixels. \
            Full size, \(picture.width) × \(picture.height): \(file.path(percentEncoded: false))
            """),
        ])
    }
}

private extension SCWindow {
    /// Leaves out the menu bar, the Dock, Kadr itself and the nameless helper windows apps keep off screen.
    var isWorthListing: Bool {
        guard let app = owningApplication, app.processID != getpid(), windowLayer == 0 else { return false }
        return frame.width >= 50 && frame.height >= 50 && (isOnScreen || title?.isEmpty == false)
    }
}
