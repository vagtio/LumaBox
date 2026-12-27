import SwiftUI
import LumaBoxCore

struct NovelReading: Identifiable {
    let book: NovelBook
    let chapters: [NovelChapter]
    var chapter: Int
    var position: Double
    var id: String { book.id }
}

@MainActor @Observable final class NovelReaderModel {
    let book: NovelBook
    var currentChapter = 0
    init(book: NovelBook) { self.book = book }
    func previous(_ chapter: Int) -> Int? { nil }
    func next(_ chapter: Int) -> Int? { nil }
    func load(_ chapter: Int) async throws -> NovelContent { throw CancellationError() }
    func title(of chapter: Int) -> String { "" }
}

struct NovelDetailView: View {
    let book: NovelBook
    var alternatives: [NovelBook] = []
    var continuesReading = false
    var body: some View { EmptyView() }
}

struct NovelReaderView: View {
    let reading: NovelReading
    var body: some View { EmptyView() }
}

struct NovelView: View {
    var body: some View { EmptyView() }
}

struct NovelListView: View {
    let url: URL
    var body: some View { EmptyView() }
}

struct NovelSourcesView: View {
    var body: some View { EmptyView() }
}

extension View {
    @ViewBuilder func tvFullScreen<Content: View>(isPresented: Binding<Bool>, onDismiss: (() -> Void)? = nil,
                                                  @ViewBuilder content: @escaping () -> Content) -> some View {
        #if os(tvOS)
        fullScreenCover(isPresented: isPresented, onDismiss: onDismiss, content: content)
        #else
        sheet(isPresented: isPresented, onDismiss: onDismiss, content: content)
        #endif
    }
}
