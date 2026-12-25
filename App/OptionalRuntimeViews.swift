#if os(macOS)
import SwiftUI
import LumaBoxCore

/// Settings › Optional Runtimes: install or remove the JavaScript / Python spider runtimes on demand.
struct OptionalRuntimeSettingsSection: View {
    @State private var runtimes = OptionalRuntimeManager.shared

    var body: some View {
        Section {
            ForEach(ScriptRuntimeKind.allCases) { kind in
                HStack(spacing: 10) {
                    FormLabel(symbol: kind == .javascript ? "curlybraces" : "terminal",
                              tint: kind == .javascript ? .orange : .blue,
                              title: kind.title, subtitle: subtitle(kind))
                    Spacer(minLength: 8)
                    if runtimes.installing.contains(kind) {
                        ProgressView().controlSize(.small)
                    } else if runtimes.installed.contains(kind) {
                        Button(L10n.text("Remove")) { runtimes.remove(kind) }
                            .buttonStyle(.borderless)
                    } else {
                        Button(L10n.text("Install")) { runtimes.install(kind) }
                            .buttonStyle(.borderless)
                    }
                }
            }
        } header: {
            Text(L10n.text("Optional Runtimes"))
        } footer: {
            Text(L10n.text("JavaScript and Python spider sources use this Mac's Node.js or Python 3.12 when available, otherwise the official runtime is downloaded. Not needed for JAR or CMS sources."))
        }
    }

    private func subtitle(_ kind: ScriptRuntimeKind) -> String {
        if let message = runtimes.messages[kind] { return message }
        if runtimes.installed.contains(kind) { return L10n.text("Installed") }
        return L10n.text("About %@ to download", kind.approximateSize)
    }
}

/// Asks to install a missing runtime the first time a JS/Python source needs it.
struct OptionalRuntimePromptModifier: ViewModifier {
    @State private var runtimes = OptionalRuntimeManager.shared
    private var shown: Binding<Bool> {
        Binding(get: { runtimes.pendingPrompt != nil }, set: { if !$0 { runtimes.pendingPrompt = nil } })
    }

    func body(content: Content) -> some View {
        content.alert(L10n.text("Install Runtime"), isPresented: shown, presenting: runtimes.pendingPrompt) { kind in
            Button(L10n.text("Install")) {
                runtimes.pendingPrompt = nil
                runtimes.install(kind)
            }
            Button(L10n.text("Cancel"), role: .cancel) { runtimes.pendingPrompt = nil }
        } message: { kind in
            Text(L10n.text("This source needs the %@ (about %@). Install it now? It is kept in Application Support and can be removed in Settings.", kind.title, kind.approximateSize))
        }
    }
}

extension View {
    func optionalRuntimePrompt() -> some View { modifier(OptionalRuntimePromptModifier()) }
}
#endif
