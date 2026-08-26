import Foundation

/// A five-point signal. `unknown` is expected: the user skipped it.
public enum FeedbackRating: Int, Sendable, CaseIterable, Codable, Hashable, Comparable {
    case bad = 1
    case poor = 2
    case okay = 3
    case good = 4
    case great = 5

    public static func < (lhs: FeedbackRating, rhs: FeedbackRating) -> Bool { lhs.rawValue < rhs.rawValue }

    public var isPositive: Bool { self >= .good }

    /// Lumii's interface is lowercase throughout, so the name is authored here
    /// rather than derived from the case name at the call site.
    public var displayName: String {
        switch self {
        case .bad: "bad"
        case .poor: "poor"
        case .okay: "okay"
        case .good: "good"
        case .great: "great"
        }
    }
}

/// How the day's temperature actually went.
public enum TemperatureExperience: String, Sendable, CaseIterable, Codable, Hashable {
    case tooCold
    case slightlyCold
    case right
    case slightlyWarm
    case tooWarm

    public var displayName: String {
        switch self {
        case .tooCold: "too cold"
        case .slightlyCold: "a bit cold"
        case .right: "right"
        case .slightlyWarm: "a bit warm"
        case .tooWarm: "too warm"
        }
    }
}

/// Whether Lumii may learn from this day.
///
/// The default is `notGranted`. Silence is not consent: feedback the user
/// recorded but did not release is history they can read, not training signal.
public enum LearningPermission: String, Sendable, CaseIterable, Codable, Hashable {
    /// Recorded for the user's own history only.
    case notGranted
    /// The user explicitly allowed Lumii to learn from this.
    case granted
    /// "Do not learn from this" — an explicit exception, stronger than silence.
    case exception

    public var allowsLearning: Bool { self == .granted }
}

/// The optional, low-friction reality check at the end of a wear.
public struct WearFeedback: Identifiable, Sendable, Equatable, Codable, Hashable {
    public let id: UUID
    public let outfitID: UUID
    public let recordedAt: Date

    /// The only answer that is never optional.
    public var wasWorn: Bool

    public var comfortAtStart: FeedbackRating?
    public var comfortAtEnd: FeedbackRating?
    public var confidence: FeedbackRating?
    public var temperature: TemperatureExperience?
    public var movement: FeedbackRating?
    public var support: FeedbackRating?
    public var coverage: FeedbackRating?
    public var occasionFit: FeedbackRating?
    public var wouldRepeat: Bool?

    /// The user's own words. Never rewritten, never summarised over.
    public var note: UserWording

    /// What the feedback is actually about, when the user attributed it —
    /// the rise, the neckline, the layer — so a single bad day never gets read
    /// as a verdict on a whole aesthetic.
    public var attributedToLayerIDs: [UUID]

    /// Explicit. Defaults to not granted.
    public private(set) var learningPermission: LearningPermission

    public init(
        id: UUID = UUID(),
        outfitID: UUID,
        recordedAt: Date = Date(),
        wasWorn: Bool,
        comfortAtStart: FeedbackRating? = nil,
        comfortAtEnd: FeedbackRating? = nil,
        confidence: FeedbackRating? = nil,
        temperature: TemperatureExperience? = nil,
        movement: FeedbackRating? = nil,
        support: FeedbackRating? = nil,
        coverage: FeedbackRating? = nil,
        occasionFit: FeedbackRating? = nil,
        wouldRepeat: Bool? = nil,
        note: String = "",
        attributedToLayerIDs: [UUID] = [],
        learningPermission: LearningPermission = .notGranted
    ) {
        self.id = id
        self.outfitID = outfitID
        self.recordedAt = recordedAt
        self.wasWorn = wasWorn
        self.comfortAtStart = comfortAtStart
        self.comfortAtEnd = comfortAtEnd
        self.confidence = confidence
        self.temperature = temperature
        self.movement = movement
        self.support = support
        self.coverage = coverage
        self.occasionFit = occasionFit
        self.wouldRepeat = wouldRepeat
        self.note = UserWording(note, writtenAt: recordedAt)
        self.attributedToLayerIDs = attributedToLayerIDs
        self.learningPermission = learningPermission
    }

    /// The user granting permission. An explicit act, by design.
    public mutating func grantLearningPermission() {
        learningPermission = .granted
    }

    /// "Do not learn from this one." Stronger than never having answered.
    public mutating func markAsException() {
        learningPermission = .exception
    }

    public mutating func withdrawLearningPermission() {
        learningPermission = .notGranted
    }

    /// Whether the day held together, when there is enough to say so.
    /// Returns nil rather than inventing a verdict.
    public var wentWell: Bool? {
        let signals = [comfortAtEnd, confidence, movement, occasionFit].compactMap { $0 }
        guard !signals.isEmpty else { return wouldRepeat }
        return signals.allSatisfy(\.isPositive)
    }

    /// Where the outfit degraded over the day, when both ends are known.
    public var comfortDegraded: Bool? {
        guard let comfortAtStart, let comfortAtEnd else { return nil }
        return comfortAtEnd < comfortAtStart
    }
}

/// Feedback that is allowed to shape future recommendations.
///
/// The initialiser is failable and there is no other way in. Anything that
/// learns takes `[LearnableFeedback]`, so passing feedback the user has not
/// released is not a mistake you can make — it will not type-check.
public struct LearnableFeedback: Identifiable, Sendable, Equatable, Hashable {
    public let feedback: WearFeedback

    public var id: UUID { feedback.id }

    /// Fails unless the user explicitly granted learning permission.
    public init?(_ feedback: WearFeedback) {
        guard feedback.learningPermission.allowsLearning else { return nil }
        self.feedback = feedback
    }
}

/// Everything the user has recorded, with the learning boundary drawn through
/// the middle of it.
///
/// `all` is for the user's own history surfaces. `learnable` is the only thing
/// a recommendation may read, and its element type makes that structural rather
/// than a convention someone has to remember.
public struct FeedbackLedger: Sendable, Equatable {
    public private(set) var entries: [WearFeedback]

    public init(entries: [WearFeedback] = []) {
        self.entries = entries
    }

    /// Everything, for display and for the user's own review. Never for learning.
    public var all: [WearFeedback] { entries }

    /// The only feedback anything that shapes recommendations may use.
    public var learnable: [LearnableFeedback] {
        entries.compactMap(LearnableFeedback.init)
    }

    /// Days the user marked as exceptions. Useful to show honestly ("I left
    /// that day out"), never useful to learn from.
    public var exceptions: [WearFeedback] {
        entries.filter { $0.learningPermission == .exception }
    }

    /// Recorded but not released. The correct place to ask, once, if the user
    /// wants Lumii to learn from a day — not to quietly use it.
    public var awaitingPermission: [WearFeedback] {
        entries.filter { $0.learningPermission == .notGranted }
    }

    public mutating func record(_ feedback: WearFeedback) {
        entries.removeAll { $0.id == feedback.id }
        entries.append(feedback)
    }

    public mutating func remove(id feedbackID: UUID) {
        entries.removeAll { $0.id == feedbackID }
    }

    /// Learnable feedback about one outfit, most recent first, so recency can
    /// win over an older contradicting signal.
    public func learnable(forOutfitID outfitID: UUID) -> [LearnableFeedback] {
        learnable
            .filter { $0.feedback.outfitID == outfitID }
            .sorted { $0.feedback.recordedAt > $1.feedback.recordedAt }
    }
}

extension FeedbackLedger: Codable {
    private enum CodingKeys: String, CodingKey { case entries }
}
