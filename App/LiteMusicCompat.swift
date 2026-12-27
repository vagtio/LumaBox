import SwiftUI
import LumaBoxCore

struct MusicDownloadsView: View {
    var embedded = false
    var body: some View { EmptyView() }
}

enum MusicLayout {
    static let rowSpacing: CGFloat = 8
    static let gap: CGFloat = 14
    static let art: CGFloat = 48
}
struct MusicTrackRow: View {
    let track: MusicTrack
    var showsFavoriteMark = true
    var action: () -> Void = {}
    init(track: MusicTrack, showsFavoriteMark: Bool = true, action: @escaping () -> Void = {}) {
        self.track = track; self.showsFavoriteMark = showsFavoriteMark; self.action = action
    }
    var body: some View { EmptyView() }
}

struct MusicArtwork: View {
    let url: URL?
    var size: CGFloat?
    var symbol = "music.note"
    init(url: URL?, size: CGFloat? = nil, symbol: String = "music.note") { self.url = url; self.size = size; self.symbol = symbol }
    var body: some View { EmptyView() }
}

struct MusicSheet<Content: View>: View {
    let title: String
    let symbol: String
    let content: Content
    init(title: String, symbol: String, @ViewBuilder content: () -> Content) {
        self.title = title; self.symbol = symbol; self.content = content()
    }
    var body: some View { EmptyView() }
}

struct MusicLikedView: View {
    static let title = L10n.text("Liked Songs")
    var body: some View { EmptyView() }
}

struct MusicMacNowPlaying: View {
    var body: some View { EmptyView() }
}

struct NowPlayingWindowChrome: View {
    let active: Bool
    let store: Store
    var body: some View { EmptyView() }
}

struct MusicMiniPlayerTrigger: View {
    var body: some View { EmptyView() }
}

struct MusicPlaylistToastHost: ViewModifier {
    let active: Bool
    var bottomPadding: CGFloat = 0
    func body(content: Content) -> some View { content }
}

extension View {
    func musicBar() -> some View { self }
    func musicPlayerInset() -> some View { self }
    func musicPlaylistPrompts(active: Bool = true) -> some View { self }
}

extension ScenePhase {
    var hidesApp: Bool { self != .active }
}

struct MusicPlaylistView: View {
    let id: String
    var body: some View { EmptyView() }
}

struct MusicCollectionView: View {
    let collection: MusicCollection
    var body: some View { EmptyView() }
}

struct MusicSourcePage: View {
    let source: MusicHomeSource
    var body: some View { EmptyView() }
}

struct SourceMediaKindMenu: View {
    let site: Site
    let origin: URL
    var body: some View { EmptyView() }
}

enum MusicSourceKind: String, CaseIterable, Identifiable {
    case order, channels, lx, extensions, spiders, servers, local
    var id: String { rawValue }
    static var shown: [MusicSourceKind] { allCases }
    var title: String { rawValue }
    var icon: String { "music.note" }
    var tint: Color { .pink }
}

struct MusicSourcesPage: View {
    let kind: MusicSourceKind
    var body: some View { EmptyView() }
}

enum MusicLXSourcesModel {
    static let note = ""
    static func detail(_ current: LXSource) -> String { "" }
    static func updateMessage<T>(_ value: T) -> String { "" }
}

struct MusicPlaylistPrompt: Identifiable {
    let id = UUID()
}

struct MusicView: View {
    var body: some View { EmptyView() }
}

struct MusicPlayerScreen: View {
    var body: some View { EmptyView() }
}

extension MusicTrackRow {
    init(track: MusicTrack, number: Int, action: @escaping () -> Void = {}) {
        self.init(track: track, action: action)
    }
}

enum MusicBrowseMetrics {
    static let cover: CGFloat = 164
    static let tileSpacing: CGFloat = 18
    static let sectionSpacing: CGFloat = 34
    static let headerSpacing: CGFloat = 10
    static let inset: CGFloat = 40
}

struct MusicSectionLink<Destination: View>: View {
    let title: String
    @ViewBuilder let destination: () -> Destination
    init(title: String, @ViewBuilder destination: @escaping () -> Destination) {
        self.title = title; self.destination = destination
    }
    var body: some View { EmptyView() }
}

struct MusicCollectionsPage: View {
    let title: String
    let collections: [MusicCollection]
    var body: some View { EmptyView() }
}

struct MusicCollectionLikeButton: View {
    let collection: MusicCollection
    var body: some View { EmptyView() }
}

struct MusicServerView: View {
    let serverID: String
    var body: some View { EmptyView() }
}

struct MusicLocalView: View {
    static let title = L10n.text("Local Music")
    var body: some View { EmptyView() }
}

struct MusicServerArtistView: View {
    let serverID: String
    let artistID: String?
    let name: String
    var body: some View { EmptyView() }
}

struct MusicLocalArtistView: View {
    let name: String
    var body: some View { EmptyView() }
}

final class MusicPlaylistToast: @unchecked Sendable {
    static let shared = MusicPlaylistToast()
    func show(_ message: String, symbol: String = "checkmark.circle.fill") {}
}

enum MusicTime {
    static func text(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded()))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

@MainActor final class MusicSkinAccess {
    static let shared = MusicSkinAccess()
    func opened() {}
    func closed() {}
}
