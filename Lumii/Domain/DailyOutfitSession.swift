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
        requirements: OutfitRequirements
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

        guard let recommendation = engine.recommend(from: closet, for: requirements) else {
            return .needsCapture(role: .top)
        }

        return .outfit(request: request, recommendation: recommendation)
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
