import SwiftUI
import LumaBoxCore

@MainActor enum MangaRepositoryInstalls {
    static func isInstalled(_ entry: MangaRepositoryEntry, in store: MangaStore) -> Bool { false }
    static func remove(_ entry: MangaRepositoryEntry, from store: MangaStore) async {}
}

enum MangaOptionRows {
    static func defaults(_ options: [MangaSourceInfo.Option]) -> [String] { options.map(\.defaultOptionValue) }
}

struct MangaDetailView: View {
    let comic: MangaComic
    var continuesReading = false
    var body: some View { EmptyView() }
}

struct MangaView: View {
    var body: some View { EmptyView() }
}

struct MangaRepositoryView: View {
    let url: URL
    var body: some View { EmptyView() }
}

struct MangaSourcesView: View {
    var body: some View { EmptyView() }
}

struct ComicDownloadsView: View {
    var embedded = false
    var body: some View { EmptyView() }
}

struct MangaPageBackground: View {
    let image: Any?
    init(image: Any? = nil) { self.image = image }
    var body: some View { EmptyView() }
}

struct ReaderBarsInTitleBar: ViewModifier {
    func body(content: Content) -> some View { content }
}

struct ReadingSpeedPanel: View {
    @Binding var pagesPerMinute: Double
    let range: ClosedRange<Double>
    var body: some View { EmptyView() }
}
