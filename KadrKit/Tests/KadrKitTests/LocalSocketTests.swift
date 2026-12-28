import Darwin
import Foundation
import KadrKit
import Synchronization
import Testing

struct LocalSocketTests {
    private let file = URL.temporaryDirectory.appending(path: "kadr-\(UUID().uuidString.prefix(8)).sock")
    private var socket: LocalSocket { LocalSocket(file) }

    @Test func `a call reaches the listener and its answer comes back`() throws {
        let picture = Data(repeating: 7, count: 3_000_000)
        let listener = try socket.listen { call in
            ToolResult([.text(call.tool), .image(png: call.arguments), .image(png: picture)])
        }
        defer { listener.cancel() }

        let result = try socket.send(ToolCall(tool: "look", arguments: Data("{}".utf8)))

        #expect(result == ToolResult([.text("look"), .image(png: Data("{}".utf8)), .image(png: picture)]))
    }

    @Test func `a slow call does not hold up the others`() async throws {
        let listener = try socket.listen { call in
            if call.tool == "slow" { try? await Task.sleep(for: .seconds(60)) }
            return ToolResult([.text(call.tool)])
        }
        defer { listener.cancel() }
        let slow = Task.detached { [socket] in try socket.send(ToolCall(tool: "slow", arguments: Data())) }
        defer { slow.cancel() }

        #expect(try socket.send(ToolCall(tool: "quick", arguments: Data())) == ToolResult([.text("quick")]))
    }

    @Test func `looking for a listener does not call it`() throws {
        #expect(!socket.hasListener)
        let calls = Mutex(0)
        let listener = try socket.listen { _ in
            calls.withLock { $0 += 1 }
            return ToolResult([.text("call \(calls.withLock(\.self))")])
        }
        defer { listener.cancel() }

        #expect(socket.hasListener)
        #expect(try socket.send(ToolCall(tool: "look", arguments: Data())) == ToolResult([.text("call 1")]))
    }

    @Test func `without a listener a call fails at once`() {
        #expect(throws: POSIXError.self) { try socket.send(ToolCall(tool: "look", arguments: Data())) }
    }

    @Test func `the file is gone when the listener stops`() async throws {
        let listener = try socket.listen { _ in ToolResult([]) }
        listener.cancel()

        try await Task.sleep(for: .milliseconds(100))

        #expect(!FileManager.default.fileExists(atPath: file.path))
    }
}
