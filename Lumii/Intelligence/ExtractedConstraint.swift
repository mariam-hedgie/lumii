import Foundation

// MARK: - Constraint values

/// One editable thing Lumii read out of a sentence.
///
/// The cases line up one-to-one with the fields of `RequestConstraints`, so a
/// list of these can always be folded back into the Domain type — but as a flat
/// list they survive the two places `RequestConstraints` is narrower than real
/// language: several coverage wishes at once, and more than one activity.
public enum ConstraintValue: Sendable, Equatable, Hashable, Codable {
    case occasion(String)
    case activity(String)
    case movement(MovementDemand)
    case bodyState(BodyStateSignal)
    case comfort(ComfortPriority)
    case coverage(CoveragePreference)
    case warmth(WarmthNeed)
    case effortScope(GettingReadyScope)
    case intent(StyleIntent)
    case timeWindow(TimeWindow)

    public var kind: ConstraintKind {
        switch self {
        case .occasion: .occasion
        case .activity: .activity
        case .movement: .movement
        case .bodyState: .bodyState
        case .comfort: .comfort
        case .coverage: .coverage
        case .warmth: .warmth
        case .effortScope: .effortScope
        case .intent: .intent
        case .timeWindow: .timeWindow
        }
    }

    /// What the chip says.
    public var displayName: String {
        switch self {
        case .occasion(let text): text
        case .activity(let text): text
        case .movement(let demand): demand.displayName
        case .bodyState(let signal): signal.displayName
        case .comfort(let priority): priority.chipName
        case .coverage(let preference): preference.chipName
        case .warmth(let need): need.chipName
        case .effortScope(let scope): scope.displayName
        case .intent(let intent): intent.displayName
        case .timeWindow(let window): TimeWindowFormatter.describe(window)
        }
    }
}

public enum ConstraintKind: String, Sendable, CaseIterable, Codable, Hashable {
    case occasion
    case activity
    case movement
    case bodyState
    case comfort
    case coverage
    case warmth
    case effortScope
    case intent
    case timeWindow

    /// The heading a chip group sits under.
    public var groupTitle: String {
        switch self {
        case .occasion: "occasion"
        case .activity: "doing"
        case .movement: "movement"
        case .bodyState: "today"
        case .comfort: "comfort"
        case .coverage: "coverage"
        case .warmth: "warmth"
        case .effortScope: "getting ready"
        case .intent: "vibe"
        case .timeWindow: "how long"
        }
    }

    /// Whether `RequestConstraints` can hold more than one of these.
    var holdsMultipleValues: Bool {
        switch self {
        case .movement, .bodyState, .comfort, .intent: true
        case .occasion, .activity, .coverage, .warmth, .effortScope, .timeWindow: false
        }
    }
}

// MARK: - Evidence

/// The words a constraint was read out of. Kept so a chip can say *why* it is
/// there by quoting the user rather than paraphrasing them.
public struct TextEvidence: Sendable, Equatable, Hashable, Codable {
    /// The phrase as it appears in the user's own sentence.
    public let quotedPhrase: String
    /// Which rule fired, in plain language.
    public let rationale: String

    public init(quotedPhrase: String, rationale: String) {
        self.quotedPhrase = quotedPhrase
        self.rationale = rationale
    }

    /// Evidence for something inferred from the shape of the request rather
    /// than from a specific phrase.
    public static func structural(_ rationale: String) -> TextEvidence {
        TextEvidence(quotedPhrase: "", rationale: rationale)
    }

    public var isQuoted: Bool { !quotedPhrase.isEmpty }
}

// MARK: - Extracted constraint

/// One constraint, individually editable, able to explain itself.
///
/// The editing verbs are the honest ones: `confirmed` requires a
/// `UserConfirmation` and is the only route to user-confirmed provenance;
/// `dismissed` removes the constraint from the fold-down without touching what
/// the user wrote.
public struct ExtractedConstraint: Identifiable, Sendable, Equatable, Hashable, Codable {
    public let id: UUID
    public private(set) var value: ConstraintValue
    public private(set) var confidence: Confidence
    public let evidence: TextEvidence
    /// Set only by `confirmed(...)`. Its presence is what makes the constraint
    /// authoritative.
    public private(set) var userConfirmation: UserConfirmation?
    /// The user struck this chip out. It stays in the list so the reading is
    /// auditable, but it is not applied.
    public private(set) var isDismissed: Bool
    /// Other readings of the same words that Lumii could not rule out.
    public let alternatives: [ConstraintValue]

    public init(
        id: UUID = UUID(),
        value: ConstraintValue,
        confidence: Confidence,
        evidence: TextEvidence,
        alternatives: [ConstraintValue] = []
    ) {
        self.id = id
        self.value = value
        self.confidence = confidence
        self.evidence = evidence
        self.userConfirmation = nil
        self.isDismissed = false
        self.alternatives = alternatives
    }

    public var kind: ConstraintKind { value.kind }
    public var isUserConfirmed: Bool { userConfirmation != nil }
    /// True when the chip should be shown as a guess, not stated as fact.
    public var needsCaveat: Bool { !isUserConfirmed && !confidence.isStatableWithoutCaveat }
    /// A constraint that is applied to the request as it stands.
    public var isActive: Bool { !isDismissed }
    public var isAmbiguous: Bool { !alternatives.isEmpty }

    // MARK: Explaining itself

    /// Plain language for "why is this chip here?".
    public var explanation: String {
        if let userConfirmation {
            return userConfirmation.statement.isEmpty
                ? "you confirmed this."
                : "you confirmed this: \u{201C}\(userConfirmation.statement)\u{201D}."
        }
        var sentence = evidence.isQuoted
            ? "\(LanguageInference.sourceExplanation): \u{201C}\(evidence.quotedPhrase)\u{201D}."
            : "\(LanguageInference.sourceExplanation)."
        if !evidence.rationale.isEmpty {
            sentence += " \(evidence.rationale)."
        }
        if isAmbiguous {
            let others = alternatives.map(\.displayName).joined(separator: " or ")
            sentence += " it could also mean \(others), so lumii is not sure."
        }
        if needsCaveat {
            sentence += " change it if that's wrong."
        }
        return sentence
    }

    /// One line for a chip's accessibility label.
    public var accessibilityDescription: String {
        let certainty = isUserConfirmed ? "confirmed" : "\(confidence.rawValue) confidence"
        return "\(kind.groupTitle): \(value.displayName), \(certainty)"
    }

    // MARK: Editing

    /// The user accepting the chip as written. The only route to authoritative.
    public func confirmed(_ confirmation: UserConfirmation) -> ExtractedConstraint {
        var copy = self
        copy.userConfirmation = confirmation
        copy.confidence = .certain
        copy.isDismissed = false
        return copy
    }

    /// The user correcting the chip to a different value. Also authoritative:
    /// they typed it.
    public func corrected(to newValue: ConstraintValue, by confirmation: UserConfirmation) -> ExtractedConstraint {
        var copy = self
        copy.value = newValue
        copy.userConfirmation = confirmation
        copy.confidence = .certain
        copy.isDismissed = false
        return copy
    }

    /// The user striking the chip out.
    public func dismissed() -> ExtractedConstraint {
        var copy = self
        copy.isDismissed = true
        return copy
    }

    public func restored() -> ExtractedConstraint {
        var copy = self
        copy.isDismissed = false
        return copy
    }

    // MARK: Folding into Domain

    /// This constraint as an `Attributed` value of the given type.
    ///
    /// Confirmed constraints go through `Attributed.confirmed`; everything else
    /// goes through `.derived`, which structurally cannot be user-confirmed.
    func attributed<Value: Sendable & Equatable>(_ extract: (ConstraintValue) -> Value?) -> Attributed<Value>? {
        guard let unwrapped = extract(value) else { return nil }
        if let userConfirmation {
            return .confirmed(unwrapped, at: userConfirmation.confirmedAt)
        }
        return .derived(unwrapped, from: LanguageInference.provenance, confidence: confidence)
    }
}

// MARK: - Chip names

extension ComfortPriority {
    public var chipName: String {
        switch self {
        case .looseWaistband: "loose waistband"
        case .noTightBand: "no tight band"
        case .softFabricOnly: "soft fabrics only"
        case .noItch: "nothing itchy"
        case .breathable: "breathable"
        case .supportive: "supportive"
        case .easyBathroomAccess: "easy bathroom access"
        case .noAdhesive: "no adhesives"
        case .shoesForDistance: "shoes for distance"
        }
    }
}

extension CoveragePreference {
    public var chipName: String {
        switch self {
        case .moreCoverage: "more coverage"
        case .asUsual: "usual coverage"
        case .lessCoverage: "less coverage"
        case .coverStomach: "stomach covered"
        case .coverArms: "arms covered"
        case .coverLegs: "legs covered"
        case .coverBack: "back covered"
        }
    }

    /// A body-part wish is more specific than a general dial, and wins the
    /// single `RequestConstraints.coverage` slot when both are read.
    var specificity: Int {
        switch self {
        case .coverStomach, .coverArms, .coverLegs, .coverBack: 2
        case .moreCoverage, .lessCoverage: 1
        case .asUsual: 0
        }
    }
}

extension WarmthNeed {
    public var chipName: String {
        switch self {
        case .cold: "dressing for cold"
        case .cool: "dressing for cool"
        case .mild: "mild"
        case .warm: "dressing for warm"
        case .hot: "dressing for heat"
        case .variableNeedsLayers: "changes through the day"
        }
    }

    /// One step warmer to wear, for "make it warmer".
    var oneStepWarmer: WarmthNeed {
        switch self {
        case .hot: .warm
        case .warm: .mild
        case .mild: .cool
        case .cool: .cold
        case .cold: .cold
        case .variableNeedsLayers: .cool
        }
    }

    /// One step cooler to wear, for "make it lighter".
    var oneStepCooler: WarmthNeed {
        switch self {
        case .cold: .cool
        case .cool: .mild
        case .mild: .warm
        case .warm: .hot
        case .hot: .hot
        case .variableNeedsLayers: .mild
        }
    }
}

// MARK: - Time window wording

enum TimeWindowFormatter {
    static func describe(_ window: TimeWindow) -> String {
        let hours = window.duration / 3600
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "h a"
        let start = formatter.string(from: window.start).lowercased()
        let end = formatter.string(from: window.end).lowercased()
        if window.isLongDay { return "all day (\(start)–\(end))" }
        if hours <= 1 { return "about an hour (\(start))" }
        return "about \(Int(hours.rounded())) hours (\(start)–\(end))"
    }
}
