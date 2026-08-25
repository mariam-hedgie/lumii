import Foundation

/// One proposed look, with the reasons that produced it.
///
/// `items` is the ordered wearing sequence. `reasons` and `caveats` are not
/// decoration: the product rule is that every recommendation carries the reason
/// it was made, traceable to a rule or a user-approved input.
///
/// This is the flat, narrow view of an answer. The structured view — every
/// factor, its direction, its weight, and the evidence behind it — is
/// `StyledRecommendation`, which this is projected from.
public struct OutfitRecommendation: Sendable, Equatable {
    /// Chosen items, in the order they go on.
    public let items: [ClosetItem]
    /// Plain-language reasons, one per decision that mattered.
    public let reasons: [String]
    /// Honest caveats, including what Lumii could not determine.
    public let caveats: [PracticalNote]

    public init(items: [ClosetItem], reasons: [String] = [], caveats: [PracticalNote] = []) {
        self.items = items
        self.reasons = reasons
        self.caveats = caveats
    }

    /// The recommendation as a dependency graph, ready to edit on a canvas.
    public func outfit(
        for request: StyleRequest? = nil,
        representation: OutfitRepresentation = .flatLay,
        createdAt: Date = Date()
    ) -> Outfit {
        var slotCounters: [OutfitLayerSlot: Int] = [:]
        let layers = items.map { item -> OutfitLayer in
            let slot = item.category.defaultSlot
            let order = slotCounters[slot, default: 0]
            slotCounters[slot] = order + 1
            return OutfitLayer(
                slot: slot,
                role: item.roles.sorted(by: { $0.rawValue < $1.rawValue }).first ?? .shirt,
                itemID: item.id,
                orderWithinSlot: order
            )
        }

        return Outfit(
            layers: layers,
            representation: representation,
            request: request,
            practicalNotes: caveats,
            status: .proposed,
            createdAt: createdAt
        )
    }
}

/// The narrow, requirements-only entry point to the recommendation engine.
///
/// It exists for callers that have nothing but an `OutfitRequirements` — no
/// profile, no session, no released feedback. It does not implement any
/// selection logic of its own: it hands the request to
/// `StyleRecommendationEngine` with an empty context and flattens the answer.
///
/// Because the context is empty, the scored engine has nothing to weigh beyond
/// role fit, availability, and the warmth minimum the requirements carry, and
/// its tie-break rule — closet order — is what decides. That is the honest
/// meaning of "deterministic fallback": the same code path, with less to say.
public struct OutfitRecommendationEngine: Sendable {
    private let engine: StyleRecommendationEngine

    public init() {
        self.engine = StyleRecommendationEngine()
    }

    /// Builds one complete look, or returns nil when the closet cannot make one.
    ///
    /// Returning nil rather than a partial outfit is the point: a look missing
    /// its shoes is not a smaller answer, it is a wrong one. The richer entry
    /// point returns the specific missing role instead of nil.
    public func recommend(
        from items: [ClosetItem],
        for requirements: OutfitRequirements
    ) -> OutfitRecommendation? {
        let context = RecommendationContext(closet: items, requirements: requirements)
        guard let styled = engine.recommend(context).look else { return nil }
        return OutfitRecommendation(
            items: styled.items,
            reasons: styled.reason.clauses.map(\.text),
            caveats: styled.caveats
        )
    }

    /// The same request, answered with everything the engine can reason about:
    /// the style system, the live session, released feedback, and the full
    /// structured explanation.
    public func recommend(_ context: RecommendationContext) -> RecommendationOutcome {
        engine.recommend(context)
    }

    /// Items that could take a role in this look, best first — the shortlist
    /// behind a Swap tray.
    public func alternatives(
        to item: ClosetItem,
        in closet: [ClosetItem],
        for requirements: OutfitRequirements
    ) -> [ClosetItem] {
        let context = RecommendationContext(closet: closet, requirements: requirements)
        guard let styled = engine.recommend(context).look,
              let layer = styled.outfit.layer(forItemID: item.id),
              let alternatives = styled.alternatives(forLayerID: layer.id)
        else {
            // The item is not in the current look, so fall back to the plain
            // question: what else can do this item's jobs today?
            return closet
                .wearableToday()
                .filter { $0.id != item.id && !$0.roles.isDisjoint(with: item.roles) }
                .sorted { $0.name < $1.name }
        }
        return alternatives.options.map(\.item)
    }
}
