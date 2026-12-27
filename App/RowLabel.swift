import SwiftUI

/// A row with a symbol tile, a title and an optional detail line: favourites, playlists and search results share it.
struct FileRowLabel: View {
    let symbol: String
    let tint: Color
    let title: String
    var subtitle: String = ""
    var chevron = false
    #if os(tvOS)
    private let tile: CGFloat = 56, glyph: CGFloat = 26, titleFont = Font.system(size: 29, weight: .medium), detailFont = Font.system(size: 23)
    #elseif os(macOS)
    private let tile: CGFloat = 26, glyph: CGFloat = 13, titleFont = Font.body, detailFont = Font.caption
    #else
    private let tile: CGFloat = 32, glyph: CGFloat = 15, titleFont = Font.body, detailFont = Font.caption
    #endif
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: glyph, weight: .semibold)).foregroundStyle(.white)
                .frame(width: tile, height: tile)
                .background(tint.gradient, in: RoundedRectangle(cornerRadius: tile * 0.26, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(titleFont).foregroundStyle(.primary).lineLimit(2).multilineTextAlignment(.leading)
                if !subtitle.isEmpty { Text(subtitle).font(detailFont).foregroundStyle(.secondary).lineLimit(1) }
            }
            Spacer(minLength: 8)
            #if !os(iOS)
            if chevron { Image(systemName: "chevron.right").font(detailFont.weight(.semibold)).foregroundStyle(.tertiary) }
            #endif
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}
