import SwiftUI

/// Everything Lumii can dress you from.
///
/// Deliberately not a grid of identical cards. A closet is a set of real
/// objects, so each piece is a sheet of paper with the thing's own name set in
/// the serif face, its colours as actual swatches, and — when it is not
/// wearable today — the reason, in words, on the same line. A piece that is in
/// the laundry is not hidden and is not greyed into meaninglessness; it says
/// what it is doing.
///
/// The two halves of the list are kept apart on purpose. Lumii ships with a
/// fictional sample closet so a new user has something to reason about, and
/// nothing on this screen may imply the user owns any of it.
public struct ClosetView: View {
    @Environment(LumiiAppModel.self) private var model
    @Environment(\.lumiiTheme) private var theme

    @State private var isPresentingCapture: Bool
    @State private var selectedPiece: ClosetItem?
    @State private var query = ""
    @State private var selectedCategory: ClosetCategory?
    @State private var wearableOnly = false
    @State private var favouritesOnly = false
    @State private var selectedSeason: ConfirmedSeason?
    @State private var sort = ClosetSort.default

    /// How the closet is being browsed. Remembered per person, not per visit —
    /// somebody who prefers pictures prefers them tomorrow too.
    ///
    /// Neither mode is the downgraded one. A list is better when you are
    /// scanning availability or hunting a name; pictures are better when you
    /// are choosing. The point of the toggle is that Lumii does not have to
    /// guess which you are doing.
    @AppStorage("closet.browsing") private var browsing = ClosetBrowsing.pieces

    private let mission: CaptureMission

    /// - Parameters:
    ///   - startInCapture: opens the capture sheet immediately. Used when the
    ///     user arrived here *because* Lumii asked for a piece, so the request
    ///     does not turn into a scavenger hunt.
    ///   - mission: the one piece Lumii is asking for, and why.
    public init(startInCapture: Bool = false, mission: CaptureMission = .openEnded) {
        _isPresentingCapture = State(initialValue: startInCapture)
        self.mission = mission
    }

    // MARK: Reading the closet

    private var personalIDs: Set<UUID> {
        Set(LumiiSampleCloset.personalPieces(in: model.closet).map(\.id))
    }

    private var personalPieces: [ClosetItem] {
        LumiiSampleCloset.personalPieces(in: model.closet)
    }

    private var samplePieces: [ClosetItem] {
        let personal = personalIDs
        return model.closet.filter { !personal.contains($0.id) }
    }

    private var wearableCount: Int {
        model.closet.wearableToday().count
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: LumiiSpace.xl) {
                header
                filters

                if let problem = model.storageProblem {
                    storageNotice(problem)
                }

                if model.closet.isEmpty {
                    emptyCloset
                } else {
                    if !personalPieces.isEmpty {
                        pieceGroup(
                            eyebrow: "yours",
                            note: nil,
                            pieces: filtered(personalPieces),
                            isSample: false
                        )
                    }
                    if !samplePieces.isEmpty {
                        pieceGroup(
                            eyebrow: "sample pieces",
                            note: "a fictional closet lumii ships with so it has something to reason about. these are not yours, and lumii will say so wherever it uses them.",
                            pieces: filtered(samplePieces),
                            isSample: true
                        )
                    }
                }
            }
            .padding(.horizontal, LumiiSpace.screenMargin)
            .padding(.top, LumiiSpace.md)
            .padding(.bottom, LumiiSpace.xl)
        }
        .background(theme.ground)
        .navigationTitle("closet")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) { addBar }
        .sheet(isPresented: $isPresentingCapture) {
            GarmentCaptureView(mission: mission) { item in
                model.add(item)
            }
        }
        .sheet(item: $selectedPiece) { piece in
            ClosetPieceDetailView(
                piece: piece,
                isSample: !personalIDs.contains(piece.id),
                onSave: { model.update($0) },
                onRemove: { model.remove(itemID: $0) },
                onToggleFavourite: { model.toggleFavourite(itemID: $0) },
                onSetConfirmedSeasons: { model.setConfirmedSeasons($0, for: $1) }
            )
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.xs) {
            Text("everything lumii\ncan dress you from.")
                .lumiiFont(.display)
                .foregroundStyle(theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            Text(countSentence)
                .lumiiFont(.callout)
                .foregroundStyle(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("Closet count")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var countSentence: String {
        guard !model.closet.isEmpty else {
            return "nothing here yet."
        }
        let total = model.closet.count
        let pieces = total == 1 ? "piece" : "pieces"
        let unavailable = total - wearableCount
        if unavailable == 0 {
            return "\(total) \(pieces), all wearable today."
        }
        return "\(total) \(pieces) · \(wearableCount) wearable today, \(unavailable) not."
    }

    private func storageNotice(_ problem: String) -> some View {
        PaperSurface(elevation: .flat, fill: .sunken) {
            Label {
                Text(problem)
                    .lumiiFont(.callout)
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "exclamationmark.triangle")
                    .foregroundStyle(theme.caution)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Empty

    private var emptyCloset: some View {
        PaperSurface(elevation: .resting, padding: LumiiSpace.lg) {
            VStack(alignment: .leading, spacing: LumiiSpace.sm) {
                Text("nothing in here yet.")
                    .lumiiFont(.title)
                    .foregroundStyle(theme.textPrimary)
                Text("lumii does not need your whole wardrobe. one piece is enough for it to start being useful, and it will ask for the next one only when a look actually needs it.")
                    .lumiiFont(.callout)
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: Groups

    private var filters: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.xs) {
            LumiiSearchField("search your closet", text: $query)

            // These wrap rather than scrolling sideways.
            //
            // They were in a horizontal `ScrollView`, which had two problems.
            // The measurable one: a horizontal scroll view's ideal width is its
            // content, so at AX5 the whole closet screen asked for 715pt on a
            // 402pt phone and laid its search field out from x=-137. The one a
            // person would feel: filters they have to drag a row sideways to
            // find, exactly when large type has already pushed most of them off
            // screen.
            //
            // `LumiiFlowLayout` is what every other chip row in Lumii already
            // uses — Search, capture, piece detail, the reflection form. The
            // closet was the only screen that had gone its own way.
            LumiiFlowLayout {
                // First in the row on purpose: it changes what the whole screen
                // is, where the chips beside it only change what is in it.
                LumiiChip(
                    browsing.otherName,
                    symbolName: browsing.otherSymbolName,
                    tone: .neutral
                ) {
                    browsing = browsing.other
                }
                LumiiChip("wearable now", tone: wearableOnly ? .accent : .neutral, isSelected: wearableOnly) {
                    wearableOnly.toggle()
                }
                LumiiChip("favourites", symbolName: "heart", tone: favouritesOnly ? .accent : .neutral, isSelected: favouritesOnly) {
                    favouritesOnly.toggle()
                }
                Menu(selectedSeason?.displayName ?? "all seasons") {
                    Button("all seasons") { selectedSeason = nil }
                    ForEach(ConfirmedSeason.allCases, id: \.self) { season in
                        Button(season.displayName) { selectedSeason = season }
                    }
                }
                .buttonStyle(.lumiiSecondary)
                Menu(selectedCategory?.displayName ?? "all categories") {
                    Button("all categories") { selectedCategory = nil }
                    ForEach(ClosetCategory.allCases, id: \.self) { category in
                        Button(category.displayName) { selectedCategory = category }
                    }
                }
                .buttonStyle(.lumiiSecondary)
                Menu(sort.displayName) {
                    ForEach(ClosetSort.allCases, id: \.self) { option in
                        Button(option.displayName) { sort = option }
                    }
                }
                .buttonStyle(.lumiiSecondary)
            }
        }
    }

    private func pieceGroup(
        eyebrow: String,
        note: String?,
        pieces: [ClosetItem],
        isSample: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: LumiiSpace.md) {
            VStack(alignment: .leading, spacing: LumiiSpace.xxs) {
                Text(eyebrow)
                    .lumiiFont(.eyebrow)
                    .foregroundStyle(theme.textTertiary)
                if let note {
                    Text(note)
                        .lumiiFont(.caption)
                        .foregroundStyle(theme.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            ForEach(groupedByCategory(pieces), id: \.category) { group in
                VStack(alignment: .leading, spacing: LumiiSpace.xs) {
                    Text(group.category.displayName)
                        .lumiiFont(.caption)
                        .foregroundStyle(theme.textSecondary)

                    switch browsing {
                    case .pieces:
                        ForEach(group.pieces) { piece in
                            Button {
                                selectedPiece = piece
                            } label: {
                                ClosetPieceRow(piece: piece, isSample: isSample)
                            }
                            .buttonStyle(.plain)
                        }
                    case .photos:
                        ClosetGallery(pieces: group.pieces, isSample: isSample) { piece in
                            selectedPiece = piece
                        }
                    }
                }
            }
        }
    }

    private struct CategoryGroup {
        let category: ClosetCategory
        let pieces: [ClosetItem]
    }

    private func groupedByCategory(_ pieces: [ClosetItem]) -> [CategoryGroup] {
        ClosetCategory.allCases.compactMap { category in
            let matching = pieces.filter { $0.category == category }
            guard !matching.isEmpty else { return nil }
            return CategoryGroup(category: category, pieces: matching)
        }
    }

    private func filtered(_ pieces: [ClosetItem]) -> [ClosetItem] {
        let matches = pieces.filter { item in
            let matchesWords = query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                || item.name.localizedCaseInsensitiveContains(query)
                || item.originalNote.localizedCaseInsensitiveContains(query)
            let matchesCategory = selectedCategory == nil || item.category == selectedCategory
            let matchesSeason = selectedSeason == nil || item.confirmedSeasons.contains(selectedSeason!)
            return matchesWords && matchesCategory && matchesSeason && (!wearableOnly || item.isWearableToday) && (!favouritesOnly || item.isFavourite)
        }
        return sort.apply(to: matches)
    }

    // MARK: The one primary action

    /// Same position, same style, every screen: the decisive action lives in
    /// the thumb arc at the bottom (Fitts's Law), never in a corner.
    private var addBar: some View {
        Button("add a piece") { isPresentingCapture = true }
            .buttonStyle(.lumiiPrimary)
            .padding(.horizontal, LumiiSpace.screenMargin)
            .padding(.vertical, LumiiSpace.sm)
            .background(.bar)
    }
}

// MARK: - One piece on the page

/// A garment as an object on paper.
///
/// The availability line is the point: `isWearableToday` and
/// `unavailabilityExplanation` come straight from the domain, so the closet
/// says "in the laundry" rather than quietly omitting the piece and leaving
/// the user to wonder where it went.
struct ClosetPieceRow: View {
    @Environment(\.lumiiTheme) private var theme

    let piece: ClosetItem
    let isSample: Bool

    private var colours: [GarmentColor] {
        Array(piece.colors.prefix(3))
    }

    var body: some View {
        PaperSurface(elevation: .resting) {
            HStack(alignment: .top, spacing: LumiiSpace.sm) {
                swatchStack

                VStack(alignment: .leading, spacing: LumiiSpace.xxs) {
                    Text(piece.name)
                        .lumiiFont(.headline)
                        .foregroundStyle(theme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)

                    if let reason = piece.unavailabilityExplanation {
                        Label {
                            Text(reason.closetSentenceCased)
                                .lumiiFont(.caption)
                                .foregroundStyle(theme.textSecondary)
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

                    if !piece.originalNote.isEmpty {
                        Text("“\(piece.originalNote)”")
                            .lumiiFont(.caption)
                            .foregroundStyle(theme.textTertiary)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if isSample {
                        LumiiChip("sample piece — not yours", symbolName: "sparkles", tone: .unknown)
                            .padding(.top, LumiiSpace.hair)
                    }
                }

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .lumiiSymbol(.caption)
                    .foregroundStyle(theme.textTertiary)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: LumiiSpace.minimumTouchTarget)
        }
        .contentShape(RoundedRectangle(cornerRadius: LumiiRadius.lg, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilitySentence)
        .accessibilityHint("opens this piece")
        .accessibilityAddTraits(.isButton)
    }

    private var swatchStack: some View {
        VStack(spacing: 2) {
            if colours.isEmpty {
                RoundedRectangle(cornerRadius: LumiiRadius.xs, style: .continuous)
                    .fill(theme.sunken)
                    .overlay {
                        RoundedRectangle(cornerRadius: LumiiRadius.xs, style: .continuous)
                            .strokeBorder(theme.paperEdge, lineWidth: 1)
                    }
            } else {
                ForEach(Array(colours.enumerated()), id: \.offset) { _, colour in
                    RoundedRectangle(cornerRadius: LumiiRadius.xs, style: .continuous)
                        .fill(colour.swatchColor ?? theme.sunken)
                        .overlay {
                            RoundedRectangle(cornerRadius: LumiiRadius.xs, style: .continuous)
                                .strokeBorder(theme.paperEdge, lineWidth: 1)
                        }
                }
            }
        }
        .frame(width: 26, height: 44)
        .accessibilityHidden(true)
    }

    private var accessibilitySentence: String {
        var parts: [String] = [piece.name, piece.category.displayName]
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
