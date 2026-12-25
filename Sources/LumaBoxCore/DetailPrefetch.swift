import Foundation

/// Shares one in-flight detail request per source + video, so a hover prefetch and the detail page opening
/// at the same time wait on the same plugin answer instead of asking the source twice.
public actor DetailPrefetch {
    public static let shared = DetailPrefetch()
    private var running: [String: Task<Video, Error>] = [:]

    func load(key: String, operation: @escaping @Sendable () async throws -> Video) async throws -> Video {
        if let task = running[key] { return try await task.value }
        let task = Task { try await operation() }
        running[key] = task
        defer { running[key] = nil }
        return try await task.value
    }
}
