import Foundation

/// Turns what the model decoded into what the rest of Lumii uses.
///
/// Pure and free of `FoundationModels` calls, which is deliberate: the mapping
/// is the part most likely to be wrong, and it can be tested exhaustively on
/// any machine, whether or not Apple Intelligence is installed there.
enum ModelReadingMapper {

    // MARK: Fresh requests

    static func understanding(
        from reading: ModelRequestReading,
        of text: String,
        in moment: RequestMoment
    ) -> StyleUnderstanding {
        var constraints: [ExtractedConstraint] = []

        let occasion = reading.occasion.trimmingCharacters(in: .whitespacesAndNewlines)
        if !ModelClaimCorroboration.isPlaceholder(occasion) {
            constraints.append(
                chip(.occasion(occasion), quoting: occasion, in: text, rationale: "you named the occasion")
            )
        }

        constraints += reading.movement.map {
            chip(.movement($0.demand), rationale: "the day asks this of what you're wearing")
        }
        constraints += reading.bodyState.map {
            chip(.bodyState($0.signal), rationale: "you said how your body feels today")
        }
        constraints += reading.comfort.map {
            chip(.comfort($0.priority), rationale: "this is what makes the outfit survive the day")
        }
        if let coverage = reading.coverage.preference {
            constraints.append(chip(.coverage(coverage), rationale: "you said what you want covered"))
        }
        if let warmth = reading.warmth.need {
            constraints.append(chip(.warmth(warmth), rationale: "you said what the weather is doing"))
        }
        if let effort = reading.effort.scope {
            constraints.append(chip(.effortScope(effort), rationale: "you said how much you want to do"))
        }
        constraints += reading.intent.map {
            chip(.intent($0.styleIntent), rationale: "you said how you want to come across")
        }

        let activities = self.activities(from: reading.activities, in: text)

        // The model's own claims go through the corroboration gate: it may
        // interpret a subject the user raised, but it may not raise one the
        // user did not. See `ModelClaimCorroboration` for what was observed
        // happening without this.
        let corroborated = ModelClaimCorroboration.corroborate(
            constraints,
            against: text,
            namedActivities: activities
        )
        constraints = corroborated.kept

        // What the lexicon reads straight out of the user's own words is added
        // back, so dropping an invented warmth claim does not also lose the
        // real one sitting in the sentence.
        for kind in [ConstraintKind.warmth, .coverage, .effortScope] {
            guard !constraints.contains(where: { $0.kind == kind }),
                  let anchored = ModelClaimCorroboration.directReading(of: kind, in: text),
                  let quoted = quote(anchored.displayName, in: text) ?? firstQuote(for: kind, in: text)
            else { continue }
            constraints.append(
                ExtractedConstraint(
                    value: anchored,
                    confidence: .high,
                    evidence: TextEvidence(quotedPhrase: quoted, rationale: "you said this in the request")
                )
            )
        }

        // Activity-implied demands are rule-based, so they are added after the
        // gate rather than being subject to it.
        constraints += activities.flatMap { activity in
            activity.movementDemands.map {
                chip(.movement($0), quoting: activity.name, in: text, rationale: activity.evidence.rationale)
            } + activity.comfortPriorities.map {
                chip(.comfort($0), quoting: activity.name, in: text, rationale: activity.evidence.rationale)
            }
        }

        return StyleUnderstanding(
            originalText: text,
            constraints: deduplicated(constraints),
            activities: activities,
            ambiguities: ambiguities(from: reading.ambiguousWords, in: text),
            exclusions: [],
            source: .onDeviceModel,
            interpretedAt: moment.now
        )
    }

    // MARK: Follow-ups

    static func followUp(
        from reading: ModelFollowUpReading,
        of text: String,
        to look: LookContext,
        in moment: RequestMoment
    ) -> FollowUpUnderstanding {
        let pinned = Set(reading.keep.compactMap(\.slot))
        let named = reading.slot.slot
        let axis = reading.axis.axis
        let direction = reading.direction.direction

        var addedConstraints: [ExtractedConstraint] = []
        if let axis, let direction {
            addedConstraints = FollowUpLexicon.constraints(
                for: axis,
                direction: direction,
                quote: text.trimmingCharacters(in: .whitespacesAndNewlines),
                inheriting: look.originatingUnderstanding
            )
        }

        let intent: FollowUpIntent
        switch reading.kind {
        case .adjustTheWholeLook:
            // An adjustment with no axis is not an adjustment; saying so beats
            // inventing an axis the user never named.
            if let axis, let direction {
                intent = .adjust(axis: axis, direction: direction)
            } else {
                intent = .unclear
            }
        case .replaceOnePiece:
            intent = named.map { .replace(slot: $0) } ?? .unclear
        case .keepOnePiece:
            intent = (named ?? pinned.min()).map { .pin(slot: $0) } ?? .unclear
        case .removeOnePiece:
            intent = named.map { .remove(slot: $0) } ?? .unclear
        case .askAQuestion:
            intent = reading.question.kind.map { .interrogate(question: $0) } ?? .unclear
        case .seeItDifferently:
            intent = .reframe(scenario: text.trimmingCharacters(in: .whitespacesAndNewlines))
        case .unclear:
            intent = .unclear
        }

        var pinnedSlots = pinned
        if case .pin(let slot) = intent { pinnedSlots.insert(slot) }

        return FollowUpUnderstanding(
            originalText: text,
            outfitID: look.outfitID,
            intent: intent,
            pinnedSlots: pinnedSlots,
            addedConstraints: addedConstraints,
            ambiguities: [],
            source: .onDeviceModel,
            interpretedAt: moment.now
        )
    }

    // MARK: Helpers

    /// A model reading is a reading, never a fact: `.medium` unless the phrase
    /// was found word-for-word in what the user actually typed.
    private static func chip(
        _ value: ConstraintValue,
        quoting phrase: String? = nil,
        in text: String = "",
        rationale: String
    ) -> ExtractedConstraint {
        if let phrase, let quoted = quote(phrase, in: text) {
            return ExtractedConstraint(
                value: value,
                confidence: .high,
                evidence: TextEvidence(quotedPhrase: quoted, rationale: rationale)
            )
        }
        return ExtractedConstraint(
            value: value,
            confidence: .medium,
            evidence: .structural(rationale)
        )
    }

    /// The stretch of the user's text that raised this kind of constraint, for
    /// quoting back a reading the lexicon took directly.
    private static func firstQuote(for kind: ConstraintKind, in text: String) -> String? {
        let scanner = RequestTextScanner(text)
        for rule in StyleLexicon.all {
            let raisesKind: Bool
            switch rule.outcome {
            case .constraints(let values): raisesKind = values.contains { $0.kind == kind }
            case .leaning(let value, _): raisesKind = value.kind == kind
            case .ambiguity, .activity, .timeSpan: raisesKind = false
            }
            guard raisesKind, let range = scanner.matches(of: rule.phrase).first else { continue }
            let quoted = scanner.quote(range)
            if !quoted.isEmpty { return quoted }
        }
        return nil
    }

    /// The user's own words for a phrase the model echoed back, when they are
    /// really there. Nothing is quoted that the user did not write.
    static func quote(_ phrase: String, in text: String) -> String? {
        let normalizedPhrase = RequestTextScanner(phrase).normalizedText
        guard !normalizedPhrase.isEmpty else { return nil }
        let scanner = RequestTextScanner(text)
        guard let range = scanner.matches(of: normalizedPhrase).first else { return nil }
        let quoted = scanner.quote(range)
        return quoted.isEmpty ? nil : quoted
    }

    private static func activities(from names: [String], in text: String) -> [ExtractedActivity] {
        var seen: Set<String> = []
        return names
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            .filter { !$0.isEmpty && seen.insert($0).inserted }
            .enumerated()
            .map { index, name in
                let profile = knownProfile(for: name)
                let quoted = quote(name, in: text)
                return ExtractedActivity(
                    name: quoted?.lowercased() ?? name,
                    order: index,
                    movementDemands: profile?.movement ?? [],
                    comfortPriorities: profile?.comfort ?? [],
                    confidence: quoted == nil ? .medium : .high,
                    evidence: quoted.map {
                        TextEvidence(
                            quotedPhrase: $0,
                            rationale: profile?.rationale ?? "you said this is what you're doing"
                        )
                    } ?? .structural("lumii read this as something you're doing")
                )
            }
    }

    /// What Lumii already knows a named activity asks of clothes. The model
    /// names the activity; the demands stay rule-based, so they are the same
    /// whichever parser ran.
    private static func knownProfile(for name: String) -> ActivityProfile? {
        for rule in StyleLexicon.activities {
            guard case .activity(let profile) = rule.outcome else { continue }
            if RequestTextScanner(name).containsUnconsumed(rule.phrase) { return profile }
        }
        return nil
    }

    private static func ambiguities(from words: [String], in text: String) -> [ConstraintAmbiguity] {
        var seen: Set<String> = []
        return words.compactMap { word -> ConstraintAmbiguity? in
            let normalized = RequestTextScanner(word).normalizedText
            guard !normalized.isEmpty, seen.insert(normalized).inserted else { return nil }
            let phrase = quote(word, in: text) ?? word

            // A word Lumii already knows is ambiguous comes with a usable
            // question and real options to choose between.
            for rule in StyleLexicon.ambiguities where rule.phrase == normalized {
                if case .ambiguity(let question, let candidates) = rule.outcome {
                    return ConstraintAmbiguity(phrase: phrase, question: question, candidates: candidates)
                }
            }
            return ConstraintAmbiguity(
                phrase: phrase,
                question: "what did you mean by \u{201C}\(phrase)\u{201D}?",
                candidates: []
            )
        }
    }

    private static func deduplicated(_ constraints: [ExtractedConstraint]) -> [ExtractedConstraint] {
        var best: [ConstraintValue: ExtractedConstraint] = [:]
        var order: [ConstraintValue] = []
        for constraint in constraints {
            if let existing = best[constraint.value] {
                if constraint.confidence > existing.confidence { best[constraint.value] = constraint }
            } else {
                best[constraint.value] = constraint
                order.append(constraint.value)
            }
        }
        return order.compactMap { best[$0] }
    }
}

// MARK: - Vocabulary bridges

/// One place where the model's vocabulary meets the Domain's.
///
/// They are separate on purpose: the Domain's names are the product's, and the
/// model's are phrased for a model to pick correctly. Renaming one must never
/// silently change the other.

extension ModelMovement {
    var demand: MovementDemand {
        switch self {
        case .sitting: .sitting
        case .sittingAfterEating: .sittingAfterEating
        case .walking: .walking
        case .standingForALongTime: .standingLong
        case .stairs: .stairs
        case .reaching: .reaching
        case .bending: .bending
        case .dancing: .dancing
        case .driving: .driving
        case .cycling: .cycling
        case .sports: .sports
        case .carryingThings: .carryingThings
        }
    }
}

extension ModelBodyState {
    var signal: BodyStateSignal {
        switch self {
        case .bloated: .bloated
        case .tender: .tender
        case .tired: .tired
        case .sensorySensitive: .sensorySensitive
        case .runningHot: .runningHot
        case .runningCold: .runningCold
        case .swollen: .swollen
        case .wantingToFeelHeldIn: .wantingCompression
        case .avoidingAnythingTight: .avoidingCompression
        case .soreFeet: .soreFeet
        }
    }
}

extension ModelComfort {
    var priority: ComfortPriority {
        switch self {
        case .looseWaistband: .looseWaistband
        case .noTightBand: .noTightBand
        case .softFabricOnly: .softFabricOnly
        case .nothingItchy: .noItch
        case .breathable: .breathable
        case .supportive: .supportive
        case .easyBathroomAccess: .easyBathroomAccess
        case .noAdhesives: .noAdhesive
        case .shoesForDistance: .shoesForDistance
        }
    }
}

extension ModelCoverage {
    var preference: CoveragePreference? {
        switch self {
        case .notMentioned: nil
        case .moreCovered: .moreCoverage
        case .lessCovered: .lessCoverage
        case .stomachCovered: .coverStomach
        case .armsCovered: .coverArms
        case .legsCovered: .coverLegs
        case .backCovered: .coverBack
        }
    }
}

extension ModelWarmth {
    var need: WarmthNeed? {
        switch self {
        case .notMentioned: nil
        case .cold: .cold
        case .cool: .cool
        case .mild: .mild
        case .warm: .warm
        case .hot: .hot
        case .changesThroughTheDay: .variableNeedsLayers
        }
    }
}

extension ModelEffort {
    var scope: GettingReadyScope? {
        switch self {
        case .notMentioned: nil
        case .fastClothesAndShoes: .fastClothesAndShoes
        case .outfitWithLayers: .outfitWithLayers
        case .theFullLook: .fullLook
        }
    }
}

extension ModelIntent {
    var styleIntent: StyleIntent {
        switch self {
        case .effortless: .effortless
        case .softFeminine: .softFeminine
        case .preppyPolished: .preppyPolished
        case .aLittleHot: .aLittleHot
        case .workAppropriate: .workAppropriate
        case .authoritative: .authoritative
        case .blendIn: .invisible
        case .playful: .playful
        case .lowEffort: .lowEffort
        case .experimental: .experimental
        case .photoReady: .photoReady
        case .freeToMove: .physicallyUnrestricted
        }
    }
}

extension ModelSlot {
    var slot: OutfitLayerSlot? {
        switch self {
        case .notApplicable: nil
        case .foundation: .foundation
        case .mainGarment: .mainGarment
        case .functionalLayer: .functionalLayer
        case .shoesAndSocks: .footSystem
        case .accessory: .accessory
        case .practicalExtra: .practicalExtra
        }
    }
}

extension ModelAxis {
    var axis: AdjustmentAxis? {
        switch self {
        case .notApplicable: nil
        case .warmth: .warmth
        case .formality: .formality
        case .coverage: .coverage
        case .comfort: .comfort
        case .support: .support
        case .boldness: .boldness
        case .effort: .effort
        case .freedomToMove: .movement
        }
    }
}

extension ModelDirection {
    var direction: AdjustmentDirection? {
        switch self {
        case .notApplicable: nil
        case .more: .more
        case .less: .less
        }
    }
}

extension ModelQuestion {
    var kind: InterrogationKind? {
        switch self {
        case .notApplicable: nil
        case .whatMightNotWork: .failureModes
        case .whyThisWasChosen: .reasoning
        case .whatItNeedsUnderneath: .dependencies
        case .whetherItSuitsTheWeather: .weatherFit
        }
    }
}
