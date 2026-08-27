import Foundation

/// What a garment shows when the closet is browsed by picture rather than by name.
///
/// This is a decision, not a view, so it can be tested without a screen. The
/// decision matters more than it looks: **most closets Lumii shows have no
/// photographs in them at all.** The 26-piece sample closet ships without any
/// and never will have any — it is fictional, so a photograph would be a lie —
/// and every piece added before Wave 6 was captured by a screen that read the
/// colour off the photo and then let the photo go.
///
/// So the placeholder is half the design rather than an afterthought, and it
/// has to degrade twice: to the garment's own measured colours, and then to a
/// mark for its category. Never to a grey rectangle with a camera glyph, which
/// says "something is broken here" about a closet that is working fine.
enum ClosetTileArt: Equatable {
    /// The person's own photograph of the piece.
    case photograph(LocalImageReference)
    /// The colours Lumii measured, as swatches. Only ever colours with a real
    /// value behind them.
    case swatches([GarmentColor])
    /// A drawn mark for the shelf this piece lives on.
    case categoryMark(ClosetCategory)

    /// What to draw for a piece.
    static func art(for piece: ClosetItem) -> ClosetTileArt {
        if let photograph = frontPhotograph(of: piece) {
            return .photograph(photograph)
        }
        let measured = piece.colors.filter { $0.hex?.isEmpty == false }
        if !measured.isEmpty {
            return .swatches(Array(measured.prefix(3)))
        }
        return .categoryMark(piece.category)
    }

    /// The most representative photograph, which is not simply the first one.
    ///
    /// A detail shot of a button is a bad thumbnail for a coat, and `.label`
    /// and `.defect` shots are worse — someone photographs a care label to
    /// record what it says, not to look at it. Prefer the front, then any
    /// whole-garment view, and only then whatever there is.
    private static func frontPhotograph(of piece: ClosetItem) -> LocalImageReference? {
        let order: [LocalImageReference.Kind] = [.front, .worn, .back, .side]
        for kind in order {
            if let match = piece.images.first(where: { $0.kind == kind }) { return match }
        }
        return piece.images.first
    }

    /// The mark for a shelf.
    ///
    /// Every category gets its own, deliberately: a closet with no photographs
    /// drawn as one repeated glyph is a wall, and telling shelves apart at a
    /// glance is the whole reason to look at pictures instead of a list.
    static func symbolName(for category: ClosetCategory) -> String {
        switch category {
        case .top: "tshirt"
        case .bottom: "rectangle.portrait"
        case .dress: "figure.dress.line.vertical.figure"
        case .layer: "circle.dotted"
        case .outerwear: "cloud.rain"
        case .shoes: "shoe"
        case .foundation: "square.on.circle"
        case .practical: "bag"
        case .accessory: "sparkles"
        }
    }

    /// One sentence for VoiceOver, carrying everything the text row carried.
    ///
    /// A tile that looks better and says less is a downgrade for anyone who
    /// cannot see it. This deliberately keeps the row's whole payload — the
    /// name, the shelf, whether it is wearable and why not, whether it is a
    /// sample, and the person's own note — and adds the one thing the tile
    /// introduced: that there is no photograph, which a sighted person can see
    /// and a VoiceOver user otherwise could not.
    ///
    /// Lumii's half of the sentence is lowercase. The person's own words — the
    /// name they gave the piece, the note they wrote — keep their capitals,
    /// which is the standing rule and not an exception made here.
    static func accessibilitySentence(for piece: ClosetItem, isSample: Bool) -> String {
        var parts: [String] = [piece.name, piece.category.displayName]

        switch art(for: piece) {
        case .photograph:
            break
        case .swatches(let colours):
            let names = colours.map(\.name).joined(separator: " and ")
            parts.append("no photo yet; shown as its colours, \(names)")
        case .categoryMark:
            parts.append("no photo yet")
        }

        if isSample { parts.append("a sample piece, not yours") }
        if let reason = piece.unavailabilityExplanation {
            parts.append("not wearable today because \(reason)")
        } else {
            parts.append("ready to wear")
        }
        if !piece.originalNote.isEmpty {
            parts.append("your note: \(piece.originalNote)")
        }
        return parts.joined(separator: ". ")
    }
}
