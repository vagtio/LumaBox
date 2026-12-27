import Foundation

public struct LiveSource: Identifiable, Codable, Hashable, Sendable {
    public let name: String
    public let url: URL
    public let headers: [String: String]
    public var id: String { name + "|" + url.absoluteString }
    public var isBuiltIn: Bool { false }
    public init(name: String, url: URL, headers: [String: String] = [:]) {
        self.name = name; self.url = url; self.headers = headers
    }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        url = try c.decodeIfPresent(URL.self, forKey: .url) ?? URL(string: "https://invalid.invalid")!
        headers = try c.decodeIfPresent([String: String].self, forKey: .headers) ?? [:]
    }
    private enum CodingKeys: String, CodingKey { case name, url, headers }
}

public struct LiveLineup: Sendable {
    public let title: String
    public let channels: [Channel]
    public init(title: String, channels: [Channel]) { self.title = title; self.channels = channels }
    public func position(of channel: Channel) -> Int? { channels.firstIndex(of: channel) }
}

public extension HTTPClient {
    func channels(_ source: LiveSource) async throws -> [Channel] { [] }
}
