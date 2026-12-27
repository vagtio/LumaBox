import Foundation


/// Who a feed entry is for and when: messages and holidays aim the same way.
public protocol FeedAudience {
    /// Values of `ReleaseFeed.platform`; nil means every platform.
    var platforms: [String]? { get }
    /// `direct` (downloads and sideloading) or `appstore` (App Store and TestFlight); nil means both.
    var channels: [String]? { get }
    /// Inclusive version bounds, e.g. "1.7.9".
    var minVersion: String? { get }
    var maxVersion: String? { get }
    /// Inclusive build number bounds. TestFlight builds all carry version 1.7.7, so builds tell them apart.
    var minBuild: Int? { get }
    var maxBuild: Int? { get }
    /// Shown from `start` until `end`: ISO 8601 times ("2026-10-24T09:00:00+08:00") or dates ("2026-10-24", UTC).
    var start: String? { get }
    var end: String? { get }
}

extension FeedAudience {
    /// Whether this build should show the entry at `now`. A time that doesn't parse hides it.
    public func applies(to build: MessageFeed.Build, at now: Date = Date()) -> Bool {
        if let platforms, !platforms.contains(build.platform) { return false }
        if let channels, !channels.contains(build.appStore ? "appstore" : "direct") { return false }
        let version = AppVersion(build.version)
        if let minVersion, version < AppVersion(minVersion) { return false }
        if let maxVersion, version > AppVersion(maxVersion) { return false }
        if let minBuild, build.number < minBuild { return false }
        if let maxBuild, build.number > maxBuild { return false }
        if let start { guard let date = MessageFeed.Message.date(start), now >= date else { return false } }
        if let end { guard let date = MessageFeed.Message.date(end), now < date else { return false } }
        return true
    }
}

/// A JSON file on the website read with its validator: unchanged, it costs a 304 without a body.
public enum FeedFile<Feed: Decodable & Sendable & Equatable> {
    public enum Fetched: Sendable, Equatable {
        /// The copy behind the validator that was sent is still current.
        case unchanged
        case changed(Feed, MessageFeed.Validator)
    }

    public static func fetch(_ url: URL, ifChangedFrom known: MessageFeed.Validator?, session: URLSession) async throws -> Fetched {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        if let etag = known?.etag { request.setValue(etag, forHTTPHeaderField: "If-None-Match") }
        if let lastModified = known?.lastModified { request.setValue(lastModified, forHTTPHeaderField: "If-Modified-Since") }
        let (data, response) = try await session.data(for: request)
        let http = response as? HTTPURLResponse
        if http?.statusCode == 304 { return .unchanged }
        if let http, !(200..<300).contains(http.statusCode) { throw TVError.http(http.statusCode) }
        let feed = try JSONDecoder().decode(Feed.self, from: data)
        return .changed(feed, MessageFeed.Validator(etag: http?.value(forHTTPHeaderField: "ETag"),
                                                    lastModified: http?.value(forHTTPHeaderField: "Last-Modified")))
    }
}
