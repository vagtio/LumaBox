import Foundation

/// Minimal compatibility shims left for legacy backup/sync code paths after live TV was removed.
public final class LivePlugins: @unchecked Sendable {
    public struct Entry: Sendable {
        public init(json: [String: JSONValue], base: URL) {}
    }
    public struct Installed: Codable, Equatable, Sendable {
        public var pluginId = ""
        public var name = ""
        public var version = ""
        public var summary = ""
        public var zipURLs: [URL] = []
        public var sha256 = ""
        public var icon: String?
        public var requiresLogin = false
        public var source: URL?
        public init() {}
    }
    public struct Source: Codable, Equatable, Sendable {
        public var url: URL
        public var name: String
        public init(url: URL, name: String) { self.url = url; self.name = name }
    }
    public static let shared = LivePlugins()
    public static let changed = Notification.Name("lumabox.live.compat.changed")
    public var platforms: [Any] = []
    public var sources: [Source] = []
    public var installed: [Installed] = []
    public func installed(_ id: String) -> Installed? { nil }
    public func refreshAll(_ mode: SubscriptionAutoUpdate) async -> [SourceRefresh.Failure] { [] }
    public func install(_ entry: Entry, from: URL?) async throws {}
    public func uninstall(_ id: String) {}
    public func addSource(_ url: URL, name: String) {}
    public func removeSource(_ url: URL) {}
    public static func sourceAddress(_ source: String) -> URL? { nil }
}

public final class HiddenLiveSources: @unchecked Sendable {
    public var savedKeys: [String] { [] }
    public var onChange: (() -> Void)?
    public init(defaults: UserDefaults) {}
    public func adopt(_ keys: [String]) {}
}
