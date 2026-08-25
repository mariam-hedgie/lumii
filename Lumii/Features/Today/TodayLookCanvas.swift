import SwiftUI

/// The look itself, as the centre of the screen.
///
/// A flat lay on paper rather than a grid of database rows: the main garments
/// are laid out large and slightly off the baseline from each other, the
/// supporting pieces sit beneath at a smaller scale, and every one of them is
/// tappable. Nothing surrounds the look with permanent controls — the strip
/// that explains a piece only exists once a piece has been tapped.
struct TodayLookCanvas: View {
    @Environment(\.lumiiTheme) private var theme

    let pieces: [TodaySession.WornPiece]
    let selectedLayerID: UUID?
    let onSelect: (UUID) -> Void

    private var hero: [TodaySession.WornPiece] {
        pieces.filter { $0.slot == .mainGarment }
    }

    private var supporting: [TodaySession.WornPiece] {
        pieces.filter { $0.slot != .mainGarment }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.lg) {
            HStack(alignment: .top, spacing: LumiiSpace.md) {
                ForEach(Array(hero.enumerated()), id: \.element.id) { index, piece in
                    TodayPieceTile(
                        piece: piece,
                        scale: .hero,
                        isSelected: piece.layerID == selectedLayerID,
                        onTap: { onSelect(piece.layerID) }
                    )
                    // A flat lay is arranged by hand, not snapped to a grid.
                    .padding(.top, index.isMultiple(of: 2) ? 0 : LumiiSpace.lg)
                }
            }

            if !supporting.isEmpty {
                LumiiFlowLayout(spacing: LumiiSpace.md, lineSpacing: LumiiSpace.md) {
                    ForEach(supporting) { piece in
                        TodayPieceTile(
                            piece: piece,
                            scale: .supporting,
                            isSelected: piece.layerID == selectedLayerID,
                            onTap: { onSelect(piece.layerID) }
                        )
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// One garment resting on the page.
struct TodayPieceTile: View {
    @Environment(\.lumiiTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    enum Scale {
        case hero
        case supporting

        var width: CGFloat? { self == .hero ? nil : 96 }
        var height: CGFloat { self == .hero ? 172 : 84 }
    }

    let piece: TodaySession.WornPiece
    let scale: Scale
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.xs) {
            Button(action: onTap) {
                artwork
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(piece.item.name), \(piece.label)")
            .accessibilityHint("Shows what this piece is doing in the look")
            .accessibilityAddTraits(isSelected ? [.isSelected] : [])

            // The caption is the garment's name, set the way a catalogue sets
            // one. It stays a real piece of text on the page — and therefore
            // real text to a screen reader and to a test — rather than being
            // folded into the button above it.
            VStack(alignment: .leading, spacing: 0) {
                Text(piece.item.name)
                    .lumiiFont(scale == .hero ? .headline : .caption)
                    .foregroundStyle(theme.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                Text(piece.isPreviewed ? "trying on \u{00B7} \(piece.label)" : piece.label)
                    .lumiiFont(.caption)
                    .foregroundStyle(piece.isPreviewed ? theme.accentColor : theme.textTertiary)
                    .lineLimit(1)
            }
        }
        .frame(width: scale.width, alignment: .leading)
        .frame(maxWidth: scale == .hero ? .infinity : nil, alignment: .leading)
    }

    private var artwork: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: LumiiRadius.sm, style: .continuous)
                .fill(piece.isPreviewed ? theme.accentWash : theme.surface)

            RoundedRectangle(cornerRadius: LumiiRadius.sm, style: .continuous)
                .strokeBorder(borderColour, lineWidth: isSelected || piece.isPreviewed ? 1.5 : 1)

            Image(systemName: symbolName)
                .font(.system(size: scale == .hero ? 40 : 22, weight: .light))
                .foregroundStyle(theme.textTertiary.opacity(0.5))
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            Text(piece.item.category.displayName)
                .lumiiFont(.eyebrow)
                .foregroundStyle(theme.textTertiary)
                .padding(LumiiSpace.xs)
        }
        .frame(height: scale.height)
        .frame(maxWidth: .infinity)
        .contentShape(RoundedRectangle(cornerRadius: LumiiRadius.sm, style: .continuous))
        .lumiiElevation(isSelected || piece.isPreviewed ? .lifted : .resting)
        .lumiiAnimation(.settle, value: piece.item.id)
    }

    private var borderColour: Color {
        if piece.isPreviewed { return theme.accentColor }
        if isSelected { return theme.accentEdge }
        return theme.paperEdge
    }

    /// A category glyph, not a picture of the garment. It never claims to show
    /// what the piece actually looks like.
    private var symbolName: String {
        switch piece.item.category {
        case .foundation: "circle.dashed"
        case .top: "tshirt"
        case .bottom: "rectangle.portrait"
        case .dress: "rectangle.portrait.and.arrow.right"
        case .layer: "square.on.square"
        case .outerwear: "square.stack.3d.up"
        case .shoes: "shoe"
        case .accessory: "sparkle"
        case .practical: "umbrella"
        }
    }
}
