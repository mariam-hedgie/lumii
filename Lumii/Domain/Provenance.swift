import Foundation

// MARK: - Provenance

/// Where a stored attribute value came from.
///
/// This is the integrity spine of the whole product: nothing Lumii derives may
/// ever be presented as something the user said. `userConfirmed` is reachable
/// only through an explicit confirmation call — see `Attributed.confirm(_:at:)`.
public enum AttributeProvenance: String, Sendable, Codable, CaseIterable, Hashable {
    /// Structured data a retailer or product listing supplied.
    case retailerProvided
    /// Proposed by on-device image analysis. A proposal, never a fact.
    case imageInferred
    /// Read by Lumii out of a sentence the user wrote. A reading of their
    /// words, not the words themselves — `UserWording` still holds those
    /// verbatim, and this value stays non-authoritative until confirmed.
    case textInferred
    /// The user said or accepted this. The only authoritative provenance.
    case userConfirmed
    /// Lumii does not know. A valid, expected, honest answer.
    case unknown

    /// True when the value is authoritative because the user stands behind it.
    public var isAuthoritative: Bool { self == .userConfirmed }

    /// Plain-language wording for an explanation surface.
    public var explanation: String {
        switch self {
        case .retailerProvided: "from the product listing"
        case .imageInferred: "lumii's guess from the photo"
        case .textInferred: "lumii read this from what you wrote"
        case .userConfirmed: "you confirmed this"
        case .unknown: "not known yet"
        }
    }
}

/// The provenances an *inference* is allowed to carry.
///
/// This enum deliberately has no `userConfirmed` case. Because
/// `Attributed.propose(_:from:confidence:)` accepts only a `DerivedProvenance`,
/// it is structurally impossible to write an inference into an attribute as
/// though the user had confirmed it.
public enum DerivedProvenance: String, Sendable, Codable, CaseIterable, Hashable {
    case retailerProvided
    case imageInferred
    case textInferred
    case unknown

    public var provenance: AttributeProvenance {
        switch self {
        case .retailerProvided: .retailerProvided
        case .imageInferred: .imageInferred
        case .textInferred: .textInferred
        case .unknown: .unknown
        }
    }
}

// MARK: - Confidence

/// How sure Lumii is about a value. `unknown` is a first-class, expected result.
public enum Confidence: String, Sendable, Codable, CaseIterable, Hashable, Comparable {
    case unknown
    case low
    case medium
    case high
    /// Reserved for facts the user stated directly.
    case certain

    private var rank: Int {
        switch self {
        case .unknown: 0
        case .low: 1
        case .medium: 2
        case .high: 3
        case .certain: 4
        }
    }

    public static func < (lhs: Confidence, rhs: Confidence) -> Bool { lhs.rank < rhs.rank }

    /// Whether this confidence is strong enough to state without a caveat.
    public var isStatableWithoutCaveat: Bool { self >= .high }
}

// MARK: - Proposal

/// An inference waiting for the user to accept or reject it.
///
/// A proposal is what an inference becomes when the attribute it targets is
/// already user-confirmed. It is held alongside the confirmed value rather than
/// replacing it, so the user's answer is never quietly overwritten.
public struct AttributeProposal<Value: Sendable & Equatable>: Sendable, Equatable {
    public let value: Value
    public let provenance: DerivedProvenance
    public let confidence: Confidence
    public let proposedAt: Date

    public init(
        value: Value,
        provenance: DerivedProvenance,
        confidence: Confidence,
        proposedAt: Date = Date()
    ) {
        self.value = value
        self.provenance = provenance
        self.confidence = confidence
        self.proposedAt = proposedAt
    }
}

extension AttributeProposal: Codable where Value: Codable {
    private enum CodingKeys: String, CodingKey {
        case value, provenance, confidence, proposedAt
    }
}

extension AttributeProposal: Hashable where Value: Hashable {}

// MARK: - Attributed

/// A value that always travels with where it came from and how sure Lumii is.
///
/// Every stored property is `private(set)`; the only ways to change one are:
///
/// - `propose(_:from:confidence:at:)` — records an inference. It cannot express
///   `userConfirmed` (its parameter type has no such case), and it refuses to
///   overwrite a user-confirmed value, parking the inference in
///   `pendingProposal` instead.
/// - `confirm(_:at:)` / `acceptPendingProposal(at:)` — the explicit
///   confirmation calls. These are the *only* paths to `userConfirmed`.
public struct Attributed<Value: Sendable & Equatable>: Sendable, Equatable {
    public private(set) var value: Value
    public private(set) var provenance: AttributeProvenance
    public private(set) var confidence: Confidence
    /// True only after an explicit confirmation call.
    public private(set) var isUserConfirmed: Bool
    public private(set) var confirmedAt: Date?
    /// An inference that arrived after the user had already confirmed a value.
    /// Held for review; it has not been applied.
    public private(set) var pendingProposal: AttributeProposal<Value>?

    private init(
        value: Value,
        provenance: AttributeProvenance,
        confidence: Confidence,
        isUserConfirmed: Bool,
        confirmedAt: Date?,
        pendingProposal: AttributeProposal<Value>?
    ) {
        self.value = value
        self.provenance = provenance
        self.confidence = confidence
        self.isUserConfirmed = isUserConfirmed
        self.confirmedAt = confirmedAt
        self.pendingProposal = pendingProposal
    }

    // MARK: Construction

    /// A value Lumii derived. Never user-confirmed.
    public static func derived(
        _ value: Value,
        from provenance: DerivedProvenance,
        confidence: Confidence
    ) -> Attributed<Value> {
        Attributed(
            value: value,
            provenance: provenance.provenance,
            confidence: confidence,
            isUserConfirmed: false,
            confirmedAt: nil,
            pendingProposal: nil
        )
    }

    /// A value the user stated or accepted. The only authoritative constructor.
    public static func confirmed(_ value: Value, at date: Date = Date()) -> Attributed<Value> {
        Attributed(
            value: value,
            provenance: .userConfirmed,
            confidence: .certain,
            isUserConfirmed: true,
            confirmedAt: date,
            pendingProposal: nil
        )
    }

    /// A placeholder carrying an honest "Lumii does not know".
    public static func unknown(_ value: Value) -> Attributed<Value> {
        Attributed(
            value: value,
            provenance: .unknown,
            confidence: .unknown,
            isUserConfirmed: false,
            confirmedAt: nil,
            pendingProposal: nil
        )
    }

    // MARK: Mutation

    /// The result of offering an inference to an attribute.
    public enum ProposalOutcome: Sendable, Equatable {
        /// The attribute was not user-confirmed, so the inference was written.
        case applied
        /// The attribute is user-confirmed. The inference is parked in
        /// `pendingProposal` and the confirmed value is untouched.
        case heldForReview
    }

    /// Offers an inference. Returns what actually happened — never silently
    /// no-ops, and never overwrites a user-confirmed value.
    @discardableResult
    public mutating func propose(
        _ newValue: Value,
        from source: DerivedProvenance,
        confidence: Confidence,
        at date: Date = Date()
    ) -> ProposalOutcome {
        let proposal = AttributeProposal(
            value: newValue,
            provenance: source,
            confidence: confidence,
            proposedAt: date
        )

        guard !isUserConfirmed else {
            pendingProposal = proposal
            return .heldForReview
        }

        value = newValue
        provenance = source.provenance
        self.confidence = confidence
        pendingProposal = nil
        return .applied
    }

    /// The explicit confirmation call. This is the only way an attribute
    /// becomes user-confirmed.
    public mutating func confirm(_ newValue: Value, at date: Date = Date()) {
        value = newValue
        provenance = .userConfirmed
        confidence = .certain
        isUserConfirmed = true
        confirmedAt = date
        pendingProposal = nil
    }

    /// Confirms the value already held, without changing it.
    public mutating func confirmCurrentValue(at date: Date = Date()) {
        confirm(value, at: date)
    }

    /// Accepts a parked inference as the user's own answer. Requires the user
    /// to have acted; there is no automatic path here.
    @discardableResult
    public mutating func acceptPendingProposal(at date: Date = Date()) -> Bool {
        guard let proposal = pendingProposal else { return false }
        confirm(proposal.value, at: date)
        return true
    }

    /// Discards a parked inference without changing the confirmed value.
    @discardableResult
    public mutating func rejectPendingProposal() -> Bool {
        guard pendingProposal != nil else { return false }
        pendingProposal = nil
        return true
    }

    // MARK: Reading

    /// The value only when it is safe to state as fact.
    public var confirmedValue: Value? { isUserConfirmed ? value : nil }

    /// True when this should be shown with a caveat rather than asserted.
    public var needsCaveat: Bool { !isUserConfirmed && !confidence.isStatableWithoutCaveat }

    /// Plain-language explanation for any surface that shows this value.
    public var sourceExplanation: String { provenance.explanation }
}

// MARK: - Codable

extension Attributed: Codable where Value: Codable {
    private enum CodingKeys: String, CodingKey {
        case value, provenance, confidence, isUserConfirmed, confirmedAt, pendingProposal
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let decodedValue = try container.decode(Value.self, forKey: .value)
        let decodedProvenance = try container.decode(AttributeProvenance.self, forKey: .provenance)
        let decodedConfidence = try container.decode(Confidence.self, forKey: .confidence)
        let decodedConfirmed = try container.decodeIfPresent(Bool.self, forKey: .isUserConfirmed) ?? false
        let decodedConfirmedAt = try container.decodeIfPresent(Date.self, forKey: .confirmedAt)
        let decodedProposal = try container.decodeIfPresent(AttributeProposal<Value>.self, forKey: .pendingProposal)

        // Decoding is a trust boundary too. A record claiming to be
        // user-confirmed without `userConfirmed` provenance (or the reverse) is
        // repaired downwards, never upwards: an inference can never be promoted
        // into a user confirmation by going through JSON.
        let isConsistentlyConfirmed = decodedConfirmed && decodedProvenance == .userConfirmed

        self.init(
            value: decodedValue,
            provenance: isConsistentlyConfirmed ? .userConfirmed : (decodedProvenance == .userConfirmed ? .unknown : decodedProvenance),
            confidence: isConsistentlyConfirmed ? decodedConfidence : min(decodedConfidence, .high),
            isUserConfirmed: isConsistentlyConfirmed,
            confirmedAt: isConsistentlyConfirmed ? decodedConfirmedAt : nil,
            pendingProposal: decodedProposal
        )
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(value, forKey: .value)
        try container.encode(provenance, forKey: .provenance)
        try container.encode(confidence, forKey: .confidence)
        try container.encode(isUserConfirmed, forKey: .isUserConfirmed)
        try container.encodeIfPresent(confirmedAt, forKey: .confirmedAt)
        try container.encodeIfPresent(pendingProposal, forKey: .pendingProposal)
    }
}

extension Attributed: Hashable where Value: Hashable {}

// MARK: - User confirmation token

/// Evidence that the user took an explicit action.
///
/// Domain calls that turn something temporary into something lasting require
/// one of these, so a session constraint can never drift into a permanent
/// preference just because code forgot to ask.
public struct UserConfirmation: Sendable, Equatable, Codable, Hashable {
    /// The user's own wording for what they agreed to, when there is any.
    public let statement: String
    public let confirmedAt: Date

    public init(statement: String = "", confirmedAt: Date = Date()) {
        self.statement = statement
        self.confirmedAt = confirmedAt
    }
}
