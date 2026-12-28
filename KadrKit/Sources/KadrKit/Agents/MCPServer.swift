import Foundation

/// The Model Context Protocol for a server that has only tools. It answers both the clients of the current
/// revision, which has no handshake, and the older ones that begin with `initialize`.
public struct MCPServer: Sendable {
    private static let revision = "2026-07-28"
    private static let revisionsWithHandshake = ["2025-11-25", "2025-06-18", "2025-03-26", "2024-11-05"]

    private let name: String
    private let version: String
    private let toolsJSON: String
    private let call: @Sendable (ToolCall) -> ToolResult

    /// `toolsJSON` is the array that goes to the client as it is.
    public init(
        name: String, version: String, toolsJSON: String, call: @escaping @Sendable (ToolCall) -> ToolResult
    ) {
        self.name = name
        self.version = version
        self.toolsJSON = toolsJSON
        self.call = call
    }

    /// Reads one message per line until the client closes the input. Answers may come in any order.
    public func serveStandardInput() {
        let output = NSLock()
        let unanswered = DispatchGroup()
        while let line = readLine() {
            DispatchQueue.global().async(group: unanswered) {
                guard let reply = reply(to: Data(line.utf8)) else { return }
                output.withLock { try? FileHandle.standardOutput.write(contentsOf: reply + Data("\n".utf8)) }
            }
        }
        unanswered.wait()
    }

    /// Nothing for a notification.
    public func reply(to message: Data) -> Data? {
        guard let json = try? JSONSerialization.jsonObject(with: message) else {
            return failure(.parseError, "Parse error", id: NSNull())
        }
        guard let request = json as? [String: Any], let method = request["method"] as? String else {
            return failure(.invalidRequest, "Expected one request", id: NSNull())
        }
        guard let id = request["id"] else { return nil }
        let parameters = request["params"] as? [String: Any] ?? [:]
        let meta = parameters["_meta"] as? [String: Any]
        if let requested = meta?["io.modelcontextprotocol/protocolVersion"] as? String, requested != Self.revision {
            let data: [String: Any] = ["supported": supportedRevisions, "requested": requested]
            return failure(.unsupportedRevision, "Unsupported protocol version", id: id, data: data)
        }

        switch method {
        case "server/discover":
            return success(cacheable(["supportedVersions": supportedRevisions, "capabilities": capabilities]), id: id)
        case "initialize":
            let requested = parameters["protocolVersion"] as? String
            let agreed = Self.revisionsWithHandshake.first { $0 == requested } ?? Self.revisionsWithHandshake[0]
            return success(["protocolVersion": agreed, "capabilities": capabilities, "serverInfo": serverInfo], id: id)
        case "ping":
            return success([:], id: id)
        case "tools/list":
            return success(cacheable(["tools": tools]), id: id)
        case "tools/call":
            guard let tool = parameters["name"] as? String, tools.contains(where: { $0["name"] as? String == tool }) else {
                return failure(.invalidParameters, "Unknown tool: \(parameters["name"] ?? "no name")", id: id)
            }
            let arguments = try? JSONSerialization.data(withJSONObject: parameters["arguments"] ?? [String: Any]())
            let result = call(ToolCall(tool: tool, arguments: arguments ?? Data("{}".utf8)))
            return success(["content": result.content.map(\.json), "isError": result.isError], id: id)
        default:
            return failure(.unknownMethod, "Method not found", id: id)
        }
    }

    private enum Code: Int {
        case parseError = -32700
        case invalidRequest = -32600
        case unknownMethod = -32601
        case invalidParameters = -32602
        case unsupportedRevision = -32022
    }

    private var supportedRevisions: [String] { [Self.revision] + Self.revisionsWithHandshake }
    private var capabilities: [String: Any] { ["tools": [String: Any]()] }
    private var serverInfo: [String: Any] { ["name": name, "version": version] }

    private var tools: [[String: Any]] {
        (try? JSONSerialization.jsonObject(with: Data(toolsJSON.utf8))) as? [[String: Any]] ?? []
    }

    private func cacheable(_ result: [String: Any]) -> [String: Any] {
        result.merging(["ttlMs": 3_600_000, "cacheScope": "public"]) { $1 }
    }

    private func success(_ result: [String: Any], id: Any) -> Data? {
        let common: [String: Any] = [
            "resultType": "complete",
            "_meta": ["io.modelcontextprotocol/serverInfo": serverInfo],
        ]
        return encode(["jsonrpc": "2.0", "id": id, "result": result.merging(common) { $1 }])
    }

    private func failure(_ code: Code, _ message: String, id: Any, data: [String: Any]? = nil) -> Data? {
        var error: [String: Any] = ["code": code.rawValue, "message": message]
        error["data"] = data
        return encode(["jsonrpc": "2.0", "id": id, "error": error])
    }

    private func encode(_ message: [String: Any]) -> Data? {
        try? JSONSerialization.data(withJSONObject: message, options: [.withoutEscapingSlashes, .sortedKeys])
    }
}

private extension ToolResult.Content {
    var json: [String: Any] {
        switch self {
        case let .text(text): ["type": "text", "text": text]
        case let .image(png): ["type": "image", "data": png.base64EncodedString(), "mimeType": "image/png"]
        }
    }
}
