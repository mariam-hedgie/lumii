import SwiftUI

/// Universal search: the ordinary literal way in, and the sentence you would
/// actually say — with the reading always on screen and always editable.
///
/// The rule this screen is built around: **search is never a black box.** Every
/// filter is a chip you can see, question, flip or remove; every word Lumii
/// could not read is named; and the line under the chips says which reader
/// produced them, without ever implying the on-device model was involved when
/// it was not.
public struct SearchView: View {

    @Environment(LumiiAppModel.self) private var model
    @Environment(\.lumiiTheme) private var theme

    @State private var search = SearchModel()
    @State private var openedFacetID: UUID?
    @State private var openedReadingID: UUID?
    @FocusState private var isFieldFocused: Bool

    public init() {}

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: LumiiSpace.xl) {
                masthead
                queryField
                quickFilters
                readingStrip
                resultsSection
            }
            .padding(.horizontal, LumiiSpace.screenMargin)
            .padding(.top, LumiiSpace.md)
            .padding(.bottom, LumiiSpace.section)
        }
        .background(theme.ground.ignoresSafeArea())
        // Search was the only destination that never named itself in the nav
        // bar. Every other screen does, and a sheet that opens with a blank
        // title is the one place a person cannot tell what they opened.
        .navigationTitle("search")
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .task { search.attach(closet: model.closet, intelligence: model.intelligence) }
        .onChange(of: model.closet) { _, closet in search.update(closet: closet) }
    }

    // MARK: Masthead

    private var masthead: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.xs) {
            Text("search")
                .lumiiFont(.eyebrow)
                .foregroundStyle(theme.textTertiary)
            if search.hasQuery {
                Text("what you asked for")
                    .lumiiFont(.title)
                    .foregroundStyle(theme.textPrimary)
            } else {
                Text("find a piece,\nin your own words.")
                    .lumiiFont(.display)
                    .foregroundStyle(theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    // MARK: The field

    private var queryField: some View {
        HStack(spacing: LumiiSpace.xs) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(theme.textTertiary)
                .accessibilityHidden(true)

            TextField(
                "black trousers, or something warm i can walk in",
                text: $search.queryText,
                axis: .vertical
            )
            .lineLimit(1...3)
            .lumiiFont(.body)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled(false)
            .submitLabel(.search)
            .focused($isFieldFocused)
            .onSubmit(runSearch)
            .accessibilityLabel("search your closet")
            .accessibilityHint("type a colour, a category, or a whole sentence")

            if !search.queryText.isEmpty {
                Button(action: clearQuery) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(theme.textTertiary)
                        .frame(width: LumiiSpace.minimumTouchTarget, height: LumiiSpace.minimumTouchTarget)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("clear the search")
            }

            Button(action: runSearch) {
                Image(systemName: "arrow.forward")
                    .lumiiSymbol(.headline, weight: .semibold)
                    .foregroundStyle(theme.onAccentFill)
                    .frame(width: LumiiSpace.minimumTouchTarget, height: LumiiSpace.minimumTouchTarget)
                    .background(Circle().fill(theme.accentFill))
            }
            .accessibilityLabel("search")
            .disabled(search.queryText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .opacity(search.queryText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.4 : 1)
        }
        .padding(.leading, LumiiSpace.sm)
        .padding(.trailing, LumiiSpace.xxs)
        .padding(.vertical, LumiiSpace.xxs)
        .background {
            RoundedRectangle(cornerRadius: LumiiRadius.pill, style: .continuous)
                .fill(theme.sunken)
        }
        .overlay {
            RoundedRectangle(cornerRadius: LumiiRadius.pill, style: .continuous)
                .strokeBorder(theme.separator, lineWidth: 1)
        }
    }

    // MARK: Literal filters

    private var quickFilters: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.xs) {
            Text("filters")
                .lumiiFont(.eyebrow)
                .foregroundStyle(theme.textTertiary)

            LumiiChip(
                "wearable today",
                symbolName: "checkmark.seal",
                tone: search.isApplied(.wearableToday) ? .accent : .neutral,
                isSelected: search.isApplied(.wearableToday),
                action: { search.toggle(.wearableToday) }
            )
            .accessibilityLabel("only pieces you can wear today")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: LumiiSpace.xs) {
                    ForEach(ClosetCategory.allCases, id: \.self) { category in
                        LumiiChip(
                            category.displayName,
                            tone: search.isApplied(.category(category)) ? .accent : .neutral,
                            isSelected: search.isApplied(.category(category)),
                            action: { search.toggle(.category(category)) }
                        )
                    }
                }
                .padding(.horizontal, 1)
            }
        }
    }

    // MARK: How Lumii read this

    @ViewBuilder
    private var readingStrip: some View {
        if !search.interpretation.isEmpty {
            VStack(alignment: .leading, spacing: LumiiSpace.sm) {
                Text("filters from your words")
                    .lumiiFont(.eyebrow)
                    .foregroundStyle(theme.textTertiary)

                if !search.interpretation.facets.isEmpty {
                    LumiiFlowLayout {
                        ForEach(search.interpretation.facets) { facet in
                            LumiiChip(
                                facet.displayName,
                                symbolName: facet.origin.isFromText ? "text.quote" : nil,
                                tone: facet.isExcluded ? .caution : .accent,
                                isSelected: openedFacetID == facet.id,
                                action: { toggleDisclosure(of: facet.id) }
                            )
                            .accessibilityLabel(facet.accessibilityDescription)
                            .accessibilityHint("shows what this filter means, and how to remove it")
                        }
                    }
                }

                if let facet = search.interpretation.facets.first(where: { $0.id == openedFacetID }) {
                    facetDetail(facet)
                }

                keptReadings
                unreadable
            }
        }
    }

    private func facetDetail(_ facet: SearchFacet) -> some View {
        PaperSurface(elevation: .flat, fill: .surface) {
            VStack(alignment: .leading, spacing: LumiiSpace.sm) {
                Text(facet.explanation)
                    .lumiiFont(.callout)
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: LumiiSpace.xs) {
                    Button(facet.isExcluded ? "look for \(facet.value.displayName) instead" : "look for everything except this") {
                        search.toggleExclusion(facetID: facet.id)
                    }
                    .buttonStyle(.lumiiSecondary)

                    Button("remove") {
                        openedFacetID = nil
                        search.remove(facetID: facet.id)
                    }
                    .buttonStyle(.lumiiSecondary)
                }
            }
        }
        .transition(.opacity)
        .lumiiAnimation(.quick, value: openedFacetID)
    }

    @ViewBuilder
    private var keptReadings: some View {
        if !search.interpretation.keptReadings.isEmpty {
            VStack(alignment: .leading, spacing: LumiiSpace.xs) {
                Text("kept, not filtered")
                    .lumiiFont(.eyebrow)
                    .foregroundStyle(theme.textTertiary)

                LumiiFlowLayout {
                    ForEach(search.interpretation.keptReadings) { reading in
                        LumiiChip(
                            reading.title,
                            symbolName: "questionmark.circle",
                            tone: .unknown,
                            isSelected: openedReadingID == reading.id,
                            action: {
                                openedReadingID = openedReadingID == reading.id ? nil : reading.id
                            }
                        )
                        .accessibilityLabel("\(reading.groupTitle): \(reading.title), read but not used as a filter")
                    }
                }

                if let reading = search.interpretation.keptReadings.first(where: { $0.id == openedReadingID }) {
                    Text(reading.explanation)
                        .lumiiFont(.caption)
                        .foregroundStyle(theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    @ViewBuilder
    private var unreadable: some View {
        if !search.interpretation.unreadablePhrases.isEmpty {
            let quoted = search.interpretation.unreadablePhrases
                .map { "\u{201C}\($0)\u{201D}" }
                .joined(separator: ", ")
            UncertaintyLabel(
                label: "not read",
                claim: "lumii could not read \(quoted).",
                confidence: .unknown,
                source: .nothingYet(needs: "it is not a colour, a category, or a word in any piece you own")
            )
        }
    }

    // MARK: Results

    @ViewBuilder
    private var resultsSection: some View {
        if search.hasQuery {
            VStack(alignment: .leading, spacing: LumiiSpace.md) {
                Text(search.results.summary)
                    .lumiiFont(.headline)
                    .foregroundStyle(theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                ForEach(search.results.wearableNow) { match in
                    SearchResultRow(match: match)
                }

                if !search.results.notWearableNow.isEmpty {
                    Text("owned, but not today")
                        .lumiiFont(.eyebrow)
                        .foregroundStyle(theme.textTertiary)
                        .padding(.top, LumiiSpace.xs)
                    ForEach(search.results.notWearableNow) { match in
                        SearchResultRow(match: match)
                    }
                }

                if !search.results.undecided.isEmpty {
                    Text("lumii could not judge these")
                        .lumiiFont(.eyebrow)
                        .foregroundStyle(theme.textTertiary)
                        .padding(.top, LumiiSpace.xs)
                    ForEach(search.results.undecided) { undecided in
                        UndecidedResultRow(undecided: undecided)
                    }
                }

                if !search.results.widenings.isEmpty {
                    wideningCard
                }
            }
        } else {
            restingState
        }
    }

    private var wideningCard: some View {
        PaperSurface(fill: .surface) {
            VStack(alignment: .leading, spacing: LumiiSpace.sm) {
                Text("what would widen this")
                    .lumiiFont(.eyebrow)
                    .foregroundStyle(theme.textTertiary)
                ForEach(search.results.widenings) { widening in
                    if let facetID = widening.facetID {
                        Button(widening.sentence) {
                            openedFacetID = nil
                            search.remove(facetID: facetID)
                        }
                        .buttonStyle(.lumiiSecondary)
                    } else {
                        Text(widening.sentence)
                            .lumiiFont(.callout)
                            .foregroundStyle(theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    private var restingState: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.sm) {
            Text("search reads plain words \u{2014} \u{201C}black\u{201D}, \u{201C}shoes\u{201D}, \u{201C}in the laundry\u{201D} \u{2014} and whole sentences. it shows you exactly what it understood, and you can change any part of it.")
                .lumiiFont(.body)
                .foregroundStyle(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Text("try")
                .lumiiFont(.eyebrow)
                .foregroundStyle(theme.textTertiary)
                .padding(.top, LumiiSpace.xs)

            ForEach(Self.examples, id: \.self) { example in
                Button {
                    search.queryText = example
                    runSearch()
                } label: {
                    HStack(spacing: LumiiSpace.xs) {
                        Text(example)
                            .lumiiFont(.callout)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                        Image(systemName: "arrow.forward")
                            .lumiiSymbol(.caption)
                            .accessibilityHidden(true)
                    }
                    .foregroundStyle(theme.textPrimary)
                    .padding(.vertical, LumiiSpace.sm)
                    .frame(minHeight: LumiiSpace.minimumTouchTarget)
                    .contentShape(Rectangle())
                }
                Divider().overlay(theme.separator)
            }
        }
    }

    private static let examples = [
        "something warm that isn't black",
        "shoes i can wear today",
        "everything in the laundry"
    ]

    // MARK: Actions

    private func runSearch() {
        isFieldFocused = false
        openedFacetID = nil
        openedReadingID = nil
        Task { await search.submit() }
    }

    private func clearQuery() {
        openedFacetID = nil
        openedReadingID = nil
        search.clearEverything()
    }

    private func toggleDisclosure(of id: UUID) {
        openedFacetID = openedFacetID == id ? nil : id
    }
}

// MARK: - Result rows

/// One piece, as an object on paper: what it is, why it is here, and — when it
/// is not an answer today — the plain reason why.
private struct SearchResultRow: View {
    @Environment(\.lumiiTheme) private var theme
    let match: SearchMatch

    var body: some View {
        PaperSurface {
            HStack(alignment: .top, spacing: LumiiSpace.sm) {
                Image(systemName: SearchResultRow.symbol(for: match.item.category))
                    .lumiiSymbol(.headline)
                    .foregroundStyle(theme.textSecondary)
                    .frame(width: 44, height: 44)
                    .background {
                        RoundedRectangle(cornerRadius: LumiiRadius.sm, style: .continuous)
                            .fill(theme.sunken)
                    }
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: LumiiSpace.xxs) {
                    Text(match.item.name)
                        .lumiiFont(.headline)
                        .foregroundStyle(theme.textPrimary)

                    Text(subtitle)
                        .lumiiFont(.caption)
                        .foregroundStyle(theme.textTertiary)

                    ForEach(match.reasons, id: \.self) { reason in
                        Text(reason)
                            .lumiiFont(.caption)
                            .foregroundStyle(theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    ForEach(match.noteEvidence, id: \.self) { evidence in
                        Text(evidence)
                            .lumiiFont(.caption)
                            .foregroundStyle(theme.accentInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if let reason = match.unavailabilityExplanation {
                        LumiiChip("not today \u{2014} \(reason)", symbolName: "clock", tone: .caution)
                            .padding(.top, LumiiSpace.hair)
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilitySentence)
    }

    private var subtitle: String {
        let roles = match.item.roles.map(\.displayName).sorted().joined(separator: ", ")
        return roles.isEmpty
            ? match.item.category.displayName
            : "\(match.item.category.displayName) \u{00B7} \(roles)"
    }

    private var accessibilitySentence: String {
        var parts = [match.item.name, subtitle]
        parts += match.reasons
        parts += match.noteEvidence
        if let reason = match.unavailabilityExplanation { parts.append("not wearable today: \(reason)") }
        return parts.joined(separator: ". ")
    }

    static func symbol(for category: ClosetCategory) -> String {
        switch category {
        case .foundation: "square.dashed"
        case .top: "tshirt"
        case .bottom: "rectangle.portrait"
        case .dress: "figure.dress.line.vertical.figure"
        case .layer: "square.stack"
        case .outerwear: "cloud"
        case .shoes: "shoe"
        case .accessory: "circle.hexagongrid"
        case .practical: "shippingbox"
        }
    }
}

/// A piece Lumii refused to decide about, and what would settle it.
private struct UndecidedResultRow: View {
    @Environment(\.lumiiTheme) private var theme
    let undecided: UndecidedMatch

    var body: some View {
        PaperSurface(elevation: .flat, fill: .surface) {
            VStack(alignment: .leading, spacing: LumiiSpace.xxs) {
                Text(undecided.item.name)
                    .lumiiFont(.headline)
                    .foregroundStyle(theme.textPrimary)
                ForEach(undecided.questions, id: \.self) { question in
                    Text(question)
                        .lumiiFont(.caption)
                        .foregroundStyle(theme.unknown)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(undecided.item.name). \(undecided.questions.joined(separator: " "))")
    }
}

#Preview("search") {
    SearchView()
        .environment(LumiiAppModel.preview())
        .lumiiTheme(accent: .terracotta, appearance: .light)
}
