import Foundation

public struct ToolCall: Codable, Sendable {
    public let tool: String
    public let arguments: Data

    public init(tool: String, arguments: Data) {
        self.tool = tool
        self.arguments = arguments
    }
}

public struct ToolResult: Codable, Equatable, Sendable {
    public enum Content: Codable, Equatable, Sendable {
        case text(String)
        case image(png: Data)
    }

    public let content: [Content]
    public let isError: Bool

    public init(_ content: [Content]) {
        self.content = content
        isError = false
    }

    public init(failure message: String) {
        content = [.text(message)]
        isError = true
    }
}
