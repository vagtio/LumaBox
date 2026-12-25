import SwiftUI
import LumaBoxCore

/// On the Mac, pointer hover over a search result starts its detail request after a short beat, so clicking it
/// finds the answer in flight or cached. The detail page shares the same request (`DetailPrefetch`).
struct DetailHoverPrefetch: ViewModifier {
    let video: Video?
    let client: CatalogClient?
    @State private var task: Task<Void, Never>?

    func body(content: Content) -> some View {
        #if os(macOS)
        content
            .onHover { inside in
                task?.cancel()
                task = nil
                guard inside, let video, let client else { return }
                task = Task {
                    try? await Task.sleep(for: .milliseconds(140))
                    guard !Task.isCancelled else { return }
                    await client.prefetchDetail(video.id)
                }
            }
            .onDisappear {
                task?.cancel()
                task = nil
            }
        #else
        content
        #endif
    }
}
