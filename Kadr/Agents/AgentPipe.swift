import Foundation
import KadrKit

/// `Kadr mcp`, the process an agent starts. macOS would judge its right to see the screen by the agent's
/// terminal, so it passes the calls on to the Kadr in the menu bar.
nonisolated enum AgentPipe {
    static func run() {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        MCPServer(name: "kadr", version: version, toolsJSON: AgentTools.json, call: pass).serveStandardInput()
    }

    private static func pass(_ call: ToolCall) -> ToolResult {
        guard Preferences.areAgentsAllowed else {
            return ToolResult(failure: "The user has not allowed agents to take pictures yet. Ask them to click the Kadr icon in the menu bar and turn on Allow Agents (MCP).")
        }
        if !LocalSocket.agents.hasListener { openKadr() }
        return (try? LocalSocket.agents.send(call))
            ?? ToolResult(failure: "Kadr does not answer. Ask the user to open \(Bundle.main.bundlePath).")
    }

    private static func openKadr() {
        _ = try? Process.run(URL(filePath: "/usr/bin/open"), arguments: ["-g", Bundle.main.bundlePath])
        let deadline = Date.now + 5
        while !LocalSocket.agents.hasListener, Date.now < deadline { Thread.sleep(forTimeInterval: 0.1) }
    }
}
