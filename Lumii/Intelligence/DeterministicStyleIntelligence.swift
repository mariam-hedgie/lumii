import Foundation

// MARK: - Confidence stepping

extension Confidence {
    /// One notch less sure. Used when a hedge word ("probably", "might") sits
    /// in front of a phrase: the words were still said, but not as a fact.
    var downgraded: Confidence {
        switch self {
        case .certain: .high
        case .high: .medium
        case .medium: .low
        case .low: .low
        case .unknown: .unknown
        }
    }
}

// MARK: - The rules parser

/// A lexicon-and-rules reading of a request. No model, no network, no clock
/// beyond the moment it is handed.
///
/// Three commitments shape it:
///
/// 1. **It never guesses confidently.** A phrase with more than one live
///    meaning produces a `ConstraintAmbiguity` — a question — or a constraint
///    that carries its rivals with it. It does not pick and hope.
/// 2. **It never rewrites the user.** `originalText` comes back exactly as it
///    went in, and every constraint quotes the stretch of it that produced it.
/// 3. **Everything it reads is session-scoped.** Nothing here can reach a
///    lasting preference; that route needs a `UserConfirmation` the parser
///    cannot manufacture.
public struct DeterministicStyleIntelligence: StyleIntelligence {

    public init() {}

    // MARK: StyleIntelligence

    public func understand(_ text: String, in moment: RequestMoment) async throws -> StyleUnderstanding {
        try reading(of: text, in: moment)
    }

    public func interpretFollowUp(
        _ text: String,
        to look: LookContext,
        in moment: RequestMoment
    ) async throws -> FollowUpUnderstanding {
        try followUpReading(of: text, to: look, in: moment)
    }

    // MARK: Fresh requests

    /// The synchronous core. Pure: the same text and moment always give the
    /// same reading, which is what makes it testable and what makes it a
    /// trustworthy fallback.
    func reading(of text: String, in moment: RequestMoment) throws -> StyleUnderstanding {
        var scanner = RequestTextScanner(text)
        guard !scanner.isEmpty else { throw StyleIntelligenceError.emptyRequest }

        var constraints: [ExtractedConstraint] = []
        var exclusions: [ExtractedExclusion] = []
        var ambiguities: [ConstraintAmbiguity] = []
        var pendingActivities: [PendingActivity] = []
        var pendingTime: (span: TimeSpanRule, confidence: Confidence, evidence: TextEvidence)?

        for rule in StyleLexicon.all {
            // Re-querying each time is what keeps a phrase from being counted
            // twice when it overlaps itself; `claim` shrinks the search space
            // on every pass.
            while let range = scanner.matches(of: rule.phrase).first {
                scanner.claim(range)
                let quoted = scanner.quote(range)
                let evidence = TextEvidence(quotedPhrase: quoted, rationale: rule.rationale)

                var confidence = rule.confidence
                if scanner.hedgeWord(before: range, cues: StyleCues.hedge) != nil {
                    confidence = confidence.downgraded
                }
                let isNegated = rule.negation == .excludes
                    && scanner.isNegated(range, cues: StyleCues.negation)

                switch rule.outcome {
                case .constraints(let values):
                    if isNegated {
                        exclusions += values.map {
                            ExtractedExclusion(excluded: $0, confidence: confidence, evidence: evidence)
                        }
                    } else {
                        constraints += values.map {
                            ExtractedConstraint(value: $0, confidence: confidence, evidence: evidence)
                        }
                    }

                case .leaning(let value, let alternatives):
                    if isNegated {
                        exclusions.append(
                            ExtractedExclusion(excluded: value, confidence: confidence, evidence: evidence)
                        )
                    } else {
                        constraints.append(
                            ExtractedConstraint(
                                value: value,
                                confidence: confidence,
                                evidence: evidence,
                                alternatives: alternatives
                            )
                        )
                    }

                case .activity(let profile):
                    guard !isNegated else { continue }
                    pendingActivities.append(
                        PendingActivity(
                            name: quoted.lowercased(),
                            position: scanner.position(of: range),
                            profile: profile,
                            confidence: confidence,
                            evidence: evidence
                        )
                    )

                case .ambiguity(let question, let candidates):
                    guard !isNegated else { continue }
                    // A cue word in front of the phrase can settle it honestly:
                    // "I'm freezing" is a body, "it's freezing" is a forecast.
                    if let settled = Self.settle(
                        candidates: candidates,
                        before: range,
                        in: scanner
                    ) {
                        constraints.append(
                            ExtractedConstraint(
                                value: settled.chosen,
                                confidence: confidence == .unknown ? .medium : max(confidence, .medium),
                                evidence: TextEvidence(quotedPhrase: quoted, rationale: settled.rationale),
                                alternatives: settled.alternatives
                            )
                        )
                    } else {
                        ambiguities.append(
                            ConstraintAmbiguity(phrase: quoted, question: question, candidates: candidates)
                        )
                    }

                case .timeSpan(let span):
                    guard !isNegated else { continue }
                    if pendingTime == nil || confidence > pendingTime!.confidence {
                        pendingTime = (span, confidence, evidence)
                    }
                }
            }
        }

        // Activities in the order the user said them, and the demands each one
        // brings with it as chips of their own.
        let activities = Self.orderedActivities(from: pendingActivities)
        constraints += Self.constraints(impliedBy: activities)

        if let pendingTime {
            constraints.append(
                ExtractedConstraint(
                    value: .timeWindow(pendingTime.span.resolve(in: moment)),
                    confidence: pendingTime.confidence,
                    evidence: pendingTime.evidence
                )
            )
        }

        return StyleUnderstanding(
            originalText: text,
            constraints: Self.merged(constraints, excluding: exclusions),
            activities: activities,
            ambiguities: ambiguities,
            exclusions: exclusions,
            source: .deterministicRules,
            interpretedAt: moment.now
        )
    }

    // MARK: Follow-ups

    func followUpReading(
        of text: String,
        to look: LookContext,
        in moment: RequestMoment
    ) throws -> FollowUpUnderstanding {
        var scanner = RequestTextScanner(text)
        guard !scanner.isEmpty else { throw StyleIntelligenceError.emptyRequest }

        var pinnedSlots: Set<OutfitLayerSlot> = []
        var removals: [OutfitLayerSlot] = []
        var replacements: [OutfitLayerSlot] = []
        var addedConstraints: [ExtractedConstraint] = []

        // 1. Questions first. A question about a look must never be mistaken
        //    for an instruction to change it.
        var interrogation: InterrogationKind?
        for rule in FollowUpLexicon.interrogations where interrogation == nil {
            if scanner.containsUnconsumed(rule.phrase) {
                if let range = scanner.matches(of: rule.phrase).first { scanner.claim(range) }
                interrogation = rule.kind
            }
        }

        // 2. Named garments, and what the words in front of them ask for.
        for entry in FollowUpLexicon.garmentWords {
            while let range = scanner.matches(of: entry.word).first {
                scanner.claim(range)
                let slot = Self.slot(for: entry, in: look)
                let prefix = Set(scanner.wordsBefore(range, count: 3))
                if !prefix.isDisjoint(with: FollowUpLexicon.removalCues) {
                    removals.append(slot)
                } else if !prefix.isDisjoint(with: FollowUpLexicon.replacementCues) {
                    replacements.append(slot)
                } else if !prefix.isDisjoint(with: FollowUpLexicon.pinCues) {
                    pinnedSlots.insert(slot)
                }
            }
        }

        // 3. Which way the whole look should move.
        var adjustment: (axis: AdjustmentAxis, direction: AdjustmentDirection, quote: String)?
        for rule in FollowUpLexicon.adjustments where adjustment == nil {
            if let range = scanner.matches(of: rule.phrase).first {
                scanner.claim(range)
                adjustment = (rule.axis, rule.direction, scanner.quote(range))
            }
        }

        if let adjustment {
            addedConstraints += FollowUpLexicon.constraints(
                for: adjustment.axis,
                direction: adjustment.direction,
                quote: adjustment.quote,
                inheriting: look.originatingUnderstanding
            )
        }

        // 4. Seeing the same look differently, rather than changing it.
        var reframe: String?
        if interrogation == nil, adjustment == nil {
            for phrase in FollowUpLexicon.reframeCues {
                if let range = scanner.matches(of: phrase).first {
                    scanner.claim(range)
                    reframe = text.trimmingCharacters(in: .whitespacesAndNewlines)
                    break
                }
            }
        }

        let intent: FollowUpIntent
        if let interrogation {
            intent = .interrogate(question: interrogation)
        } else if let reframe {
            intent = .reframe(scenario: reframe)
        } else if let removal = removals.first {
            intent = .remove(slot: removal)
        } else if let replacement = replacements.first {
            intent = .replace(slot: replacement)
        } else if let adjustment {
            intent = .adjust(axis: adjustment.axis, direction: adjustment.direction)
        } else if let pinned = pinnedSlots.min() {
            intent = .pin(slot: pinned)
        } else {
            intent = .unclear
        }

        return FollowUpUnderstanding(
            originalText: text,
            outfitID: look.outfitID,
            intent: intent,
            pinnedSlots: pinnedSlots,
            addedConstraints: addedConstraints,
            ambiguities: [],
            source: .deterministicRules,
            interpretedAt: moment.now
        )
    }

    // MARK: - Reading helpers

    private struct PendingActivity {
        let name: String
        let position: Int
        let profile: ActivityProfile
        let confidence: Confidence
        let evidence: TextEvidence
    }

    /// Chooses between the readings of an ambiguous word when the words in
    /// front of it settle the question, and returns nil when they do not.
    private static func settle(
        candidates: [ConstraintValue],
        before range: Range<Int>,
        in scanner: RequestTextScanner
    ) -> (chosen: ConstraintValue, alternatives: [ConstraintValue], rationale: String)? {
        let preceding = Set(scanner.wordsBefore(range, count: 2))
        let saysSelf = !preceding.isDisjoint(with: StyleCues.firstPerson)
        let saysWeather = !preceding.isDisjoint(with: StyleCues.weatherSubject)
        guard saysSelf != saysWeather else { return nil }

        let wanted: (ConstraintValue) -> Bool = saysSelf
            ? { if case .bodyState = $0 { return true } else { return false } }
            : { if case .warmth = $0 { return true } else { return false } }

        guard let chosen = candidates.first(where: wanted) else { return nil }
        return (
            chosen,
            candidates.filter { $0 != chosen },
            saysSelf
                ? "you were talking about how you feel, not the weather"
                : "you were talking about the weather, not how you feel"
        )
    }

    private static func orderedActivities(from pending: [PendingActivity]) -> [ExtractedActivity] {
        var seen: Set<String> = []
        return pending
            .sorted { $0.position < $1.position }
            .filter { seen.insert($0.name).inserted }
            .enumerated()
            .map { index, activity in
                ExtractedActivity(
                    name: activity.name,
                    order: index,
                    movementDemands: activity.profile.movement,
                    comfortPriorities: activity.profile.comfort,
                    confidence: activity.confidence,
                    evidence: activity.evidence
                )
            }
    }

    /// The chips an activity brings with it. They are separate, editable
    /// constraints rather than hidden consequences, because the user has to be
    /// able to say "bowling, but I'm not bending down".
    private static func constraints(impliedBy activities: [ExtractedActivity]) -> [ExtractedConstraint] {
        activities.flatMap { activity -> [ExtractedConstraint] in
            let evidence = TextEvidence(
                quotedPhrase: activity.evidence.quotedPhrase,
                rationale: activity.evidence.rationale
            )
            let movement = activity.movementDemands.map {
                ExtractedConstraint(value: .movement($0), confidence: .medium, evidence: evidence)
            }
            let comfort = activity.comfortPriorities.map {
                ExtractedConstraint(value: .comfort($0), confidence: .medium, evidence: evidence)
            }
            return movement + comfort
        }
    }

    /// Folds duplicates together, keeps the surest reading of each value, and
    /// drops anything the user ruled out in the same sentence.
    private static func merged(
        _ constraints: [ExtractedConstraint],
        excluding exclusions: [ExtractedExclusion]
    ) -> [ExtractedConstraint] {
        let excluded = Set(exclusions.map(\.excluded))
        var best: [ConstraintValue: ExtractedConstraint] = [:]
        var order: [ConstraintValue] = []

        for constraint in constraints where !excluded.contains(constraint.value) {
            if let existing = best[constraint.value] {
                guard constraint.confidence > existing.confidence else { continue }
                // Keep whichever reading is surer, but never lose a recorded
                // rival reading by replacing an ambiguous chip with a flat one.
                best[constraint.value] = existing.alternatives.isEmpty
                    ? constraint
                    : ExtractedConstraint(
                        value: constraint.value,
                        confidence: constraint.confidence,
                        evidence: constraint.evidence,
                        alternatives: existing.alternatives
                    )
            } else {
                best[constraint.value] = constraint
                order.append(constraint.value)
            }
        }
        // One request names one occasion. Rules fire longest-phrase-first, so
        // the first occasion read is the most specific one; later, vaguer ones
        // would only contradict it.
        var keptOccasion = false
        return order.compactMap { best[$0] }.filter { constraint in
            guard constraint.kind == .occasion else { return true }
            defer { keptOccasion = true }
            return !keptOccasion
        }
    }

    // MARK: - Follow-up helpers

    private static func slot(for entry: FollowUpLexicon.GarmentWord, in look: LookContext) -> OutfitLayerSlot {
        // What the user actually calls the piece in this look beats a generic
        // table: "the blue thing" is their word for a real slot.
        let spoken = entry.word
        if let worn = look.worn.first(where: { piece in
            RequestTextScanner(piece.displayName).containsUnconsumed(spoken)
        }) {
            return worn.slot
        }
        if let worn = look.worn.first(where: { $0.role == entry.role }) {
            return worn.slot
        }
        return entry.slot
    }
}
