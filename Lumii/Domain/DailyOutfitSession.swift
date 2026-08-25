import Foundation

/// What came back from asking for today's outfit.
public enum DailyOutfitSessionOutcome: Sendable, Equatable {
    /// The user gave Lumii nothing to work with.
    case invalidRequest
    /// The closet is missing exactly one thing. Lumii asks for that one thing
    /// rather than presenting an empty state.
    case needsCapture(role: ClosetCategory)
    /// A complete look, with the user's original request attached to it.
    case outfit(request: StyleRequest, recommendation: OutfitRecommendation)
}

/// One pass of the daily loop: a request in, one complete idea out.
public struct DailyOutfitSession: Sendable {
    public let closet: [ClosetItem]
    public let engine: OutfitRecommendationEngine

    public init(closet: [ClosetItem], engine: OutfitRecommendationEngine = OutfitRecommendationEngine()) {
        self.closet = closet
        self.engine = engine
    }

    /// Answers a request, or names the single next thing Lumii needs.
    public func submit(
        _ request: StyleRequest,
        requirements: OutfitRequirements,
        profile: PersonalStyleSystem = PersonalStyleSystem(),
        feedback: FeedbackLedger = FeedbackLedger(),
        wornHistory: [Outfit] = [],
        now: Date = Date()
    ) -> DailyOutfitSessionOutcome {
        guard request.isUsable else {
            return .invalidRequest
        }

        // Ask for the first missing required role, in wearing order, so a new
        // user is asked for one specific thing instead of a whole wardrobe.
        for category in requirements.requiredCategories {
            guard closet.contains(where: { $0.category == category && $0.isWearableToday }) else {
                return .needsCapture(role: category)
            }
        }

        let outcome = styled(
            request,
            requirements: requirements,
            profile: profile,
            feedback: feedback,
            wornHistory: wornHistory,
            now: now
        )
        guard let look = outcome.look else {
            return .needsCapture(role: .top)
        }

        return .outfit(
            request: request,
            recommendation: OutfitRecommendation(
                items: look.items,
                reasons: look.reason.clauses.map(\.text),
                caveats: look.caveats
            )
        )
    }

    /// The same pass, keeping the full structured answer: every factor, the
    /// dependency graph, the ranked swaps, and the honest gaps.
    ///
    /// `submit` is the flat projection of this; nothing decides anything here
    /// that the structured answer does not also record.
    public func styled(
        _ request: StyleRequest,
        requirements: OutfitRequirements? = nil,
        profile: PersonalStyleSystem = PersonalStyleSystem(),
        feedback: FeedbackLedger = FeedbackLedger(),
        wornHistory: [Outfit] = [],
        now: Date = Date()
    ) -> RecommendationOutcome {
        engine.recommend(
            RecommendationContext(
                closet: closet,
                request: request,
                requirements: requirements,
                profile: profile,
                ledger: feedback,
                wornHistory: wornHistory,
                now: now
            )
        )
    }

    /// Convenience for a raw composer string. The text is stored verbatim on
    /// the `StyleRequest`; nothing here trims or rewrites it.
    public func submit(
        request text: String,
        requirements: OutfitRequirements
    ) -> DailyOutfitSessionOutcome {
        submit(StyleRequest(originalText: text), requirements: requirements)
    }
}
