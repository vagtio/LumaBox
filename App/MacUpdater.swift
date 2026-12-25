#if os(macOS)
import Foundation
import Observation

/// Lite build: the in-place Sparkle updater is removed. Updates still show in the release sheet and open the
/// download page, but nothing replaces the app behind the user's back.
@MainActor @Observable final class MacUpdater {
    enum Phase: Equatable {
        case idle
        case checking
        case downloading(received: UInt64, expected: UInt64)
        case preparing
        case ready
        case installing
        case failed(String)
    }

    private(set) var phase: Phase = .idle
    var automaticallyInstalls = false
    var canCancel: Bool { false }
    var closeSheet: (() -> Void)?

    static func make(defaults: UserDefaults = .standard) -> MacUpdater? { nil }

    func install() {}
    func cancel() {}
    func clearFailure() {
        if case .failed = phase { phase = .idle }
    }
}
#endif
