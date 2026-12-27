import SwiftUI
import AVFoundation
import LumaBoxCore

/// Shared layout metrics and controls kept for Watch Now, the source pages, music and festivals after the Discover page was removed.
enum DiscoverLayout {
    #if os(tvOS)
    static let gutter: CGFloat = 50
    static let spacing: CGFloat = 40
    static let posterWidth: CGFloat = 220
    static let landscapeWidth: CGFloat = 360
    static let personWidth: CGFloat = 160
    static let heading: CGFloat = 28
    static let headingHeight: CGFloat = 44
    static let caption: CGFloat = 28
    static let secondary: CGFloat = 24
    static let captionHeight: CGFloat = 70
    static func heroHeight(_ width: CGFloat) -> CGFloat { width * 0.46875 }
    #elseif os(macOS)
    static let gutter: CGFloat = 17
    static let spacing: CGFloat = 18
    static let posterWidth: CGFloat = 156
    static let landscapeWidth: CGFloat = 240
    static let personWidth: CGFloat = 110
    static let heading: CGFloat = 16
    static let headingHeight: CGFloat = 32
    static let caption: CGFloat = 14
    static let secondary: CGFloat = 12
    static let captionHeight: CGFloat = 50
    static func heroHeight(_ width: CGFloat) -> CGFloat { width < 600 ? width * 1.5 : min(720, width * 0.65) }
    #else
    static let gutter: CGFloat = 17
    static let spacing: CGFloat = 13
    static let posterWidth: CGFloat = 116
    static let landscapeWidth: CGFloat = 177
    static let personWidth: CGFloat = 83
    static let heading: CGFloat = 16
    static let headingHeight: CGFloat = 32
    static let caption: CGFloat = 13
    static let secondary: CGFloat = 11
    static let captionHeight: CGFloat = 46
    static func heroHeight(_ width: CGFloat) -> CGFloat { width < 600 ? width * 1.5 : min(720, width * 0.65) }
    #endif
    static var posterMiddle: CGFloat { posterWidth * 0.75 }
    static var landscapeMiddle: CGFloat { (landscapeWidth * 9 / 32).rounded() }
    static var personMiddle: CGFloat { personWidth / 2 }
}

struct DiscoverRail<Content: View>: View {
    var arrowCenter: CGFloat? = nil
    @ViewBuilder let content: Content
    var body: some View {
        #if os(macOS)
        ScrollStrip(leftLabel: "Previous", rightLabel: "Next", overlayArrows: true, arrowCenter: arrowCenter) { content }
        #else
        ScrollView(.horizontal) { content }.scrollIndicators(.hidden)
        #endif
    }
}

struct DiscoverButton<Label: View>: View {
    let action: () -> Void
    @ViewBuilder let label: Label
    @Environment(\.stripDrag) private var drag
    var body: some View { Button { if drag?.active != true { action() } } label: { label } }
}

struct DiscoverScrollKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

struct DiscoverScrollReader: ViewModifier {
    let space: String
    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 18, macOS 15, tvOS 18, *) {
            content
        } else {
            content.background {
                GeometryReader { geometry in
                    Color.clear.preference(key: DiscoverScrollKey.self, value: -geometry.frame(in: .named(space)).minY)
                }
            }
        }
    }
}

struct DiscoverScrollObserver: ViewModifier {
    let action: (CGFloat) -> Void
    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 18, macOS 15, tvOS 18, *) {
            content.onScrollGeometryChange(for: CGFloat.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top
            } action: { _, value in action(value) }
        } else {
            content.onPreferenceChange(DiscoverScrollKey.self) { action($0) }
        }
    }
}

struct DiscoverTile: View {
    let item: TMDBCatalog.Item
    var landscape = false
    var onDark = false
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Color.clear.aspectRatio(landscape ? 16.0 / 9 : 2.0 / 3, contentMode: .fit)
                .overlay { PosterImage(url: landscape ? item.backdrop ?? item.poster : item.poster) }
                .posterClip(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.primary.opacity(0.1), lineWidth: 0.5) }
                .overlay(alignment: .bottomLeading) { AudienceCoverBadge(work: item.key, size: landscape ? 18 : 20).padding(6) }
            VStack(alignment: .leading, spacing: 1) {
                Text(item.displayName).font(.system(size: DiscoverLayout.caption)).lineLimit(1)
                CatalogRatings(item: item, size: DiscoverLayout.secondary, compact: true,
                               facts: [item.year.map(String.init) ?? "", landscape ? item.genreNames : ""],
                               firstFactOnly: true,
                               factsColor: onDark ? .white.opacity(0.56) : .primary.opacity(0.56),
                               badgeColor: onDark ? .white.opacity(0.8) : .primary.opacity(0.8))
                    .frame(height: DiscoverLayout.secondary + 4, alignment: .leading)
            }.frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: DiscoverLayout.captionHeight)
        }
        .accessibilityElement(children: .combine)
    }
}

extension TMDBCatalog.Item {
    var genreNames: String { genreIDs.prefix(2).compactMap { DiscoverGenres.names[$0] }.map { L10n.text($0) }.joined(separator: " / ") }
}

enum DiscoverGenres {
    static func ids(for kind: TMDBCatalog.SearchKind) -> [Int] {
        kind == .tv ? [10759,16,35,80,99,18,10751,10762,9648,10763,10764,10765,10766,10767,10768,37]
            : [28,12,16,35,80,99,18,10751,14,36,27,10402,9648,10749,878,10770,53,10752,37]
    }

    static let names = [28: "Action", 12: "Adventure", 16: "Animation", 35: "Comedy", 80: "Crime", 99: "Documentary",
                        18: "Drama", 10751: "Family", 14: "Fantasy", 36: "Historical", 27: "Horror", 10402: "Music",
                        9648: "Mystery", 10749: "Romance", 878: "Science Fiction", 53: "Thriller", 10752: "War", 37: "Western",
                        10759: "Action & Adventure", 10762: "Kids", 10763: "News", 10764: "Reality", 10765: "Sci-Fi & Fantasy", 10767: "Talk", 10770: "TV Movie", 10766: "Soap", 10768: "War & Politics"]
}

extension TMDBMatch.SearchResult {
    var catalogItem: TMDBCatalog.Item {
        TMDBCatalog.Item(id: id, mediaType: mediaType, name: name, originalName: originalName ?? "", year: year,
                         overview: overview ?? "", poster: poster, backdrop: backdrop, rating: nil, genreIDs: [])
    }
}

extension TMDBMatch.Candidate {
    var catalogItem: TMDBCatalog.Item {
        TMDBCatalog.Item(id: id, mediaType: mediaType, name: name, originalName: originalName ?? "", year: year,
                         overview: overview ?? "", poster: poster, backdrop: nil, rating: nil, genreIDs: [])
    }
}

extension DoubanCatalog.Feed {
    var title: String {
        switch self {
        case .movies: L10n.text("Douban Hot Movies")
        case .television: L10n.text("Douban Hot Series")
        case .variety: L10n.text("Douban Hot Variety Shows")
        }
    }
}

extension DoubanCatalog.Item {
    var ratingValues: [RatingValue] {
        guard let rating, rating > 0 else { return [] }
        return [RatingValue(site: .douban, score: rating.formatted(.number.precision(.fractionLength(1))), name: L10n.text("Douban"))]
    }
}

enum DiscoverTitles {
    static func items(_ titles: some Collection<(type: TMDBMatch.MediaType, id: Int)>) async -> [TMDBCatalog.Item?] {
        let found = await withTaskGroup(of: (Int, TMDBCatalog.Item?).self) { group in
            for (position, title) in titles.enumerated() {
                group.addTask {
                    guard let value = try? await TMDBMatch.details(title.type, id: title.id, season: nil) else { return (position, nil) }
                    return (position, TMDBCatalog.Item(id: title.id, mediaType: title.type, name: value.name, originalName: value.originalName,
                                                       year: value.year, overview: value.overview, poster: value.poster,
                                                       backdrop: value.backdrop, rating: value.rating, genreIDs: [], date: value.date))
                }
            }
            var out = [TMDBCatalog.Item?](repeating: nil, count: titles.count)
            for await (position, item) in group where item?.poster != nil { out[position] = item }
            return out
        }
        return found
    }
}

extension TMDBCatalog.SearchKind {
    var title: String { L10n.text(self == .movie ? "Movies" : self == .tv ? "Catalog Series" : "People") }
}

extension TMDBCatalog.SearchFeed {
    var title: String { L10n.text(self == .day ? "Trending Today" : self == .week ? "Trending This Week" : "Popular") }
}

struct FilterChoiceButton: View {
    let title: String
    let selected: Bool
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        #if os(macOS)
        Button(action: action) {
            Text(title).font(.system(size: 13, weight: selected ? .semibold : .regular)).lineLimit(1).minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity).frame(height: 28)
                .foregroundStyle(selected ? Brand.onAccent : Color.primary)
                .background(selected ? AnyShapeStyle(Brand.accent) : AnyShapeStyle(.primary.opacity(0.08)), in: Capsule())
                .contentShape(Capsule())
        }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
        #else
        Button(action: action) {
            Text(title).font(.system(size: 15)).lineLimit(1).minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity).frame(height: 36)
                .foregroundStyle(selected ? (scheme == .dark ? Color.black : Color.white) : Color.primary)
                .background { if selected { Capsule().fill(Color.primary) } }
                .glassSurface(selected ? .identity : .regular, in: Capsule())
        }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
        #endif
    }
}

struct FilterChipLabel: View {
    let title: String
    var open = false
    var body: some View {
        #if os(macOS)
        HStack(spacing: 6) {
            Text(title).lineLimit(1)
            Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary)
        }
        .font(.system(size: 13)).padding(.horizontal, 12).frame(height: 30)
        .background(.primary.opacity(open ? 0.16 : 0.07), in: Capsule())
        .overlay { Capsule().strokeBorder(.primary.opacity(0.1), lineWidth: 0.5) }
        .contentShape(Capsule())
        #else
        HStack(spacing: 8) {
            Text(title).lineLimit(1)
            Image(systemName: "chevron.down").font(.system(size: 13, weight: .semibold))
        }.font(.system(size: 15)).padding(.horizontal, 14).frame(height: 38).glassSurface(.regular, in: Capsule())
        #endif
    }
}

struct DiscoverChipFlow: SwiftUI.Layout {
    var spacing: CGFloat = 8
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        rows(proposal.width ?? .infinity, subviews).size
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (index, point) in rows(bounds.width, subviews).points.enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + point.x, y: bounds.minY + point.y), proposal: .unspecified)
        }
    }
    private func rows(_ width: CGFloat, _ subviews: Subviews) -> (points: [CGPoint], size: CGSize) {
        var points: [CGPoint] = [], x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, widest: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width { x = 0; y += rowHeight + spacing; rowHeight = 0 }
            points.append(CGPoint(x: x, y: y))
            x += size.width + spacing; rowHeight = max(rowHeight, size.height); widest = max(widest, x - spacing)
        }
        return (points, CGSize(width: widest, height: y + rowHeight))
    }
}

enum MutedPreviewAudio {
    @MainActor static func prepare() {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        guard session.isOtherAudioPlaying, session.category != .ambient else { return }
        do { try session.setCategory(.ambient, mode: .default) }
        catch { Diagnostics.shared.failure("player", "preview audio session", error) }
        #endif
    }
}

extension View {
    @ViewBuilder func discoverFullBleed() -> some View {
        #if os(macOS)
        if #available(macOS 26, *) {
            ignoresSafeArea(edges: .top).backgroundExtensionEffect()
        } else {
            ignoresSafeArea(edges: .top)
        }
        #else
        ignoresSafeArea()
        #endif
    }

    func discoverSheetSize(width: CGFloat, height: CGFloat) -> some View {
        #if os(macOS)
        frame(minWidth: width * 0.8, idealWidth: width, minHeight: height * 0.8, idealHeight: height)
        #else
        self
        #endif
    }
}

enum DiscoverFollowing {
    static var today: String { AirSchedule.day(Date()) }
    static func dayName(_ date: String, today: String = today) -> String {
        if date == today { return L10n.text("Today") }
        if let start = AirSchedule.date(today), date == AirSchedule.day(start.addingTimeInterval(86_400)) { return L10n.text("Tomorrow") }
        guard let value = AirSchedule.date(date), let day = date.split(separator: "-").last.flatMap({ Int($0) }) else { return date }
        return "\(value.formatted(Date.FormatStyle(locale: Locale(identifier: L10n.resolvedLanguage())).weekday(.abbreviated))) \(day)"
    }
    static func monthDay(_ date: String) -> String { String(date.dropFirst(5)) }
    static func episodes(_ day: AirSchedule.Day) -> String { L10n.text("Episode %@", day.range) }
    static func caption(_ entry: AirSchedule.Upcoming, today: String = today) -> String {
        guard let day = entry.day else { return entry.schedule == nil ? " " : L10n.text("No upcoming episodes") }
        return "\(dayName(day.date, today: today)) · \(episodes(day))"
    }
    @MainActor static func unfavorite(_ id: Int, in store: Store) {
        withAnimation(.snappy(duration: 0.25)) { store.followedTitles.unfavorite(id) }
    }
}

struct LibraryScoresLine: View {
    let item: TMDBCatalog.Item
    let facts: [String]
    var factsColor = Color.primary.opacity(0.56)
    var keepsFacts = false
    var body: some View {
        CatalogRatings(item: item, size: DiscoverLayout.secondary, compact: true,
                       facts: facts.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }, factsColor: factsColor,
                       keepsFacts: keepsFacts)
            #if os(tvOS)
            .frame(minHeight: DiscoverLayout.secondary + 4)
            #else
            .frame(height: DiscoverLayout.secondary + 4)
            #endif
    }
}

extension FollowedShow {
    @MainActor var ratedItem: TMDBCatalog.Item { catalogItem.addingRatings(LibraryRatings.shared.ratings(.tv, id)) }
}

extension FollowedTitle {
    @MainActor var ratedItem: TMDBCatalog.Item { catalogItem.addingRatings(LibraryRatings.shared.ratings(.movie, id)) }
}

struct DiscoverFavoriteTile: View {
    let title: FollowedTitle
    var width: CGFloat = DiscoverLayout.posterWidth
    var body: some View {
        #if os(tvOS)
        VStack(spacing: 5) {
            PosterImage(url: title.poster).frame(width: width, height: width * 1.5)
                .coverOverlay(alignment: .bottomLeading, animated: true) { AudienceCoverBadge(work: title.key, size: 34).padding(12) }
            VStack(spacing: 0) {
                Text(ContentText.display(title.name)).font(.system(size: DiscoverLayout.caption))
                scores.font(.system(size: DiscoverLayout.secondary, weight: .medium))
                    .foregroundStyle(.white.opacity(0.5))
            }.lineLimit(1).cardCaption()
        }.frame(width: width)
        #else
        VStack(alignment: .leading, spacing: 0) {
            Color.clear.aspectRatio(2.0 / 3, contentMode: .fit)
                .overlay { PosterImage(url: title.poster) }
                .posterClip(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.primary.opacity(0.1), lineWidth: 0.5) }
                .overlay(alignment: .bottomLeading) { AudienceCoverBadge(work: title.key, size: 20).padding(6) }
            VStack(alignment: .leading, spacing: 1) {
                Text(ContentText.display(title.name)).font(.system(size: DiscoverLayout.caption)).lineLimit(1)
                scores.lineLimit(1)
                    .font(.system(size: DiscoverLayout.secondary, design: .rounded)).monospacedDigit()
                    .foregroundStyle(.primary.opacity(0.56))
            }.frame(maxWidth: .infinity, alignment: .leading).frame(height: DiscoverLayout.captionHeight)
        }
        .frame(width: width)
        .accessibilityElement(children: .combine)
        #endif
    }

    private var scores: some View {
        LibraryScoresLine(item: title.ratedItem, facts: [title.year.map(String.init) ?? ""], factsColor: .primary.opacity(0.56))
    }
}

struct DiscoverFavoriteLink<Label: View>: View {
    @Environment(Store.self) private var store
    let title: FollowedTitle
    @ViewBuilder let label: Label
    var body: some View {
        Button { store.searchVideos(title.name) } label: { label }
        #if os(tvOS)
        .cardButton()
        #else
        .tmdbCardButton()
        #endif
        .contextMenu {
            Button(role: .destructive) { DiscoverFollowing.unfavorite(title.id, in: store) } label: {
                SwiftUI.Label(L10n.text("Remove from Favorites"), menuIcon: "star.slash")
            }
        }
        .accessibilityIdentifier("discover.favorites.\(title.id)")
    }
}
