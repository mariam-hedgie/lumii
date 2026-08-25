import Foundation

// MARK: - Stable identity

/// Deterministic UUIDs derived from what a thing *is* rather than when it was made.
///
/// The recommendation engine must return an identical answer for an identical
/// question. Random layer, note, and dependency identifiers would break that
/// for no benefit, so every identifier the engine mints is a hash of the parts
/// that define it.
enum StableID {
    /// FNV-1a over the joined components, run twice with different offsets to
    /// fill 128 bits, then stamped as a version-4-shaped UUID.
    static func make(_ components: String...) -> UUID {
        make(components)
    }

    static func make(_ components: [String]) -> UUID {
        let seed = components.joined(separator: "\u{1}")
        let high = fnv1a(seed, offset: 0xcbf2_9ce4_8422_2325)
        let low = fnv1a(seed + "\u{2}", offset: 0x84222325cbf29ce4)

        var bytes = [UInt8]()
        bytes.reserveCapacity(16)
        for shift in stride(from: 56, through: 0, by: -8) { bytes.append(UInt8((high >> UInt64(shift)) & 0xff)) }
        for shift in stride(from: 56, through: 0, by: -8) { bytes.append(UInt8((low >> UInt64(shift)) & 0xff)) }

        // Version 4 / RFC-4122 variant bits, so the value is a well-formed UUID.
        bytes[6] = (bytes[6] & 0x0f) | 0x40
        bytes[8] = (bytes[8] & 0x3f) | 0x80

        return UUID(uuid: (
            bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
            bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]
        ))
    }

    private static func fnv1a(_ text: String, offset: UInt64) -> UInt64 {
        var hash = offset
        for byte in Array(text.utf8) {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01b3
        }
        return hash
    }
}

// MARK: - Factors

/// The kinds of consideration the engine is allowed to weigh.
///
/// This is an enum rather than a free string so that "why this?" can be
/// rendered, grouped, filtered, and tested. Reasoning that cannot be named as
/// one of these has no route into a score.
public enum ScoringFactorKind: String, Sendable, CaseIterable, Codable, Hashable, Comparable {
    /// The item can genuinely take the role this slot asks for.
    case roleFit
    /// One item covering more than one job in the same look.
    case multiRole
    /// Clean beats worn-but-rewearable, all else equal.
    case freshness
    /// Warmth against the warmth the day was described as needing.
    case warmth
    /// Formality against what the occasion expects.
    case occasion
    /// Sitting, walking, stairs, carrying — what the day asks the body to do.
    case movement
    /// The user's stated comfort priorities.
    case comfort
    /// How the user said their body feels today.
    case bodyState
    /// How much the user wants covered.
    case coverage
    /// A saved fit rule: love, usually avoid, only with a solution.
    case fitRule
    /// An active style direction from the personal style system.
    case styleDirection
    /// The user's saved palette.
    case palette
    /// A saved occasion mode or outfit formula.
    case formula
    /// Effort to wear and to reset afterwards.
    case effort
    /// Feedback the user explicitly released for learning.
    case learnedFeedback
    /// A live, unexpired session override.
    case sessionOverride
    /// Whether the pieces read as one look together.
    case coherence

    private var order: Int { ScoringFactorKind.allCases.firstIndex(of: self) ?? 0 }

    public static func < (lhs: ScoringFactorKind, rhs: ScoringFactorKind) -> Bool { lhs.order < rhs.order }

    public var displayName: String {
        switch self {
        case .roleFit: "Role"
        case .multiRole: "Doing two jobs"
        case .freshness: "Ready to wear"
        case .warmth: "Warmth"
        case .occasion: "Occasion"
        case .movement: "Movement"
        case .comfort: "Comfort"
        case .bodyState: "How you feel today"
        case .coverage: "Coverage"
        case .fitRule: "Your fit rules"
        case .styleDirection: "Your style directions"
        case .palette: "Your palette"
        case .formula: "Your formula"
        case .effort: "Effort"
        case .learnedFeedback: "What you told Lumii to learn"
        case .sessionOverride: "Just for today"
        case .coherence: "How it reads together"
        }
    }
}

/// Which way a factor pushed.
public enum FactorDirection: String, Sendable, CaseIterable, Codable, Hashable {
    case supports
    case opposes
    /// Considered, but the evidence is not there. Contributes nothing.
    case unknown
}

/// Where a factor's authority comes from.
///
/// Nothing enters a score without one of these, which is how "traceable to a
/// rule or a user-approved input" is enforced rather than asserted.
public enum FactorEvidence: Sendable, Equatable, Codable, Hashable {
    /// The user said it: a confirmed attribute, a confirmed constraint, a saved rule.
    case userConfirmed(String)
    /// A deterministic rule in the engine, named.
    case rule(String)
    /// A derived value, with how sure Lumii is about it.
    case derived(String, Confidence)
    /// Nothing to go on.
    case unknown(String)

    public var summary: String {
        switch self {
        case .userConfirmed(let text): "you confirmed: \(text)"
        case .rule(let text): text
        case .derived(let text, let confidence): "\(text) (\(confidence.rawValue) confidence)"
        case .unknown(let text): "not known: \(text)"
        }
    }

    /// How much a factor resting on this evidence is allowed to move the score.
    ///
    /// A guess moves the answer less than a fact. An unknown moves it not at all.
    public var strength: Double {
        switch self {
        case .userConfirmed, .rule: 1.0
        case .derived(_, let confidence):
            switch confidence {
            case .certain: 1.0
            case .high: 0.8
            case .medium: 0.6
            case .low: 0.35
            case .unknown: 0.0
            }
        case .unknown: 0.0
        }
    }

    public var isUnknown: Bool {
        if case .unknown = self { return true }
        if case .derived(_, .unknown) = self { return true }
        return false
    }
}

/// One named, signed, traceable contribution to a score.
public struct ScoreFactor: Sendable, Equatable, Codable, Hashable {
    public let kind: ScoringFactorKind
    public let direction: FactorDirection
    /// The signed contribution, already scaled by evidence strength.
    public let contribution: Double
    public let evidence: FactorEvidence
    /// Plain language, for a "why this?" panel. Never the only representation.
    public let detail: String

    public init(
        kind: ScoringFactorKind,
        direction: FactorDirection,
        contribution: Double,
        evidence: FactorEvidence,
        detail: String
    ) {
        self.kind = kind
        self.direction = direction
        self.contribution = contribution
        self.evidence = evidence
        self.detail = detail
    }

    /// A factor that pushed for something, scaled by how good the evidence is.
    static func supports(
        _ kind: ScoringFactorKind,
        _ weight: Double,
        evidence: FactorEvidence,
        detail: String
    ) -> ScoreFactor {
        ScoreFactor(
            kind: kind,
            direction: evidence.isUnknown ? .unknown : .supports,
            contribution: abs(weight) * evidence.strength,
            evidence: evidence,
            detail: detail
        )
    }

    /// A factor that pushed against something.
    static func opposes(
        _ kind: ScoringFactorKind,
        _ weight: Double,
        evidence: FactorEvidence,
        detail: String
    ) -> ScoreFactor {
        ScoreFactor(
            kind: kind,
            direction: evidence.isUnknown ? .unknown : .opposes,
            contribution: -abs(weight) * evidence.strength,
            evidence: evidence,
            detail: detail
        )
    }

    /// Something the engine looked at and could not judge. Contributes nothing,
    /// and says so, rather than quietly guessing a value.
    static func undetermined(
        _ kind: ScoringFactorKind,
        detail: String,
        because reason: String
    ) -> ScoreFactor {
        ScoreFactor(
            kind: kind,
            direction: .unknown,
            contribution: 0,
            evidence: .unknown(reason),
            detail: detail
        )
    }
}

// MARK: - Scores

/// Everything that was weighed about one piece in one look.
public struct ItemScore: Sendable, Equatable, Codable, Hashable {
    public let itemID: UUID
    public let itemName: String
    /// The job it is doing in this look.
    public let role: GarmentRole
    public let layerID: UUID
    public let factors: [ScoreFactor]

    public init(itemID: UUID, itemName: String, role: GarmentRole, layerID: UUID, factors: [ScoreFactor]) {
        self.itemID = itemID
        self.itemName = itemName
        self.role = role
        self.layerID = layerID
        self.factors = factors
    }

    public var total: Double { factors.reduce(0) { $0 + $1.contribution } }

    /// The single factor that mattered most, in either direction.
    public var decisiveFactor: ScoreFactor? {
        factors
            .filter { $0.direction != .unknown }
            .max { lhs, rhs in
                let byMagnitude = abs(lhs.contribution).comparableValue == abs(rhs.contribution).comparableValue
                return byMagnitude ? lhs.kind > rhs.kind : abs(lhs.contribution) < abs(rhs.contribution)
            }
    }

    /// Considerations that were looked at and left undetermined. Shown, not hidden.
    public var unknowns: [ScoreFactor] { factors.filter { $0.direction == .unknown } }
}

/// The structured explanation of a whole look.
///
/// The engine emits this instead of a formatted string so that "why this?" can
/// be rendered honestly by the UI and asserted directly by tests.
public struct OutfitScore: Sendable, Equatable, Codable, Hashable {
    public let itemScores: [ItemScore]
    /// Factors about the combination rather than any one piece.
    public let lookFactors: [ScoreFactor]

    public init(itemScores: [ItemScore], lookFactors: [ScoreFactor]) {
        self.itemScores = itemScores
        self.lookFactors = lookFactors
    }

    public var total: Double {
        itemScores.reduce(0) { $0 + $1.total } + lookFactors.reduce(0) { $0 + $1.contribution }
    }

    public var allFactors: [ScoreFactor] {
        itemScores.flatMap(\.factors) + lookFactors
    }

    /// Every factor that moved the answer, strongest first. The data behind a
    /// "why this?" panel.
    public var contributingFactors: [ScoreFactor] {
        allFactors
            .filter { $0.direction != .unknown }
            .sorted { lhs, rhs in
                let left = abs(lhs.contribution).comparableValue
                let right = abs(rhs.contribution).comparableValue
                if left != right { return left > right }
                if lhs.kind != rhs.kind { return lhs.kind < rhs.kind }
                return lhs.detail < rhs.detail
            }
    }

    /// What the engine weighed per kind, so a UI can group the explanation.
    public func contribution(of kind: ScoringFactorKind) -> Double {
        allFactors.filter { $0.kind == kind }.reduce(0) { $0 + $1.contribution }
    }

    public var unknowns: [ScoreFactor] { allFactors.filter { $0.direction == .unknown } }

    public func score(forItemID itemID: UUID) -> ItemScore? {
        itemScores.first { $0.itemID == itemID }
    }
}

// MARK: - Float comparison

extension Double {
    /// Scores are compared on a fixed grid so that floating-point noise can
    /// never decide a recommendation. Ties are then broken explicitly.
    var comparableValue: Int64 {
        Int64((self * 1_000_000).rounded())
    }
}
