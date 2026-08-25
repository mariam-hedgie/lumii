import Foundation
import Observation

/// The state behind `SearchView`: one query, one editable reading of it, one
/// set of results.
///
/// The view owns none of this logic, so all of it is testable without a
/// simulator, and the literal path can be exercised with no model at all.
@MainActor
@Observable
public final class SearchModel {

    /// What the user typed, verbatim. Never rewritten by a reading.
    public var queryText: String = ""

    /// How Lumii read the query, as visible editable filters.
    public private(set) var interpretation: SearchInterpretation
    public private(set) var results: ClosetSearchResults
    /// True while the sentence pass is running. The literal results are already
    /// on screen by then.
    public private(set) var isReading = false
    /// The query the current results answer, so the screen never claims to be
    /// showing results for something the user has since edited.
    public private(set) var answeredQuery: String = ""

    private var interpreter: SearchInterpreter
    private let engine = ClosetSearchEngine()
    private var closet: [ClosetItem]
    private var isAttached = false

    public init(
        closet: [ClosetItem] = [],
        intelligence: any StyleIntelligence = DeterministicStyleIntelligence()
    ) {
        self.closet = closet
        self.interpreter = SearchInterpreter(intelligence: intelligence)
        self.interpretation = SearchInterpretation(originalText: "")
        self.results = ClosetSearchEngine().run(facets: [], over: closet)
    }

    /// Hands the search the app's real closet and language seam.
    ///
    /// A view cannot read the environment before it exists, so the model is
    /// built with the deterministic reader and the app's composed intelligence
    /// is attached on first appearance. Attaching twice changes nothing.
    public func attach(closet newCloset: [ClosetItem], intelligence: any StyleIntelligence) {
        if !isAttached {
            interpreter = SearchInterpreter(intelligence: intelligence)
            isAttached = true
        }
        update(closet: newCloset)
    }

    /// Keeps the search in step with the one shared closet.
    public func update(closet newCloset: [ClosetItem]) {
        guard newCloset != closet else { return }
        closet = newCloset
        recompute()
    }

    // MARK: Running a search

    /// Reads the query and shows results.
    ///
    /// The literal pass lands first and synchronously, so there is always
    /// something on screen inside the Doherty threshold even when the on-device
    /// model takes its time.
    public func submit() async {
        let text = queryText
        let chosen = interpretation.facets.filter { $0.origin == .chosen }

        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            interpretation = SearchInterpretation(originalText: "", facets: chosen)
            answeredQuery = ""
            recompute()
            return
        }

        // 1. Deterministic, immediate.
        var literal = interpreter.literalReading(of: text, closet: closet)
        literal.facets = chosen + literal.facets
        interpretation = literal
        answeredQuery = text
        recompute()

        // 2. The sentence pass, as an enhancement.
        isReading = true
        let read = await interpreter.interpret(text, closet: closet)
        isReading = false
        guard !Task.isCancelled, queryText == text else { return }
        var enriched = read
        enriched.facets = chosen + read.facets
        interpretation = enriched
        recompute()
    }

    // MARK: Editing the reading

    /// Removing a chip must genuinely widen the search, not just hide a label.
    public func remove(facetID: UUID) {
        interpretation = interpretation.removing(facetID: facetID)
        recompute()
    }

    public func toggleExclusion(facetID: UUID) {
        guard let facet = interpretation.facets.first(where: { $0.id == facetID }) else { return }
        interpretation = interpretation.replacing(facet.toggledExclusion())
        recompute()
    }

    /// A literal filter control: tap to apply, tap again to remove.
    public func toggle(_ value: SearchFacetValue) {
        if let existing = interpretation.facets.first(where: { $0.value == value && !$0.isExcluded }) {
            remove(facetID: existing.id)
        } else {
            interpretation = interpretation.adding(SearchFacet(value: value, origin: .chosen))
            recompute()
        }
    }

    public func isApplied(_ value: SearchFacetValue) -> Bool {
        interpretation.facets.contains { $0.value == value && !$0.isExcluded }
    }

    public func clearEverything() {
        queryText = ""
        answeredQuery = ""
        interpretation = SearchInterpretation(originalText: "")
        recompute()
    }

    // MARK: Reading the results

    public var hasQuery: Bool {
        !interpretation.facets.isEmpty || !queryText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func recompute() {
        results = engine.run(
            facets: interpretation.facets,
            over: closet,
            softSignals: interpretation.softSignals
        )
    }
}
