import Foundation

// MARK: - Something read but not filtered on

/// A reading Lumii made of the sentence that it will not turn into a filter,
/// because a garment record cannot answer it.
///
/// "Something I can walk in" is the canonical case: nothing Lumii stores about a
/// pair of shoes says whether you can walk in them. Turning that into a filter
/// would be an invented claim, and dropping it silently would be a lie of
/// omission — so it stays on screen, says why, and is used only to surface the
/// user's *own* notes about a piece.
public struct KeptReading: Identifiable, Sendable, Equatable {
    public let id: UUID
    public let title: String
    public let groupTitle: String
    /// Where it came from, quoting the user, plus why it is not a filter.
    public let explanation: String
    /// Words to look for in the user's own notes. Never used to exclude.
    public let searchTerms: [String]

    public init(
        id: UUID = UUID(),
        title: String,
        groupTitle: String,
        explanation: String,
        searchTerms: [String]
    ) {
        self.id = id
        self.title = title
        self.groupTitle = groupTitle
        self.explanation = explanation
        self.searchTerms = searchTerms
    }
}

// MARK: - The reading

/// Everything Search made of one query, in a form the user can see and edit.
///
/// Nothing in a query disappears. A word is either a filter, a kept reading, or
/// listed as something Lumii could not read.
public struct SearchInterpretation: Sendable, Equatable {
    public let originalText: String
    public var facets: [SearchFacet]
    public let keptReadings: [KeptReading]
    /// Words Lumii could not place in any vocabulary and could not find in any
    /// piece. Reported, never dropped.
    public let unreadablePhrases: [String]
    /// Which parser read the sentence, when one did.
    public let source: IntelligenceSource?
    /// Set when the sentence reading could not run at all.
    public let readingProblem: String?

    public init(
        originalText: String,
        facets: [SearchFacet] = [],
        keptReadings: [KeptReading] = [],
        unreadablePhrases: [String] = [],
        source: IntelligenceSource? = nil,
        readingProblem: String? = nil
    ) {
        self.originalText = originalText
        self.facets = facets
        self.keptReadings = keptReadings
        self.unreadablePhrases = unreadablePhrases
        self.source = source
        self.readingProblem = readingProblem
    }

    /// What to put under "how Lumii read this". Never implies the on-device
    /// model was involved when it was not.
    public var sourceExplanation: String {
        if let source { return source.explanation }
        if readingProblem != nil {
            return "Matched by Lumii's own filters, on your device."
        }
        return "Matched by Lumii's own filters, on your device."
    }

    /// Terms to look for in the user's own notes, from readings that are not
    /// filters.
    public var softSignals: [String] { keptReadings.flatMap(\.searchTerms) }

    public var isEmpty: Bool {
        facets.isEmpty && keptReadings.isEmpty && unreadablePhrases.isEmpty
    }

    public func removing(facetID: UUID) -> SearchInterpretation {
        var copy = self
        copy.facets.removeAll { $0.id == facetID }
        return copy
    }

    public func adding(_ facet: SearchFacet) -> SearchInterpretation {
        var copy = self
        copy.facets.append(facet)
        return copy
    }

    public func replacing(_ facet: SearchFacet) -> SearchInterpretation {
        var copy = self
        if let index = copy.facets.firstIndex(where: { $0.id == facet.id }) {
            copy.facets[index] = facet
        }
        return copy
    }
}

// MARK: - Reading a query

/// Turns a query into an editable interpretation.
///
/// Two passes, in this order and never the other way round:
///
/// 1. **The literal pass** — colours, categories, roles, laundry state. Pure
///    vocabulary matching, no model, always available. This alone must give a
///    useful answer, because it is what the user gets when the on-device model
///    is unavailable, slow, or wrong.
/// 2. **The sentence pass** — `StyleIntelligence`, for what the *day* asks.
///    An enhancement layered on top: it can add a warmth filter and it can add
///    kept readings, and it can never remove or override a literal filter.
public struct SearchInterpreter: Sendable {

    private let intelligence: any StyleIntelligence

    public init(intelligence: any StyleIntelligence) {
        self.intelligence = intelligence
    }

    /// The literal pass on its own. Synchronous, deterministic, and the whole
    /// feature when there is no model.
    public func literalReading(of text: String, closet: [ClosetItem]) -> SearchInterpretation {
        let reading = ClosetSearchLexicon.read(text)
        let (textFacets, unreadable) = resolve(reading.unclaimedWords, against: closet)
        return SearchInterpretation(
            originalText: text,
            facets: reading.facets + textFacets,
            unreadablePhrases: unreadable
        )
    }

    /// Both passes. Never throws: a query that the language layer cannot read
    /// still returns the literal filters, and says so.
    public func interpret(
        _ text: String,
        closet: [ClosetItem],
        moment: RequestMoment = RequestMoment()
    ) async -> SearchInterpretation {
        let literal = ClosetSearchLexicon.read(text)
        var facets = literal.facets
        var keptReadings: [KeptReading] = []
        var source: IntelligenceSource?
        var problem: String?
        var claimedByLanguage: Set<String> = []

        do {
            let understanding = try await intelligence.understand(text, in: moment)
            source = understanding.source

            for constraint in understanding.activeConstraints {
                claimedByLanguage.formUnion(words(of: constraint.evidence.quotedPhrase))
                if case .warmth(let need) = constraint.value,
                   SearchFacetValue.warmthBand(for: need) != nil {
                    facets.append(
                        SearchFacet(
                            value: .warmth(need),
                            origin: .readFromText(quoted: quote(constraint.evidence.quotedPhrase, fallingBackTo: text))
                        )
                    )
                } else {
                    keptReadings.append(keptReading(from: constraint))
                }
            }

            for activity in understanding.activities {
                claimedByLanguage.formUnion(words(of: activity.evidence.quotedPhrase))
                claimedByLanguage.formUnion(words(of: activity.name))
                keptReadings.append(
                    KeptReading(
                        title: activity.name,
                        groupTitle: ConstraintKind.activity.groupTitle,
                        explanation: "Lumii read this as something you are doing, from \u{201C}\(quote(activity.evidence.quotedPhrase, fallingBackTo: activity.name))\u{201D}. \(Self.notAFilterSentence)",
                        searchTerms: [activity.name]
                    )
                )
            }

            for exclusion in understanding.exclusions {
                claimedByLanguage.formUnion(words(of: exclusion.evidence.quotedPhrase))
                keptReadings.append(
                    KeptReading(
                        title: "not \(exclusion.excluded.displayName)",
                        groupTitle: exclusion.excluded.kind.groupTitle,
                        explanation: "\(exclusion.explanation) \(Self.notAFilterSentence)",
                        searchTerms: []
                    )
                )
            }

            for ambiguity in understanding.ambiguities {
                claimedByLanguage.formUnion(words(of: ambiguity.phrase))
                keptReadings.append(
                    KeptReading(
                        title: ambiguity.phrase,
                        groupTitle: "Unclear",
                        explanation: "\(ambiguity.question) Lumii would rather ask than guess, so it did not filter on this.",
                        searchTerms: []
                    )
                )
            }
        } catch StyleIntelligenceError.emptyRequest {
            problem = nil
        } catch {
            let reason = (error as? StyleIntelligenceError)?.errorDescription ?? "\(error)"
            problem = "Lumii could not read the sentence itself \u{2014} \(reason) The filters below are the words it matched directly."
        }

        let leftover = literal.unclaimedWords.filter { !claimedByLanguage.contains($0.lowercased()) }
        let (textFacets, unreadable) = resolve(leftover, against: closet)

        return SearchInterpretation(
            originalText: text,
            facets: facets + textFacets,
            keptReadings: keptReadings,
            unreadablePhrases: unreadable,
            source: source,
            readingProblem: problem
        )
    }

    // MARK: Helpers

    static let notAFilterSentence =
        "Nothing Lumii records about a garment can answer this, so it is not filtering on it \u{2014} it only looks for it in notes you wrote yourself."

    private func keptReading(from constraint: ExtractedConstraint) -> KeptReading {
        KeptReading(
            id: constraint.id,
            title: constraint.value.displayName,
            groupTitle: constraint.kind.groupTitle,
            explanation: "\(constraint.explanation) \(Self.notAFilterSentence)",
            searchTerms: [constraint.value.displayName]
        )
    }

    /// A leftover word becomes a name search when at least one piece answers to
    /// it, and is reported as unreadable when nothing does. Either way it is
    /// visible: a word the user typed never just vanishes.
    private func resolve(
        _ words: [String],
        against closet: [ClosetItem]
    ) -> (facets: [SearchFacet], unreadable: [String]) {
        var facets: [SearchFacet] = []
        var unreadable: [String] = []
        var seen = Set<String>()

        for word in words {
            let key = word.lowercased()
            guard seen.insert(key).inserted else { continue }
            let appears = closet.contains { item in
                SearchTokenizer.tokens(of: item.name + " " + item.originalNote)
                    .contains { $0.normalized == key || $0.normalized.hasPrefix(key) }
            }
            if appears {
                facets.append(
                    SearchFacet(value: .nameContains(word), origin: .readFromText(quoted: word))
                )
            } else {
                unreadable.append(word)
            }
        }
        return (facets, unreadable)
    }

    private func words(of phrase: String) -> Set<String> {
        Set(SearchTokenizer.tokens(of: phrase).map(\.normalized))
    }

    private func quote(_ phrase: String, fallingBackTo fallback: String) -> String {
        let trimmed = phrase.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? fallback.trimmingCharacters(in: .whitespacesAndNewlines) : trimmed
    }
}
