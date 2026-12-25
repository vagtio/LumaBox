import SwiftUI
import LumaBoxCore

/// Messages the website publishes for the people using the app (`website/public/messages.json`), each
/// shown once in an alert. Unlike release notes they also reach App Store and TestFlight builds.
@MainActor @Observable final class Announcements {
    var current: MessageFeed.Message? { nil }
    var unread: [MessageFeed.Message] { [] }
    var all: [MessageFeed.Message] { [] }
    var hasReadMessages: Bool { false }
    init(defaults: UserDefaults = .standard, bundle: Bundle = .main) {}
    func check(force: Bool = false) async {}
    func dismiss() {}
    func clearReadMessages() {}
    func markAllRead() {}
}

extension View {
    /// Shows the next message in an alert, once nothing else is on screen.
    func announcementPresentation(_ announcements: Announcements, blocked: Bool) -> some View {
        modifier(AnnouncementAlert(announcements: announcements, blocked: blocked))
    }
}

private struct AnnouncementAlert: ViewModifier {
    let announcements: Announcements
    let blocked: Bool
    /// True a moment after nothing else is on screen: an alert presented while a sheet (What's New after an
    /// update) is still closing never appears.
    @State private var settled = false
    @Environment(\.openURL) private var openURL

    func body(content: Content) -> some View {
        let message = announcements.current
        content.alert(message?.title.text() ?? "", isPresented: Binding(get: { settled && !blocked && message != nil }, set: { if !$0 { announcements.dismiss() } }),
                      presenting: message) { message in
            #if !os(tvOS)
            // Apple TV can't open web pages.
            if let link = message.link {
                Button(message.linkTitle?.text() ?? L10n.text("Learn More")) { openURL(link) }
            }
            #endif
            Button(L10n.text("OK"), role: .cancel) {}
        } message: { message in
            Text(message.body.text())
        }
        .task(id: blocked) {
            settled = false
            guard !blocked else { return }
            try? await Task.sleep(for: .milliseconds(700))
            if !Task.isCancelled { settled = true }
        }
    }
}

// MARK: Messages page

/// Every message the website has for this device. Opening it counts as reading them, so none pops up later.
struct MessagesView: View {
    @Environment(Announcements.self) private var announcements
    @Environment(\.openURL) private var openURL
    /// The messages that were unread when the page opened; they keep a dot while it is on screen.
    @State private var fresh: Set<String> = []
    @State private var confirmingClear = false

    var body: some View {
        let messages = announcements.all
        Group {
            if messages.isEmpty {
                EmptyResults(symbol: "megaphone", title: L10n.text("No Messages"),
                             message: L10n.text("News and notices from LumaBox appear here."), fills: true)
            } else {
                ScrollView {
                    VStack(spacing: 12) {
                        if announcements.hasReadMessages {
                            HStack {
                                Spacer()
                                Button(L10n.text("Clear Read Messages"), role: .destructive) { confirmingClear = true }
                                    .accessibilityIdentifier("messages.clearRead")
                            }
                        }
                        ForEach(messages) { card($0) }
                    }
                    .pageContainer()
                }
                .scrollIndicators(.hidden)
            }
        }
        #if os(iOS)
        .refreshable { await announcements.check(force: true); read() }
        #endif
        .screenBackdrop()
        .screenTitle(L10n.text("Messages"))
        .confirmationDialog(L10n.text("Clear read messages?"), isPresented: $confirmingClear, titleVisibility: .visible) {
            Button(L10n.text("Clear Read Messages"), role: .destructive) { announcements.clearReadMessages() }
            Button(L10n.text("Cancel"), role: .cancel) {}
        } message: {
            Text(L10n.text("Read messages are removed from this page. Unread messages stay."))
        }
        // Read at once, so a waiting message doesn't pop up over the page, and again after the check.
        .task { read(); await announcements.check(); read() }
    }

    private func read() {
        fresh.formUnion(announcements.unread.map(\.id))
        announcements.markAllRead()
    }

    private func card(_ message: MessageFeed.Message) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if fresh.contains(message.id) {
                    Circle().fill(Brand.accent).frame(width: 8, height: 8)
                        .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 1 }
                        .accessibilityLabel(L10n.text("New"))
                }
                Text(message.title.text()).font(.headline)
                Spacer(minLength: 8)
                if let date = message.start.flatMap(MessageFeed.Message.date) {
                    Text(date, format: .dateTime.month().day()).font(.footnote).foregroundStyle(.secondary)
                }
            }
            Text(message.body.text())
                .font(.subheadline).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            #if !os(tvOS)
            if let link = message.link {
                Button { openURL(link) } label: {
                    Label(message.linkTitle?.text() ?? L10n.text("Learn More"), systemImage: "arrow.up.right")
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.borderless)
                .padding(.top, 2)
            }
            #endif
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentPanel(cornerRadius: 22)
        .accessibilityElement(children: .contain)
    }
}
