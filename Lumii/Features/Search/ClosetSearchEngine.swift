import Foundation

// MARK: - Judging one facet against one piece

/// The three honest answers to "does this piece match this filter?".
///
/// `cannotTell` is the one that matters. A piece with no colour recorded is not
/// black and is not "not black" — Lumii does not know, and a search that quietly
/// picked one of those answers would be inventing a fact about the user's
/// wardrobe.
public enum FacetJudgement: Sendable, Equatable {
    case matches(String)
    case doesNotMatch
    case cannotTell(question: String)
}

// MARK: - Results

/// One piece Search is offering, with the reason it is here.
public struct SearchMatch: Identifiable, Sendable, Equatable {
    public let item: ClosetItem
    /// Why it matched, one line per filter.
    public let reasons: [String]
    /// The user's own words about this piece that speak to something Lumii read
    /// but could not filter on. Quoted, never paraphrased.
    public let noteEvidence: [String]

    public var id: UUID { item.id }
    public var isWearableToday: Bool { item.isWearableToday }
    public var unavailabilityExplanation: String? { item.unavailabilityExplanation }

    public init(item: ClosetItem, reasons: [String], noteEvidence: [String] = []) {
        self.item = item
        self.reasons = reasons
        self.noteEvidence = noteEvidence
    }
}

/// A piece Search refused to decide about, and the thing that would settle it.
public struct UndecidedMatch: Identifiable, Sendable, Equatable {
    public let item: ClosetItem
    public let questions: [String]

    public var id: UUID { item.id }

    public init(item: ClosetItem, questions: [String]) {
        self.item = item
        self.questions = questions
    }
}

/// Something the user could do to get more back. Never a blank screen.
public struct SearchWidening: Identifiable, Sendable, Equatable {
    public let id: UUID
    /// The filter to drop, when the suggestion is "remove this chip".
    public let facetID: UUID?
    public let sentence: String

    public init(id: UUID = UUID(), facetID: UUID? = nil, sentence: String) {
        self.id = id
        self.facetID = facetID
        self.sentence = sentence
    }
}

public struct ClosetSearchResults: Sendable, Equatable {
    /// Matches that can actually be put on today, best first.
    public let wearableNow: [SearchMatch]
    /// Matches that are owned but not an answer today, each with the reason.
    public let notWearableNow: [SearchMatch]
    /// Pieces Lumii could not judge, and what would settle them.
    public let undecided: [UndecidedMatch]
    public let widenings: [SearchWidening]
    /// How many pieces were searched.
    public let searchedCount: Int

    public var totalMatches: Int { wearableNow.count + notWearableNow.count }
    public var hasNothingToShow: Bool { totalMatches == 0 && undecided.isEmpty }

    /// One honest line above the results.
    public var summary: String {
        if searchedCount == 0 { return "There is nothing in your closet to search yet." }
        if totalMatches == 0 && undecided.isEmpty { return "Nothing in your closet matches all of that." }
        var parts: [String] = []
        if wearableNow.isEmpty {
            parts.append("Nothing that matches can be worn today")
        } else {
            parts.append("\(wearableNow.count) \(wearableNow.count == 1 ? "piece" : "pieces") you could wear today")
        }
        if !notWearableNow.isEmpty {
            parts.append("\(notWearableNow.count) more that \(notWearableNow.count == 1 ? "matches" : "match") but \(notWearableNow.count == 1 ? "is" : "are") not available")
        }
        if !undecided.isEmpty {
            parts.append("\(undecided.count) Lumii could not judge")
        }
        return parts.joined(separator: ", ") + "."
    }
}

// MARK: - The engine

/// Deterministic closet search. No model, no network, no clock.
///
/// The same closet and the same filters always give the same answer, which is
/// what lets Search work identically whether the on-device model read the
/// sentence or Lumii's own rules did.
public struct ClosetSearchEngine: Sendable {

    public init() {}

    // MARK: Judging

    public func judge(_ item: ClosetItem, against facet: SearchFacet) -> FacetJudgement {
        let raw = rawJudgement(item, facet.value)
        guard facet.isExcluded else { return raw }
        switch raw {
        case .matches: return .doesNotMatch
        case .doesNotMatch: return .matches("\(item.name) is not \(facet.value.displayName)")
        case .cannotTell(let question): return .cannotTell(question: question)
        }
    }

    private func rawJudgement(_ item: ClosetItem, _ value: SearchFacetValue) -> FacetJudgement {
        switch value {
        case .category(let category):
            return item.category == category
                ? .matches("filed under \(category.displayName.lowercased())")
                : .doesNotMatch

        case .role(let role):
            return item.roles.contains(role)
                ? .matches("you said it can be worn as \(role.displayName)")
                : .doesNotMatch

        case .availability(let availability):
            return item.availability == availability
                ? .matches("marked \(availability.displayName.lowercased())")
                : .doesNotMatch

        case .wearableToday:
            return item.isWearableToday
                ? .matches("available and within reach")
                : .doesNotMatch

        case .warmth(let need):
            guard let band = SearchFacetValue.warmthBand(for: need) else { return .doesNotMatch }
            guard let warmth = item.attributes.warmth else {
                return .cannotTell(question: "Lumii has no warmth recorded for \(item.name).")
            }
            let level = warmth.value.rawValue
            guard band.contains(level) else { return .doesNotMatch }
            return warmth.isUserConfirmed
                ? .matches("warmth \(level), which you set")
                : .matches("warmth \(level), Lumii's read")

        case .colour(let term):
            if let named = recordedColourName(of: item, matching: term) {
                return .matches("its colour is recorded as \(named)")
            }
            if wordsOf(item).contains(where: { colourWordMatches($0, term) }) {
                return .matches("you called it \u{201C}\(item.name)\u{201D}")
            }
            if !item.attributes.colors.isEmpty {
                return .doesNotMatch
            }
            if ClosetSearchLexicon.mentionsAColour(item.name) || ClosetSearchLexicon.mentionsAColour(item.originalNote) {
                return .doesNotMatch
            }
            return .cannotTell(question: "Lumii has no colour recorded for \(item.name).")

        case .nameContains(let word):
            return wordsOf(item).contains(where: { $0 == word.lowercased() || $0.hasPrefix(word.lowercased()) })
                ? .matches("\u{201C}\(word)\u{201D} is in what you called it")
                : .doesNotMatch
        }
    }

    private func recordedColourName(of item: ClosetItem, matching term: String) -> String? {
        for colour in item.colors {
            let words = SearchTokenizer.tokens(of: colour.name).map(\.normalized)
            if words.contains(where: { colourWordMatches($0, term) }) { return colour.name }
        }
        return nil
    }

    private func colourWordMatches(_ word: String, _ term: String) -> Bool {
        let termWords = SearchTokenizer.tokens(of: term).map(\.normalized)
        return termWords.contains(word)
    }

    private func wordsOf(_ item: ClosetItem) -> [String] {
        SearchTokenizer.tokens(of: item.name + " " + item.originalNote).map(\.normalized)
    }

    // MARK: Running a search

    /// Applies every facet with AND, keeping the undecided separate from the
    /// rejected, and works out what would widen a thin result.
    ///
    /// - Parameter softSignals: terms Lumii read but cannot filter on. They
    ///   never exclude a piece; they only surface the user's own words about it.
    public func run(
        facets: [SearchFacet],
        over closet: [ClosetItem],
        softSignals: [String] = []
    ) -> ClosetSearchResults {
        let outcome = evaluate(facets: facets, over: closet, softSignals: softSignals)
        return ClosetSearchResults(
            wearableNow: outcome.wearable,
            notWearableNow: outcome.unavailable,
            undecided: outcome.undecided,
            widenings: widenings(
                facets: facets,
                closet: closet,
                matched: outcome.wearable.count + outcome.unavailable.count,
                wearable: outcome.wearable.count,
                undecided: outcome.undecided
            ),
            searchedCount: closet.count
        )
    }

    /// The matching pass on its own, with no advice attached. Kept separate so
    /// working out what would widen a search cannot recurse into working out
    /// what would widen *that*.
    private func evaluate(
        facets: [SearchFacet],
        over closet: [ClosetItem],
        softSignals: [String] = []
    ) -> (wearable: [SearchMatch], unavailable: [SearchMatch], undecided: [UndecidedMatch]) {
        var wearable: [SearchMatch] = []
        var unavailable: [SearchMatch] = []
        var undecided: [UndecidedMatch] = []

        for item in closet {
            var reasons: [String] = []
            var questions: [String] = []
            var rejected = false

            for facet in facets {
                switch judge(item, against: facet) {
                case .matches(let reason):
                    reasons.append(reason)
                case .doesNotMatch:
                    rejected = true
                case .cannotTell(let question):
                    questions.append(question)
                }
                if rejected { break }
            }
            guard !rejected else { continue }

            if !questions.isEmpty {
                undecided.append(UndecidedMatch(item: item, questions: questions))
                continue
            }

            let match = SearchMatch(
                item: item,
                reasons: reasons,
                noteEvidence: evidence(in: item, for: softSignals)
            )
            if item.isWearableToday { wearable.append(match) } else { unavailable.append(match) }
        }

        wearable.sort(by: rank)
        unavailable.sort(by: rank)
        undecided.sort { $0.item.name.localizedCaseInsensitiveCompare($1.item.name) == .orderedAscending }

        return (wearable, unavailable, undecided)
    }

    /// Pieces the user wrote something relevant about come first — their own
    /// words are better evidence than anything Lumii could infer.
    private func rank(_ lhs: SearchMatch, _ rhs: SearchMatch) -> Bool {
        if lhs.noteEvidence.count != rhs.noteEvidence.count {
            return lhs.noteEvidence.count > rhs.noteEvidence.count
        }
        return lhs.item.name.localizedCaseInsensitiveCompare(rhs.item.name) == .orderedAscending
    }

    private func evidence(in item: ClosetItem, for softSignals: [String]) -> [String] {
        guard !softSignals.isEmpty else { return [] }
        var found: [String] = []
        let note = item.originalNote
        for signal in softSignals {
            let stem = ClosetSearchEngine.stem(signal)
            guard !stem.isEmpty else { continue }
            if note.lowercased().contains(stem) {
                found.append("your note says \u{201C}\(note)\u{201D}")
            }
            for fitNote in item.fitNotes where fitNote.wording.originalText.lowercased().contains(stem) {
                found.append("you noted \u{201C}\(fitNote.wording.originalText)\u{201D}")
            }
        }
        var seen = Set<String>()
        return found.filter { seen.insert($0).inserted }
    }

    /// A crude, deliberate stem: enough to let "walking" find "walk" in a note,
    /// and not enough to pretend Lumii is doing morphology.
    static func stem(_ term: String) -> String {
        let word = term.lowercased().trimmingCharacters(in: .whitespaces)
        guard let first = word.split(separator: " ").first.map(String.init) else { return "" }
        for suffix in ["ing", "ed", "es", "s"] where first.hasSuffix(suffix) && first.count > suffix.count + 2 {
            return String(first.dropLast(suffix.count))
        }
        return first
    }

    // MARK: What would widen this

    private func widenings(
        facets: [SearchFacet],
        closet: [ClosetItem],
        matched: Int,
        wearable: Int,
        undecided: [UndecidedMatch]
    ) -> [SearchWidening] {
        guard !closet.isEmpty else {
            return [SearchWidening(sentence: "Add a piece, or start from the sample closet in Settings, and Search has something to look through.")]
        }
        // A healthy result needs no advice.
        guard wearable == 0 || matched < 3 else { return [] }

        var suggestions: [SearchWidening] = []

        for facet in facets {
            let remaining = facets.filter { $0.id != facet.id }
            let without = evaluate(facets: remaining, over: closet)
            let total = without.wearable.count + without.unavailable.count
            guard total > matched else { continue }
            suggestions.append(
                SearchWidening(
                    facetID: facet.id,
                    sentence: "Remove \u{201C}\(facet.displayName)\u{201D} and \(total) \(total == 1 ? "piece matches" : "pieces match") the rest."
                )
            )
        }

        if wearable == 0 && matched > 0 {
            suggestions.append(
                SearchWidening(sentence: "Everything that matches is unavailable right now. Updating what is clean would bring \(matched) back.")
            )
        }

        if !undecided.isEmpty {
            suggestions.append(
                SearchWidening(sentence: "\(undecided.count) \(undecided.count == 1 ? "piece is" : "pieces are") missing something Lumii needs to judge \u{2014} filling that in would settle \(undecided.count == 1 ? "it" : "them").")
            )
        }

        if suggestions.isEmpty && matched == 0 && !facets.isEmpty {
            suggestions.append(SearchWidening(sentence: "Nothing here matches any part of that. Try a colour, a category, or the name you gave a piece."))
        }

        // Hick's Law: three routes out, not a list of every possible edit.
        return Array(suggestions.prefix(3))
    }
}
