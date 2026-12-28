import Foundation
import KadrKit
import Testing

struct MCPServerTests {
    private let server = MCPServer(
        name: "kadr", version: "1.0", toolsJSON: #"[{"name": "look", "inputSchema": {"type": "object"}}]"#
    ) { call in
        call.arguments == Data(#"{"at":"window"}"#.utf8)
            ? ToolResult([.image(png: Data("png".utf8)), .text("two\nlines")])
            : ToolResult(failure: "nothing to look at")
    }

    @Test func `a client of the current revision needs no handshake`() throws {
        let result = try result(#""method": "server/discover", "params": {"_meta": \#(meta("2026-07-28"))}"#)

        #expect((result["supportedVersions"] as? [String])?.first == "2026-07-28")
        #expect(result["resultType"] as? String == "complete")
        #expect(result["cacheScope"] as? String == "public")
        #expect(result["ttlMs"] is Int)
    }

    @Test(arguments: ["2025-11-25", "2025-06-18", "2024-11-05"])
    func `an older client gets the revision it asked for`(revision: String) throws {
        let result = try result(#""method": "initialize", "params": {"protocolVersion": "\#(revision)"}"#)

        #expect(result["protocolVersion"] as? String == revision)
        #expect((result["serverInfo"] as? [String: String]) == ["name": "kadr", "version": "1.0"])
    }

    @Test func `an unknown revision is refused with the list of known ones`() throws {
        let error = try error(#""method": "tools/list", "params": {"_meta": \#(meta("1900-01-01"))}"#)

        #expect(error["code"] as? Int == -32022)
        let data = try #require(error["data"] as? [String: Any])
        #expect(data["requested"] as? String == "1900-01-01")
        #expect((data["supported"] as? [String])?.contains("2026-07-28") == true)
    }

    @Test func `a picture comes back as image content`() throws {
        let result = try result(#""method": "tools/call", "params": {"name": "look", "arguments": {"at": "window"}}"#)

        let content = try #require(result["content"] as? [[String: String]])
        #expect(content == [
            ["type": "image", "data": "cG5n", "mimeType": "image/png"],
            ["type": "text", "text": "two\nlines"],
        ])
        #expect(result["isError"] as? Bool == false)
    }

    @Test func `a failed tool answers the agent instead of breaking the protocol`() throws {
        #expect(try result(#""method": "tools/call", "params": {"name": "look"}"#)["isError"] as? Bool == true)
    }

    @Test func `an unknown tool and an unknown method are protocol errors`() throws {
        #expect(try error(#""method": "tools/call", "params": {"name": "fly"}"#)["code"] as? Int == -32602)
        #expect(try error(#""method": "resources/list""#)["code"] as? Int == -32601)
    }

    @Test func `a notification is not answered`() {
        #expect(server.reply(to: Data(#"{"jsonrpc": "2.0", "method": "notifications/initialized"}"#.utf8)) == nil)
    }

    @Test func `an answer takes one line`() throws {
        let call = #"{"id": 1, "method": "tools/call", "params": {"name": "look", "arguments": {"at": "window"}}}"#

        #expect(try !#require(server.reply(to: Data(call.utf8))).contains(UInt8(ascii: "\n")))
    }

    @Test func `broken input gets a parse error`() throws {
        let reply = try #require(server.reply(to: Data("{".utf8)))
        let answer = try #require(JSONSerialization.jsonObject(with: reply) as? [String: Any])

        #expect((answer["error"] as? [String: Any])?["code"] as? Int == -32700)
    }

    private func meta(_ revision: String) -> String {
        #"{"io.modelcontextprotocol/protocolVersion": "\#(revision)", "io.modelcontextprotocol/clientCapabilities": {}}"#
    }

    private func result(_ request: String) throws -> [String: Any] {
        try #require(answer(request)["result"] as? [String: Any])
    }

    private func error(_ request: String) throws -> [String: Any] {
        try #require(answer(request)["error"] as? [String: Any])
    }

    private func answer(_ request: String) throws -> [String: Any] {
        let reply = try #require(server.reply(to: Data(#"{"jsonrpc": "2.0", "id": "a", \#(request)}"#.utf8)))
        let answer = try #require(JSONSerialization.jsonObject(with: reply) as? [String: Any])
        #expect(answer["id"] as? String == "a")
        return answer
    }
}
