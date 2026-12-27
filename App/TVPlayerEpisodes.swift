#if os(tvOS)
import SwiftUI
import LumaBoxCore

/// The Apple TV player's 选集: a tab of the info panel (swipe down), as in the TV app. The lines (线路) in a row, and
/// under them the chosen line's episodes, the one playing marked and focused first. Choosing one plays it in the same
/// player. Drawn like the Danmaku tab beside it: white plates on a dark panel, no glass over the moving picture.
struct TVPlayerEpisodesPanel: View {
    let channel: Channel
    @Environment(Store.self) private var store
    @State private var selectedFlag: String?
    @FocusState private var focus: Focus?
    /// The show's TMDB match, as the details page kept it: the episodes' stills.
    @State private var tmdb = TMDBLookup()
    /// Settings › Playback: leave the fast lines out of the line picker (#4447).
    @StoredSetting(PlaybackLineFilter.hideFastKey) private var hideFastLines = false

    private enum Focus: Hashable { case line(String), episode(Episode.ID) }

    /// The episode playing now: the next one may have started by itself while the panel was open.
    private var playing: Channel {
        store.playing.flatMap {
            $0.url.scheme == DownloadLibrary.scheme || store.catalog(for: $0) != nil ? $0 : nil
        } ?? channel
    }

    var body: some View {
        Group {
            if playing.url.scheme == DownloadLibrary.scheme {
                let items = DownloadLibrary.shared.completedEpisodes(inShowOf: playing.url)
                if items.count > 1 { cachedContent(items) } else { Color.clear }
            } else if let catalog = store.catalog(for: playing) {
                content(catalog).task(id: catalog.video.id) {
                    guard TMDBLookup.applies(to: catalog.client.site) else { return }
                    _ = await tmdb.prepare(key: TMDBMatchStore.key(source: catalog.client.site.key, video: catalog.video.id))
                }
            } else { Color.clear }
        }
        .tvPlayerStrip()
    }

    private func cachedContent(_ allItems: [DownloadItem]) -> some View {
        let current = allItems.first { $0.id == playing.url.host() }
        var seen = Set<String>()
        let allFlags = allItems.map(\.source.flag).filter { seen.insert($0).inserted }
        let flags = PlaybackLineFilter.visible(allFlags, hideFast: hideFastLines)
        let flag = PlaybackLineFilter.preferredFlag(allFlags, current: selectedFlag ?? current?.source.flag, hideFast: hideFastLines) ?? ""
        let items = allItems.filter { $0.source.flag == flag }
        let target = items.first(where: { $0.id == current?.id }) ?? items.first
        let title = current?.title ?? playing.name
        return VStack(alignment: .leading, spacing: 14) {
            if flags.count > 1 {
                HStack(alignment: .center, spacing: 28) {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(title).font(.headline).lineLimit(1)
                        Text("\(items.count)").font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
                    }
                    .fixedSize()
                    lineChoices(flags, selected: flag, current: current?.source.flag)
                }
                .padding(.leading, 40)
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(title).font(.headline).lineLimit(1)
                    Text("\(items.count)").font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
                }
                .padding(.leading, 40)
            }
            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .top, spacing: 30) {
                        ForEach(items) { item in
                            let isCurrent = item.id == current?.id
                            Button {
                                guard !isCurrent else { return }
                                store.playing = store.savedChannel(item)
                            } label: {
                                TMDBEpisodeTile(name: EpisodeLabels.displayLabel(EpisodeRow.title(item.episode)), info: nil, detail: nil,
                                                current: isCurrent, loading: false, width: 250,
                                                backdrops: [item.poster].compactMap { $0 },
                                                backdropHeaders: item.posterHeaders, oneLine: true)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .tmdbCardButton()
                            .focused($focus, equals: .episode(item.id))
                            .id(item.id)
                            .accessibilityLabel(item.episode)
                            .accessibilityValue(item.source.flag)
                            .accessibilityAddTraits(isCurrent ? .isSelected : [])
                        }
                    }
                    .padding(.horizontal, 40).padding(.top, 10).padding(.bottom, 2)
                }
                .scrollClipDisabled()
                .focusSection()
                .onAppear { if let id = target?.id { proxy.scrollTo(id, anchor: .center) } }
                .onChange(of: flag) { _, _ in
                    if let first = target {
                        proxy.scrollTo(first.id, anchor: .leading)
                    }
                }
            }
        }
        .padding(.top, 16).padding(.bottom, 8)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .fixedSize(horizontal: false, vertical: true)
        .defaultFocus($focus, target.map { .episode($0.id) })
        .accessibilityIdentifier("player.episodes.panel")
    }

    private func lineChoices(_ flags: [String], selected: String, current: String?) -> some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                LazyHStack(spacing: 14) {
                    ForEach(flags, id: \.self) { line in
                        Button { selectedFlag = line } label: {
                            HStack(spacing: 8) {
                                if line == current { Image(systemName: "speaker.wave.2.fill").font(.caption) }
                                Text(line.isEmpty ? L10n.text("Play") : line).lineLimit(1)
                            }
                        }
                        .buttonStyle(TVEpisodePlateStyle(selected: line == selected, capsule: true))
                        .focused($focus, equals: .line(line))
                        .id(line)
                    }
                }
                .padding(.trailing, 48).padding(.vertical, 8)
            }
            .scrollClipDisabled()
            .focusSection()
            .onAppear { proxy.scrollTo(selected, anchor: .center) }
        }
    }

    /// The episodes' watched marks (#7263), from the playing title's history entry, once per list.
    private func watchMarks(_ items: [Episode]) -> EpisodeWatchMarks {
        let context = playing.historyContext
        let entry = context.flatMap { context in store.playbackHistory.entries.first { $0.id == context.id } }
        return EpisodeWatchMarks(entry: entry, in: items, playing: context)
    }

    private func content(_ catalog: PlaybackCatalog) -> some View {
        let episodes = catalog.video.episodes
        var seen = Set<String>()
        let allFlags = episodes.map(\.flag).filter { seen.insert($0).inserted }
        let flags = PlaybackLineFilter.visible(allFlags, hideFast: hideFastLines)
        let current = playing.historyContext?.episode(in: episodes)
        let flag = PlaybackLineFilter.preferredFlag(allFlags, current: selectedFlag ?? current?.flag, hideFast: hideFastLines) ?? ""
        let items = episodes.filter { $0.flag == flag }
        let target = items.first(where: { $0.id == current?.id }) ?? items.first
        let marks = watchMarks(items)
        let titles = Dictionary(items.map {
            ($0.id, EpisodeLabels.displayLabel(catalog.labels[$0.id] ?? EpisodeRow.title($0.name)))
        }, uniquingKeysWith: { first, _ in first })
        // Pictures, as on the details page: TMDB's stills, else the show's backdrops (or the cover) with the number.
        let stills = tmdb.episodes(items)
        let backdrops = tmdb.episodeBackdrops.isEmpty ? [catalog.video.poster].compactMap { $0 } : tmdb.episodeBackdrops
        let backdropHeaders = tmdb.episodeBackdrops.isEmpty ? catalog.video.posterHeaders : [:]
        return VStack(alignment: .leading, spacing: 14) {
            // The lines (线路), when there are several, beside the title: the tab is a compact strip, as in other players.
            if flags.count > 1 || store.episodeError != nil {
            HStack(alignment: .center, spacing: 28) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(catalog.video.name).font(.headline).lineLimit(1)
                    Text("\(items.count)").font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
                    if let error = store.episodeError {
                        Label(error, systemImage: "exclamationmark.triangle.fill").font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                .fixedSize()
                if flags.count > 1 {
                    ScrollViewReader { proxy in
                        ScrollView(.horizontal) {
                            LazyHStack(spacing: 14) {
                                ForEach(flags, id: \.self) { line in
                                    Button { selectedFlag = line } label: {
                                        HStack(spacing: 8) {
                                            if line == current?.flag { Image(systemName: "speaker.wave.2.fill").font(.caption) }
                                            Text(line.isEmpty ? L10n.text("Play") : line).lineLimit(1)
                                        }
                                    }
                                    .buttonStyle(TVEpisodePlateStyle(selected: line == flag, capsule: true))
                                    .focused($focus, equals: .line(line))
                                    .id(line)
                                }
                            }
                            .padding(.trailing, 48).padding(.vertical, 8)
                        }
                        .scrollClipDisabled()
                        // Up and Down move between the rows from anywhere, not only to a button straight above or below.
                        .focusSection()
                        .onAppear { proxy.scrollTo(flag, anchor: .center) }
                    }
                }
            }
            .padding(.leading, 40)
            }
            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .top, spacing: 30) {
                        ForEach(items) { episode in
                            let isCurrent = episode.id == current?.id
                            Button {
                                guard !isCurrent else { return }
                                store.selectEpisode(episode, from: playing)
                            } label: {
                                TMDBEpisodeTile(name: titles[episode.id] ?? episode.name, info: stills[episode.id], detail: catalog.details[episode.id],
                                                current: isCurrent, loading: store.resolvingEpisode?.id == episode.id, width: 250,
                                                backdrops: backdrops, backdropHeaders: backdropHeaders, oneLine: true, watch: marks.state(episode.id))
                                    // Its whole 16:9 picture: the panel's height otherwise squeezed it to a stamp.
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .tmdbCardButton()
                            .focused($focus, equals: .episode(episode.id))
                            .id(episode.id)
                            .accessibilityLabel(episode.name)
                            .accessibilityAddTraits(isCurrent ? .isSelected : [])
                        }
                    }
                    .padding(.horizontal, 40).padding(.top, 10).padding(.bottom, 2)
                }
                .scrollClipDisabled()
                .focusSection()
                .onAppear { if let id = target?.id { proxy.scrollTo(id, anchor: .center) } }
                .onChange(of: flag) { _, _ in
                    if let first = target { proxy.scrollTo(first.id, anchor: .leading) }
                }
            }
        }
        .padding(.top, 16).padding(.bottom, 8)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .fixedSize(horizontal: false, vertical: true)
        .defaultFocus($focus, target.map { .episode($0.id) })
        .accessibilityIdentifier("player.episodes.panel")
    }
}

extension View {
    /// A tab of the Apple TV player's info panel as one Liquid Glass strip over the picture.
    func tvPlayerStrip() -> some View { modifier(TVPlayerStrip()) }
}

private struct TVPlayerStrip: ViewModifier {
    /// The width the rows are laid out at, never none: AVKit first lays the panel out without a width, and on an Apple TV a
    /// row that began that way stayed at none, so it showed no tile and jumped from one to the next (#8737). Until the
    /// panel has its own width, the screen's inside AVKit's margins.
    @State private var width = UIScreen.main.bounds.width - 160
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 32, style: .continuous)
        content
            .frame(width: width)
            .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { if $0 > 0 { width = $0 } }
            .glassSurface(.regular, in: shape)
            // The row scrolls under the glass's edges, not past them.
            .clipShape(shape)
    }
}

/// A line or an episode: a quiet plate, the chosen one brighter, the focused one white with black text.
struct TVEpisodePlateStyle: ButtonStyle {
    let selected: Bool
    let capsule: Bool
    func makeBody(configuration: Configuration) -> some View { Plate(configuration: configuration, selected: selected, capsule: capsule) }
    private struct Plate: View {
        let configuration: ButtonStyleConfiguration
        let selected: Bool
        let capsule: Bool
        @Environment(\.isFocused) private var focused
        var body: some View {
            let shape = RoundedRectangle(cornerRadius: capsule ? 40 : 16, style: .continuous)
            configuration.label
                .font(capsule ? .system(size: 26, weight: .medium) : nil)
                .foregroundStyle(focused ? Color.black : Color.white)
                .tint(focused ? .black : .white)
                .padding(.horizontal, capsule ? 30 : 20).padding(.vertical, capsule ? 12 : 0)
                .background {
                    shape.fill(focused ? Color.white : Color.white.opacity(selected ? 0.32 : 0.12))
                }
                .scaleEffect(focused ? (configuration.isPressed ? 1.02 : 1.08) : 1)
                .shadow(color: .black.opacity(focused ? 0.35 : 0), radius: 14, y: 8)
                .animation(.easeOut(duration: 0.18), value: focused)
        }
    }
}
/// The info panel's Channel List (#1010): the list the live channel was picked from, a group at a time, as a strip over
/// the picture like the Episodes tab.
#endif
