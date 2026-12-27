import SwiftUI
import LumaBoxCore
import CoreGraphics

enum AudienceFaces {
    static let key = "audience.showFaces"
    static let titlePageKey = "audience.showFacesOnTitlePages"
}

struct AudienceProfileView: View {
    let id: String
    let person: Audience.Person
    var body: some View { EmptyView() }
}

struct AudienceAvatar: View {
    let person: Audience.Person
    var size: CGFloat = 36
    init(person: Audience.Person, size: CGFloat = 36) { self.person = person; self.size = size }
    static func tierStyle(_ person: Audience.Person) -> AnyShapeStyle? { nil }
    var body: some View { EmptyView() }
}

struct AudienceCoverBadge: View {
    let work: String
    var size: CGFloat = 20
    init(work: String, size: CGFloat = 20) { self.work = work; self.size = size }
    var body: some View { EmptyView() }
}

struct AudienceStack: View {
    let summary: Audience.Summary
    let size: CGFloat
    let ring: Color
    let shadow: Bool
    var body: some View { EmptyView() }
}

let audienceLineupsVisible = false

enum ShareCardArt {
    static func qr(_ link: URL) -> CGImage? { nil }
}

final class WatchAudienceReporter: @unchecked Sendable {
    static let shared = WatchAudienceReporter()
    static let minimumProgress: Double = 2
    func report(_ playback: Any?, progress: Double, final: Bool) {}
}

struct FestivalShelf: View {
    init(gutter: CGFloat = 0) {}
    var body: some View { EmptyView() }
}

extension View {
    func festivalCelebration() -> some View { self }
}

struct HolidayThemesGroup: View {
    var body: some View { EmptyView() }
}

struct FestivalOrnaments: View {
    init<T>(style: T, dark: Bool) {}
    var body: some View { EmptyView() }
}

struct FestivalSectionPage: View {
    var body: some View { EmptyView() }
}

struct FeedView: View {
    var body: some View { EmptyView() }
}

struct FeedReaderView: View {
    init(article: Any, feedTitle: String) {}
    var body: some View { EmptyView() }
}

extension Audience.Person {
    static var me: Audience.Person? { nil }
}


enum FestivalPlacement: String, CaseIterable, Identifiable {
    case first, last, watchNow
    var id: String { rawValue }
}

enum FestivalFeed {
    enum Style: Sendable { case christmas, newYear, springFestival }
}

@MainActor @Observable final class Festivals {
    static let shared = Festivals()
    var tab: FestivalPlacement? { nil }
    func drawsOrnaments(_ theme: ColorTheme) -> Bool { false }
    func placing(_ sections: [AppSection]) -> [AppSection] { sections }
    #if os(iOS)
    func placing(_ tabs: PhoneTabs) -> PhoneTabs { tabs }
    #endif
}
