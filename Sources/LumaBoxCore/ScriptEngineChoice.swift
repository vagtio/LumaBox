#if os(macOS)
import Foundation

/// Remembers JavaScript sources whose script QuickJS could not run (Node-only APIs, unsupported syntax, an engine
/// timeout). They go straight to the Node host next time instead of paying a failed QuickJS attempt on every request.
actor ScriptEngineChoice {
    static let shared = ScriptEngineChoice()
    private var nodeOnly: Set<String> = []

    /// Site failures (HTTP/network/timeout/empty) happen on either engine, so Node would fail the same way and only
    /// add its startup; everything else is an engine limitation worth retrying on Node.
    nonisolated static func shouldFallBack(_ code: String) -> Bool {
        !["source_http", "source_network", "source_timeout", "source_empty", "cloud_login_required"].contains(code)
    }

    private static func key(siteKey: String, scriptURL: URL) -> String { scriptURL.absoluteString + "\n" + siteKey }

    func prefersQuickJS(siteKey: String, scriptURL: URL) -> Bool {
        !nodeOnly.contains(Self.key(siteKey: siteKey, scriptURL: scriptURL))
    }

    func fallBack(siteKey: String, scriptURL: URL) {
        if nodeOnly.count > 512 { nodeOnly.removeAll() }
        nodeOnly.insert(Self.key(siteKey: siteKey, scriptURL: scriptURL))
    }
}
#endif
