import Foundation

/// Coalesces and briefly keeps plugin playback-link answers (`preparePlayback`), so prefetching the default
/// line's first episode on the detail page makes pressing Play nearly instant without asking the source twice.
public actor PlaybackPlanPrefetch {
    public static let shared = PlaybackPlanPrefetch()
    private var running: [String: Task<PlaybackPlan, Error>] = [:]
    private var kept: [String: (plan: PlaybackPlan, at: ContinuousClock.Instant)] = [:]
    private let keepFor: Duration = .seconds(45)

    func plan(key: String, operation: @escaping @Sendable () async throws -> PlaybackPlan) async throws -> PlaybackPlan {
        let now = ContinuousClock.now
        if let entry = kept[key], now - entry.at < keepFor {
            return entry.plan
        }
        if let task = running[key] { return try await task.value }
        let task = Task { try await operation() }
        running[key] = task
        defer { running[key] = nil }
        let plan = try await task.value
        kept[key] = (plan, now)
        if kept.count > 64 {
            let expired = kept.filter { now - $0.value.at >= keepFor }.map(\.key)
            for key in expired { kept.removeValue(forKey: key) }
        }
        return plan
    }
}
