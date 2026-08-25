import Foundation

// MARK: - Constraint vocabulary

public enum MovementDemand: String, Sendable, CaseIterable, Codable, Hashable {
    case sitting
    case sittingAfterEating
    case walking
    case standingLong
    case stairs
    case reaching
    case bending
    case dancing
    case driving
    case cycling
    case sports
    case carryingThings

    public var displayName: String {
        switch self {
        case .sittingAfterEating: "sitting after eating"
        case .standingLong: "standing for a while"
        case .carryingThings: "carrying things"
        default: rawValue
        }
    }
}

/// How the user says their body feels today. Their words drive this; Lumii does
/// not infer a body state, and it makes no medical or moral claim about one.
public enum BodyStateSignal: String, Sendable, CaseIterable, Codable, Hashable {
    case bloated
    case tender
    case tired
    case sensorySensitive
    case runningHot
    case runningCold
    case swollen
    case wantingCompression
    case avoidingCompression
    case soreFeet

    public var displayName: String {
        switch self {
        case .sensorySensitive: "sensory-sensitive"
        case .runningHot: "running hot"
        case .runningCold: "running cold"
        case .wantingCompression: "wanting compression"
        case .avoidingCompression: "avoiding compression"
        case .soreFeet: "sore feet"
        default: rawValue
        }
    }
}

public enum ComfortPriority: String, Sendable, CaseIterable, Codable, Hashable {
    case looseWaistband
    case noTightBand
    case softFabricOnly
    case noItch
    case breathable
    case supportive
    case easyBathroomAccess
    case noAdhesive
    case shoesForDistance
}

public enum CoveragePreference: String, Sendable, CaseIterable, Codable, Hashable {
    case moreCoverage
    case asUsual
    case lessCoverage
    case coverStomach
    case coverArms
    case coverLegs
    case coverBack
}

/// What the day asks of the clothes, temperature-wise. Deliberately coarse:
/// a precise number would be a claim Lumii cannot make without a forecast.
public enum WarmthNeed: String, Sendable, CaseIterable, Codable, Hashable {
    case cold
    case cool
    case mild
    case warm
    case hot
    /// The day changes enough that removable layers are the answer.
    case variableNeedsLayers

    public var requiresWarmLayer: Bool {
        switch self {
        case .cold, .cool, .variableNeedsLayers: true
        case .mild, .warm, .hot: false
        }
    }

    /// The minimum warmth of the outer layer, on the 0-5 capture scale.
    public var minimumOuterLayerWarmth: WarmthLevel {
        switch self {
        case .cold: .warm
        case .cool: .moderate
        case .variableNeedsLayers: .light
        case .mild, .warm, .hot: .none
        }
    }
}

/// How much of getting ready the user wants to do this session.
///
/// Scope narrows what Lumii *offers first*; it never removes a category from
/// what the user can add later in the same session.
public enum GettingReadyScope: String, Sendable, CaseIterable, Codable, Hashable {
    case fastClothesAndShoes
    case outfitWithLayers
    case fullLook

    public var displayName: String {
        switch self {
        case .fastClothesAndShoes: "Clothes and shoes"
        case .outfitWithLayers: "Layers and accessories"
        case .fullLook: "The full look"
        }
    }
}

public enum StyleIntent: String, Sendable, CaseIterable, Codable, Hashable {
    case effortless
    case softFeminine
    case preppyPolished
    case aLittleHot
    case workAppropriate
    case authoritative
    case invisible
    case playful
    case lowEffort
    case experimental
    case photoReady
    case physicallyUnrestricted

    public var displayName: String {
        switch self {
        case .softFeminine: "soft feminine"
        case .preppyPolished: "preppy-polished"
        case .aLittleHot: "a little hot"
        case .workAppropriate: "work-appropriate"
        case .lowEffort: "low effort"
        case .photoReady: "photo-ready"
        case .physicallyUnrestricted: "physically unrestricted"
        default: rawValue
        }
    }
}

/// The stretch of time the outfit has to survive.
public struct TimeWindow: Sendable, Equatable, Codable, Hashable {
    public let start: Date
    public let end: Date

    public init(start: Date, end: Date) {
        self.start = start
        self.end = max(start, end)
    }

    public var duration: TimeInterval { end.timeIntervalSince(start) }

    /// Long days are where outfits actually fail: shoes, waistbands, layers.
    public var isLongDay: Bool { duration >= 8 * 3600 }

    public func contains(_ date: Date) -> Bool { date >= start && date <= end }
}

// MARK: - Extracted constraints

/// What Lumii read out of the request, as editable candidates.
///
/// Every field is `Attributed`, so a constraint Lumii guessed and a constraint
/// the user typed are never confused. Editing one on screen is a confirmation,
/// which is why `confirm` is the editing verb throughout.
public struct RequestConstraints: Sendable, Equatable, Codable, Hashable {
    public var occasion: Attributed<String>?
    public var activity: Attributed<String>?
    public var movementDemands: [Attributed<MovementDemand>]
    public var bodyState: [Attributed<BodyStateSignal>]
    public var comfortPriorities: [Attributed<ComfortPriority>]
    public var coverage: Attributed<CoveragePreference>?
    public var warmthNeeds: Attributed<WarmthNeed>?
    public var effortScope: Attributed<GettingReadyScope>?
    public var intent: [Attributed<StyleIntent>]
    public var timeWindow: Attributed<TimeWindow>?

    public init(
        occasion: Attributed<String>? = nil,
        activity: Attributed<String>? = nil,
        movementDemands: [Attributed<MovementDemand>] = [],
        bodyState: [Attributed<BodyStateSignal>] = [],
        comfortPriorities: [Attributed<ComfortPriority>] = [],
        coverage: Attributed<CoveragePreference>? = nil,
        warmthNeeds: Attributed<WarmthNeed>? = nil,
        effortScope: Attributed<GettingReadyScope>? = nil,
        intent: [Attributed<StyleIntent>] = [],
        timeWindow: Attributed<TimeWindow>? = nil
    ) {
        self.occasion = occasion
        self.activity = activity
        self.movementDemands = movementDemands
        self.bodyState = bodyState
        self.comfortPriorities = comfortPriorities
        self.coverage = coverage
        self.warmthNeeds = warmthNeeds
        self.effortScope = effortScope
        self.intent = intent
        self.timeWindow = timeWindow
    }

    public var isEmpty: Bool {
        occasion == nil && activity == nil && movementDemands.isEmpty && bodyState.isEmpty
            && comfortPriorities.isEmpty && coverage == nil && warmthNeeds == nil
            && effortScope == nil && intent.isEmpty && timeWindow == nil
    }

    /// Constraints Lumii guessed and the user has not looked at yet — exactly
    /// what a "here is what I understood, change anything" strip should show.
    public var unconfirmedSummaries: [String] {
        var summaries: [String] = []
        if let occasion, !occasion.isUserConfirmed { summaries.append("occasion: \(occasion.value)") }
        if let activity, !activity.isUserConfirmed { summaries.append("activity: \(activity.value)") }
        if let coverage, !coverage.isUserConfirmed { summaries.append("coverage: \(coverage.value.rawValue)") }
        if let warmthNeeds, !warmthNeeds.isUserConfirmed { summaries.append("warmth: \(warmthNeeds.value.rawValue)") }
        if let effortScope, !effortScope.isUserConfirmed { summaries.append("scope: \(effortScope.value.displayName)") }
        summaries += movementDemands.filter { !$0.isUserConfirmed }.map { "movement: \($0.value.displayName)" }
        summaries += bodyState.filter { !$0.isUserConfirmed }.map { "body state: \($0.value.displayName)" }
        summaries += intent.filter { !$0.isUserConfirmed }.map { "vibe: \($0.value.displayName)" }
        return summaries
    }

    public var confirmedIntents: [StyleIntent] {
        intent.compactMap(\.confirmedValue)
    }

    public var allIntents: [StyleIntent] { intent.map(\.value) }
    public var allBodyState: [BodyStateSignal] { bodyState.map(\.value) }
    public var allMovementDemands: [MovementDemand] { movementDemands.map(\.value) }
}

// MARK: - Style request

/// One thing the user asked for, in their words, plus what Lumii made of it.
///
/// `originalText` is a `let` with no setter anywhere on this type. Editing a
/// constraint changes `constraints`; it can never reach back and rewrite what
/// the user actually said.
public struct StyleRequest: Identifiable, Sendable, Equatable, Codable, Hashable {
    public let id: UUID
    /// Exactly what the user typed, untrimmed and unedited.
    public let originalText: String
    /// Editable candidates derived from `originalText`.
    public var constraints: RequestConstraints
    /// Temporary context for this session only. Expires; never promoted to a
    /// preference without an explicit `UserConfirmation`.
    public var sessionContext: SessionContext
    public let createdAt: Date

    public init(
        id: UUID = UUID(),
        originalText: String,
        constraints: RequestConstraints = RequestConstraints(),
        sessionContext: SessionContext = SessionContext(),
        createdAt: Date = Date()
    ) {
        self.id = id
        self.originalText = originalText
        self.constraints = constraints
        self.sessionContext = sessionContext
        self.createdAt = createdAt
    }

    /// A request with no words in it is not a request.
    public var isUsable: Bool {
        !originalText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// The stretch of time the outfit must survive, from the constraints or the
    /// session context.
    public var timeWindow: TimeWindow? {
        constraints.timeWindow?.value ?? sessionContext.timeWindow
    }

    /// The narrow, deterministic requirements the outfit engine consumes.
    ///
    /// Derived, not stored: the engine reads a translation of the request, and
    /// the request itself stays the user's.
    public func requirements(defaultRequiresShoes: Bool = true) -> OutfitRequirements {
        OutfitRequirements(
            needsWarmLayer: constraints.warmthNeeds?.value.requiresWarmLayer ?? false,
            requiresShoes: defaultRequiresShoes,
            scope: constraints.effortScope?.value ?? .outfitWithLayers,
            minimumOuterLayerWarmth: constraints.warmthNeeds?.value.minimumOuterLayerWarmth ?? .none
        )
    }
}

// MARK: - Engine requirements

/// The deterministic, machine-checkable shape of what an outfit must contain.
///
/// Kept separate from `StyleRequest` on purpose. The engine should never be
/// handed the user's raw sentence and left to interpret it; interpretation is a
/// visible, editable step that happens first.
public struct OutfitRequirements: Sendable, Equatable, Codable, Hashable {
    public var needsWarmLayer: Bool
    public var requiresShoes: Bool
    public var scope: GettingReadyScope
    public var minimumOuterLayerWarmth: WarmthLevel

    public init(
        needsWarmLayer: Bool,
        requiresShoes: Bool,
        scope: GettingReadyScope = .outfitWithLayers,
        minimumOuterLayerWarmth: WarmthLevel = .none
    ) {
        self.needsWarmLayer = needsWarmLayer
        self.requiresShoes = requiresShoes
        self.scope = scope
        self.minimumOuterLayerWarmth = minimumOuterLayerWarmth
    }

    /// Categories that must be filled, in the order Lumii asks for them.
    public var requiredCategories: [ClosetCategory] {
        var categories: [ClosetCategory] = [.top, .bottom]
        if needsWarmLayer { categories.append(.layer) }
        if requiresShoes { categories.append(.shoes) }
        return categories
    }
}
