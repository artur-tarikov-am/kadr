import Foundation
import KadrKit

extension LocalSocket {
    nonisolated static let agents = LocalSocket(.applicationSupportDirectory.appending(path: "Kadr/agents.sock"))
}

/// Listens for `Kadr mcp` while the menu allows agents to take pictures.
final class AgentService {
    private let tools: AgentTools
    private var listener: (any DispatchSourceRead)?

    init(tools: AgentTools) {
        self.tools = tools
    }

    func followPreferences() throws {
        listener?.cancel()
        listener = nil
        guard Preferences.areAgentsAllowed else { return }
        try FileManager.default.createDirectory(
            at: .applicationSupportDirectory.appending(path: "Kadr"), withIntermediateDirectories: true
        )
        listener = try LocalSocket.agents.listen { [tools] in await tools.answer($0) }
    }
}
