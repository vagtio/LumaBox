import SwiftUI
import LumaBoxCore
import AVFoundation
import LumaBoxCore

struct DiscoverDetailView: View {
    let item: TMDBCatalog.Item
    var body: some View { EmptyView() }
}

struct ChannelCard: View {
    let channel: Channel
    var showsStatus = false
    var action: (Channel) -> Void = { _ in }
    init(channel: Channel, showsStatus: Bool = false, action: @escaping (Channel) -> Void = { _ in }) {
        self.channel = channel; self.showsStatus = showsStatus; self.action = action
    }
    var body: some View { EmptyView() }
}

struct CloudComicLibrariesShelf: View {
    init(libraries: Any = ()) {}
    var body: some View { EmptyView() }
}

extension Store {
    var liveSources: [LiveSource] { [] }
    func watch(_ channel: Channel, in lineup: LiveLineup, guide: Any? = nil, source: LiveSource? = nil) {}
}
