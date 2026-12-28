import Foundation

/// A socket file. It lives in the user's Library, where other users cannot open it, and unlike a port
/// it is out of reach for web pages.
public struct LocalSocket: Sendable {
    private let path: String

    public init(_ file: URL) {
        path = file.path(percentEncoded: false)
    }

    public var hasListener: Bool { (try? open(connect)) != nil }

    public func send(_ call: ToolCall) throws -> ToolResult {
        let connection = try open(connect)
        try connection.write(contentsOf: JSONEncoder().encode(call))
        shutdown(connection.fileDescriptor, SHUT_WR)
        return try JSONDecoder().decode(ToolResult.self, from: connection.readToEnd() ?? Data())
    }

    /// Answers calls until the returned source is cancelled.
    public func listen(_ answer: @escaping @Sendable (ToolCall) async -> ToolResult) throws -> any DispatchSourceRead {
        unlink(path)
        let listener = try open(bind)
        guard Darwin.listen(listener.fileDescriptor, 8) == 0 else { throw lastError }
        let source = DispatchSource.makeReadSource(fileDescriptor: listener.fileDescriptor, queue: .global())
        source.setEventHandler {
            let descriptor = accept(listener.fileDescriptor, nil, nil)
            guard descriptor >= 0 else { return }
            let connection = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
            DispatchQueue.global().async { serve(connection, answer) }
        }
        source.setCancelHandler { unlink(path) }
        source.resume()
        return source
    }

    private func serve(_ connection: FileHandle, _ answer: @escaping @Sendable (ToolCall) async -> ToolResult) {
        ignoreHangup(connection.fileDescriptor)
        guard let request = try? connection.readToEnd(),
              let call = try? JSONDecoder().decode(ToolCall.self, from: request)
        else { return }
        Task { try? connection.write(contentsOf: JSONEncoder().encode(await answer(call))) }
    }

    private func open(
        _ attach: (Int32, UnsafePointer<sockaddr>, socklen_t) -> Int32
    ) throws -> FileHandle {
        let socket = FileHandle(fileDescriptor: socket(AF_UNIX, SOCK_STREAM, 0), closeOnDealloc: true)
        ignoreHangup(socket.fileDescriptor)
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        let capacity = MemoryLayout.size(ofValue: address.sun_path)
        guard path.utf8.count < capacity else { throw POSIXError(.ENAMETOOLONG) }
        withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: path.utf8) }
        let result = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                attach(socket.fileDescriptor, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        guard result == 0 else { throw lastError }
        return socket
    }

    /// Without this, writing to a client that has gone would kill the whole process.
    private func ignoreHangup(_ descriptor: Int32) {
        var on: Int32 = 1
        setsockopt(descriptor, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
    }

    private var lastError: POSIXError {
        POSIXError(POSIXError.Code(rawValue: errno) ?? .EIO)
    }
}
