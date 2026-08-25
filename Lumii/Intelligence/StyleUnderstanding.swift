import Foundation

// MARK: - Activities

/// One thing the user said they are doing, in order.
///
/// `RequestConstraints` holds a single `activity` string, which is enough for
/// "we're going to dinner" and not enough for "bowling and then dessert" —
/// two activities with genuinely different demands. The sequence lives here and
/// is folded down into the Domain field as a readable joined phrase.
public struct ExtractedActivity: Identifiable, Sendable, Equatable, Hashable, Codable {
    public let id: UUID
    /// The user's word for it, lowercased but not otherwise rewritten.
    public let name: String
    /// Position in the sentence: 0 is the first thing they said they'd do.
    public let order: Int
    public let movementDemands: [MovementDemand]
    public let comfortPriorities: [ComfortPriority]
    public let confidence: Confidence
    public let evidence: TextEvidence

    public init(
        id: UUID = UUID(),
        name: String,
        order: Int,
        movementDemands: [MovementDemand] = [],
        comfortPriorities: [ComfortPriority] = [],
        confidence: Confidence = .medium,
        evidence: TextEvidence
    ) {
        self.id = id
        self.name = name
        self.order = order
        self.movementDemands = movementDemands
        self.comfortPriorities = comfortPriorities
        self.confidence = confidence
        self.evidence = evidence
    }
}

// MARK: - Ambiguity

/// Words Lumii deliberately refused to resolve.
///
/// "hot" is the canonical one: it can mean the weather, how the user's body
/// feels, or how they want to look, and there is no honest way to pick without
/// asking. An ambiguity is *not* folded into `RequestConstraints` — it becomes a
/// question, so an unresolved word can never quietly become a constraint.
public struct ConstraintAmbiguity: Identifiable, Sendable, Equatable, Hashable, Codable {
    public let id: UUID
    /// The user's word, quoted.
    public let phrase: String
    /// The question to put to the user.
    public let question: String
    /// The readings Lumii could not choose between, in no particular order.
    public let candidates: [ConstraintValue]

    public init(
        id: UUID = UUID(),
        phrase: String,
        question: String,
        candidates: [ConstraintValue]
    ) {
        self.id = id
        self.phrase = phrase
        self.question = question
        self.candidates = candidates
    }

    /// Resolving an ambiguity is an explicit user act, so the constraint it
    /// produces is user-confirmed.
    public func resolved(to candidate: ConstraintValue, by confirmation: UserConfirmation) -> ExtractedConstraint {
        ExtractedConstraint(
            value: candidate,
            confidence: .medium,
            evidence: TextEvidence(quotedPhrase: phrase, rationale: "Lumii asked what this meant")
        )
        .confirmed(confirmation)
    }
}

// MARK: - Exclusions

/// Something the user said they did *not* want.
///
/// Kept separate from constraints because "not too dressy" is not the same
/// claim as "casual", and collapsing it into one loses the user's meaning.
public struct ExtractedExclusion: Identifiable, Sendable, Equatable, Hashable, Codable {
    public let id: UUID
    public let excluded: ConstraintValue
    public let confidence: Confidence
    public let evidence: TextEvidence

    public init(
        id: UUID = UUID(),
        excluded: ConstraintValue,
        confidence: Confidence,
        evidence: TextEvidence
    ) {
        self.id = id
        self.excluded = excluded
        self.confidence = confidence
        self.evidence = evidence
    }

    public var explanation: String {
        evidence.isQuoted
            ? "You said you didn't want this: \u{201C}\(evidence.quotedPhrase)\u{201D}."
            : "Lumii read this as something to avoid."
    }
}

// MARK: - Understanding

/// What a parser made of one request.
///
/// `originalText` is a `let` and nothing on this type writes to it. The reading
/// travels beside the user's sentence; it never stands in for it.
public struct StyleUnderstanding: Sendable, Equatable, Hashable, Codable {
    /// Exactly what the user typed. Verbatim, untrimmed.
    public let originalText: String
    public private(set) var constraints: [ExtractedConstraint]
    public let activities: [ExtractedActivity]
    public let ambiguities: [ConstraintAmbiguity]
    public let exclusions: [ExtractedExclusion]
    /// Which parser produced this. Recorded, never assumed.
    public private(set) var source: IntelligenceSource
    public let interpretedAt: Date

    public init(
        originalText: String,
        constraints: [ExtractedConstraint] = [],
        activities: [ExtractedActivity] = [],
        ambiguities: [ConstraintAmbiguity] = [],
        exclusions: [ExtractedExclusion] = [],
        source: IntelligenceSource,
        interpretedAt: Date = Date()
    ) {
        self.originalText = originalText
        self.constraints = constraints
        self.activities = activities
        self.ambiguities = ambiguities
        self.exclusions = exclusions
        self.source = source
        self.interpretedAt = interpretedAt
    }

    // MARK: Reading

    public var activeConstraints: [ExtractedConstraint] { constraints.filter(\.isActive) }

    public func constraints(ofKind kind: ConstraintKind) -> [ExtractedConstraint] {
        activeConstraints.filter { $0.kind == kind }
    }

    /// Chips the user has not looked at yet — the "here's what I understood,
    /// change anything" strip.
    public var unreviewedConstraints: [ExtractedConstraint] {
        activeConstraints.filter { !$0.isUserConfirmed }
    }

    /// True when nothing was read at all. A legitimate outcome, not an error:
    /// the composer should then simply ask a question.
    public var isEmpty: Bool {
        activeConstraints.isEmpty && activities.isEmpty && ambiguities.isEmpty
    }

    /// Things the user should be asked about before Lumii commits.
    public var openQuestions: [String] { ambiguities.map(\.question) }

    // MARK: Editing

    public func replacing(_ constraint: ExtractedConstraint) -> StyleUnderstanding {
        var copy = self
        if let index = copy.constraints.firstIndex(where: { $0.id == constraint.id }) {
            copy.constraints[index] = constraint
        }
        return copy
    }

    public func adding(_ constraint: ExtractedConstraint) -> StyleUnderstanding {
        var copy = self
        copy.constraints.append(constraint)
        return copy
    }

    /// Rebrands the reading as having come from the fallback path, preserving
    /// *why*. Used by `ComposedStyleIntelligence`.
    func recordingFallback(after error: any Error) -> StyleUnderstanding {
        var copy = self
        copy.source = .fallback(after: error)
        return copy
    }

    // MARK: Folding into Domain

    /// The reading as the Domain's `RequestConstraints`.
    ///
    /// Lossy in two known places — one coverage slot, one activity slot — which
    /// is why the flat `constraints` list stays the thing the UI renders.
    public func requestConstraints() -> RequestConstraints {
        var result = RequestConstraints()
        let active = activeConstraints

        result.occasion = single(.occasion, in: active)?.attributed {
            if case .occasion(let text) = $0 { return text } else { return nil }
        }

        if let activityConstraint = single(.activity, in: active) {
            result.activity = activityConstraint.attributed {
                if case .activity(let text) = $0 { return text } else { return nil }
            }
        } else if !activities.isEmpty {
            result.activity = .derived(
                joinedActivityName,
                from: LanguageInference.provenance,
                confidence: activities.map(\.confidence).min() ?? .low
            )
        }

        result.movementDemands = active.compactMap { constraint in
            constraint.attributed { if case .movement(let value) = $0 { return value } else { return nil } }
        }
        result.bodyState = active.compactMap { constraint in
            constraint.attributed { if case .bodyState(let value) = $0 { return value } else { return nil } }
        }
        result.comfortPriorities = active.compactMap { constraint in
            constraint.attributed { if case .comfort(let value) = $0 { return value } else { return nil } }
        }
        result.intent = active.compactMap { constraint in
            constraint.attributed { if case .intent(let value) = $0 { return value } else { return nil } }
        }

        // One slot, possibly several wishes: the most specific, then the most
        // confident, wins. The rest stay visible as chips.
        let coverageCandidates = active.filter { $0.kind == .coverage }
        let chosenCoverage = coverageCandidates.max { lhs, rhs in
            let lhsPreference = Self.coveragePreference(lhs), rhsPreference = Self.coveragePreference(rhs)
            if lhsPreference?.specificity != rhsPreference?.specificity {
                return (lhsPreference?.specificity ?? -1) < (rhsPreference?.specificity ?? -1)
            }
            return lhs.confidence < rhs.confidence
        }
        result.coverage = chosenCoverage?.attributed {
            if case .coverage(let value) = $0 { return value } else { return nil }
        }

        result.warmthNeeds = single(.warmth, in: active)?.attributed {
            if case .warmth(let value) = $0 { return value } else { return nil }
        }
        result.effortScope = single(.effortScope, in: active)?.attributed {
            if case .effortScope(let value) = $0 { return value } else { return nil }
        }
        result.timeWindow = single(.timeWindow, in: active)?.attributed {
            if case .timeWindow(let value) = $0 { return value } else { return nil }
        }

        return result
    }

    /// Every movement demand the reading implies: the ones stated outright plus
    /// the ones the named activities bring with them.
    public var impliedMovementDemands: [MovementDemand] {
        var seen: [MovementDemand] = []
        for constraint in activeConstraints {
            if case .movement(let demand) = constraint.value, !seen.contains(demand) { seen.append(demand) }
        }
        for activity in activities {
            for demand in activity.movementDemands where !seen.contains(demand) { seen.append(demand) }
        }
        return seen
    }

    public var joinedActivityName: String {
        activities.sorted { $0.order < $1.order }.map(\.name).joined(separator: ", then ")
    }

    // MARK: Session scoping

    /// The session overrides this reading implies, every one of them expiring.
    ///
    /// This is the boundary the product rule lives on: "I'm bloated today"
    /// becomes an override that dies at the end of the day, never an attribute
    /// of the person. The only route onward is
    /// `SessionOverride.promotion(to:confirmedBy:)`, which demands a
    /// `UserConfirmation` — and nothing in this layer calls it.
    public func sessionOverrides(now: Date, calendar: Calendar = Calendar(identifier: .gregorian)) -> [SessionOverride] {
        activeConstraints.compactMap { constraint in
            let subject: OverrideSubject
            switch constraint.value {
            case .bodyState: subject = .bodyState
            case .coverage: subject = .coverage
            case .warmth: subject = .warmthTolerance
            case .effortScope: subject = .effortScope
            default: return nil
            }
            return SessionOverride.forTheRestOfToday(
                subject: subject,
                effect: .emphasise,
                statement: constraint.evidence.quotedPhrase,
                now: now,
                calendar: calendar
            )
        }
    }

    /// The reading as a `StyleRequest`, with the user's sentence intact and
    /// every derived constraint carrying its provenance.
    public func styleRequest(
        now: Date = Date(),
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) -> StyleRequest {
        var context = SessionContext(startedAt: now)
        for override in sessionOverrides(now: now, calendar: calendar) {
            context.add(override)
        }
        if activeConstraints.contains(where: { $0.kind == .bodyState }) {
            // The user's words, whole and unedited — never the extraction.
            context.bodyStateWording = UserWording(originalText, writtenAt: now)
        }
        let folded = requestConstraints()
        context.timeWindow = folded.timeWindow?.value
        return StyleRequest(
            originalText: originalText,
            constraints: folded,
            sessionContext: context,
            createdAt: now
        )
    }

    // MARK: Helpers

    private func single(_ kind: ConstraintKind, in active: [ExtractedConstraint]) -> ExtractedConstraint? {
        active.filter { $0.kind == kind }.max { $0.confidence < $1.confidence }
    }

    private static func coveragePreference(_ constraint: ExtractedConstraint) -> CoveragePreference? {
        if case .coverage(let value) = constraint.value { return value }
        return nil
    }
}
