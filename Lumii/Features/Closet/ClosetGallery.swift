import SwiftUI

/// The closet as a set of objects laid out on paper, rather than a list of names.
///
/// Mariam asked to browse by garment photograph. Two things shape how this is
/// built, and both are constraints rather than preferences:
///
/// **It must not become a generic flat-card grid.** `ui-direction.md` is
/// explicit about that, so a tile is a sheet of paper with a soft offset
/// shadow, the piece printed on it, and its name set beneath in the way a
/// caption sits under a plate — not a rounded rectangle with a label centred
/// inside it.
///
/// **Most closets it shows have no photographs at all.** The 26-piece sample
/// closet has none and never will, so the placeholder is not the degraded
/// case, it is the common one. `ClosetTileArt` decides what stands in; this
/// draws it with the same care as a photograph, because a first run that looks
/// broken is a first run.
struct ClosetGallery: View {
    @Environment(\.lumiiTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let pieces: [ClosetItem]
    let isSample: Bool
    let select: (ClosetItem) -> Void

    /// Two across at ordinary sizes, one at accessibility sizes.
    ///
    /// A fixed column count is what breaks a grid at AX5: the tile keeps its
    /// share of the width while the name under it needs three times as much,
    /// so either the name truncates or the row overflows the phone. Dropping to
    /// one column gives the words the whole width, which is the only thing that
    /// actually works — a garment nobody can read the name of is not browsable
    /// by picture either.
    private var columns: [GridItem] {
        let count = dynamicTypeSize.isAccessibilitySize ? 1 : 2
        return Array(repeating: GridItem(.flexible(), spacing: LumiiSpace.md), count: count)
    }

    var body: some View {
        LazyVGrid(columns: columns, spacing: LumiiSpace.lg) {
            ForEach(pieces) { piece in
                Button {
                    select(piece)
                } label: {
                    ClosetGalleryTile(piece: piece, isSample: isSample)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// One garment, printed.
struct ClosetGalleryTile: View {
    @Environment(\.lumiiTheme) private var theme

    let piece: ClosetItem
    let isSample: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.xs) {
            plate

            VStack(alignment: .leading, spacing: LumiiSpace.hair) {
                Text(piece.name)
                    .lumiiFont(.headline)
                    .foregroundStyle(theme.textPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                // The availability sentence survives the move from row to
                // tile. A piece in the laundry is not hidden and is not greyed
                // into meaninglessness — it says what it is doing, and that
                // rule does not weaken because the piece got a picture.
                if let reason = piece.unavailabilityExplanation {
                    Label {
                        Text(reason)
                            .lumiiFont(.caption)
                            .foregroundStyle(theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    } icon: {
                        Image(systemName: "clock")
                            .lumiiSymbol(.eyebrow)
                            .foregroundStyle(theme.caution)
                    }
                } else {
                    Text("ready to wear")
                        .lumiiFont(.caption)
                        .foregroundStyle(theme.success)
                }

                if isSample {
                    Text("sample piece — not yours")
                        .lumiiFont(.caption)
                        .foregroundStyle(theme.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(ClosetTileArt.accessibilitySentence(for: piece, isSample: isSample))
        .accessibilityHint("opens this piece")
        .accessibilityAddTraits(.isButton)
    }

    /// The piece itself, on stock.
    ///
    /// A fixed 4:5 aspect ratio, so a wall of garments lines up the way a
    /// contact sheet does and the eye can compare them. Photographs are filled
    /// and cropped rather than fitted: a letterboxed photo with paper showing
    /// through on two sides reads as a mistake.
    private var plate: some View {
        ZStack {
            RoundedRectangle(cornerRadius: LumiiRadius.md, style: .continuous)
                .fill(hasPhotograph ? theme.raised : theme.sunken)

            content
        }
        .aspectRatio(4.0 / 5.0, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: LumiiRadius.md, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: LumiiRadius.md, style: .continuous)
                .strokeBorder(theme.paperEdge, lineWidth: 1)
        }
        .lumiiElevation(.resting)
    }

    @ViewBuilder
    private var content: some View {
        switch ClosetTileArt.art(for: piece) {
        case .photograph(let reference):
            GarmentPhotograph(reference: reference, fallback: fallbackMark)
        case .swatches(let colours):
            ColourPlate(colours: colours)
        case .categoryMark(let category):
            fallbackMark(for: category)
        }
    }

    /// Not a grey box with a camera glyph. A camera glyph says "something is
    /// missing here" about a closet that is working exactly as intended — most
    /// pieces have no photograph and do not need one.
    private func fallbackMark(for category: ClosetCategory) -> some View {
        Image(systemName: ClosetTileArt.symbolName(for: category))
            .lumiiSymbol(.display, weight: .light)
            .foregroundStyle(theme.textTertiary)
    }

    /// Whether this piece is printed or blank stock.
    ///
    /// The two are drawn on different paper — lifted stock for a photograph,
    /// recessed for a mark. Found by looking: the first version drew every
    /// plate on the same raised stock with the mark at 45% of an already-quiet
    /// tertiary ink, and the whole sample closet read as a wall of blank
    /// cards rather than as garments Lumii knows about but has not been shown.
    ///
    /// It is decoration, not meaning — the name, the shelf, and the
    /// availability are all written in words on the tile, and the VoiceOver
    /// sentence says "no photo yet" outright, so nothing here rides on
    /// somebody noticing a change of paper.
    private var hasPhotograph: Bool {
        if case .photograph = ClosetTileArt.art(for: piece) { return true }
        return false
    }

    private func fallbackMark() -> some View {
        fallbackMark(for: piece.category)
    }
}

/// The colours Lumii measured off the garment, as bands of dyed paper.
///
/// Read as the piece's own colour rather than as a chart: the dominant colour
/// takes most of the plate and the others sit beneath it, in proportion, the
/// way a swatch card is made up. Every colour here has a measured value behind
/// it — `ClosetTileArt` filters out named-only colours, so nothing on this
/// plate is a guess.
private struct ColourPlate: View {
    @Environment(\.lumiiTheme) private var theme
    let colours: [GarmentColor]

    var body: some View {
        GeometryReader { proxy in
            VStack(spacing: 0) {
                ForEach(Array(colours.enumerated()), id: \.offset) { index, colour in
                    (colour.swatchColor ?? theme.sunken)
                        .frame(height: proxy.size.height * share(at: index))
                }
            }
        }
    }

    /// The first colour takes the lion's share. With one colour that is the
    /// whole plate; with three it is a half over two quarters.
    private func share(at index: Int) -> CGFloat {
        guard colours.count > 1 else { return 1 }
        let remainder = 1.0 / CGFloat(colours.count)
        return index == 0 ? 1 - remainder * CGFloat(colours.count - 1) : remainder
    }
}

/// A garment photograph, loaded from the local store.
///
/// Loading is off the main actor and cached for the life of the view, because
/// a grid that decodes a dozen JPEGs synchronously while someone scrolls is a
/// grid that stutters — and the Doherty threshold applies to scrolling as much
/// as to answers.
///
/// A file that has gone missing is not an error state to shout about. It is
/// drawn as the piece's category mark, exactly as if there had never been a
/// photograph, because from the person's point of view that is now true.
private struct GarmentPhotograph<Fallback: View>: View {
    let reference: LocalImageReference
    @ViewBuilder let fallback: () -> Fallback

    @State private var image: UIImage?
    @State private var hasTried = false

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else if hasTried {
                fallback()
            } else {
                Color.clear
            }
        }
        .task(id: reference.id) { await load() }
    }

    private func load() async {
        let store = LocalMediaStore.garments()
        let decoded = await Task.detached(priority: .userInitiated) { () -> UIImage? in
            guard let data = store.data(for: reference) else { return nil }
            return UIImage(data: data)
        }.value
        image = decoded
        hasTried = true
    }
}
