import Foundation

// MARK: - Turning an assembly into an answer

extension StyleRecommendationEngine {
    /// Builds the graph, raises its dependencies, and writes the explanation.
    func finish(
        _ assembly: Assembly,
        context: RecommendationContext,
        weights: RecommendationWeights,
        order: [UUID: Int],
        signals: [UUID: LearnedItemSignal]
    ) -> StyledRecommendation {
        let items = assembly.filled.map(\.item)

        let layers = assembly.filled.map { entry in
            OutfitLayer(
                id: entry.slot.id,
                slot: entry.slot.slot,
                role: entry.role,
                itemID: entry.item.id,
                isRequired: entry.slot.isRequired,
                orderWithinSlot: entry.slot.orderWithinSlot,
                note: entry.slot.label
            )
        }

        let caveats = self.caveats(for: assembly, layers: layers, context: context)

        var outfit = Outfit(
            id: StableID.make(["outfit", assembly.plan.shape] + items.map(\.id.uuidString)),
            layers: layers,
            representation: .flatLay,
            request: context.request,
            practicalNotes: caveats,
            status: .proposed,
            createdAt: context.now
        )

        // Lumii only claims a day is long enough to need socks when it was
        // actually told something about the day.
        let dayIsDescribed = context.timeWindow != nil || !context.constraints.movementDemands.isEmpty
        outfit = detector.applying(
            to: outfit,
            closet: context.closet,
            needsFootLayerForTheDay: dayIsDescribed ? context.wantsFootLayer : nil
        )

        let itemScores = assembly.filled.map { entry in
            ItemScore(
                itemID: entry.item.id,
                itemName: entry.item.name,
                role: entry.role,
                layerID: entry.slot.id,
                factors: entry.factors
            )
        }
        let score = OutfitScore(itemScores: itemScores, lookFactors: assembly.lookFactors)

        return StyledRecommendation(
            outfit: outfit,
            items: items,
            score: score,
            reason: reason(for: score, assembly: assembly),
            caveats: caveats,
            gaps: assembly.openGaps,
            alternatives: alternatives(for: assembly, weights: weights, order: order, signals: signals, context: context)
        )
    }

    // MARK: Reason

    /// The decisive factors, in wearing order, in the user's language.
    ///
    /// At most four clauses: a reason nobody finishes reading is not a reason.
    func reason(for score: OutfitScore, assembly: Assembly) -> RecommendationReason {
        var candidates: [(order: Int, magnitude: Double, clause: ReasonClause)] = []

        for (index, itemScore) in score.itemScores.enumerated() {
            guard let decisive = itemScore.decisiveFactor else { continue }
            candidates.append((
                index,
                abs(decisive.contribution),
                ReasonClause(itemID: itemScore.itemID, kind: decisive.kind, evidence: decisive.evidence, text: decisive.detail)
            ))
        }

        if let topLook = score.lookFactors
            .filter({ $0.direction != .unknown && abs($0.contribution) > 0 })
            .max(by: { lhs, rhs in
                abs(lhs.contribution).comparableValue == abs(rhs.contribution).comparableValue
                    ? lhs.kind > rhs.kind
                    : abs(lhs.contribution) < abs(rhs.contribution)
            }) {
            candidates.append((
                score.itemScores.count,
                abs(topLook.contribution),
                ReasonClause(itemID: nil, kind: topLook.kind, evidence: topLook.evidence, text: topLook.detail)
            ))
        }

        let chosen = candidates
            .sorted { lhs, rhs in
                let left = lhs.magnitude.comparableValue
                let right = rhs.magnitude.comparableValue
                return left == right ? lhs.order < rhs.order : left > right
            }
            .prefix(4)
            .sorted { $0.order < $1.order }
            .map(\.clause)

        guard !chosen.isEmpty else {
            // Nothing weighed either way, which is itself the honest answer.
            let names = assembly.filled.map(\.item.name).joined(separator: ", ")
            return RecommendationReason(clauses: [
                ReasonClause(
                    itemID: nil,
                    kind: .roleFit,
                    evidence: .rule("these are the pieces that can play these parts today"),
                    text: "\(names) are what you have clean for the parts this look needs"
                )
            ])
        }

        return RecommendationReason(clauses: chosen)
    }

    // MARK: Caveats

    /// Practical caveats, raised only where evidence supports one.
    ///
    /// Note the deliberate absence: the engine's `unknown` factors live in the
    /// structured score, not here. A caveat is something to act on, not a list
    /// of everything Lumii has not been told.
    func caveats(
        for assembly: Assembly,
        layers: [OutfitLayer],
        context: RecommendationContext
    ) -> [PracticalNote] {
        var notes: [PracticalNote] = []
        let requirements = context.requirements
        let items = assembly.filled.map(\.item)

        // A layer thinner than the day the user described.
        if requirements.needsWarmLayer,
           let layerEntry = assembly.filled.first(where: { $0.slot.slot == .functionalLayer }),
           let warmth = layerEntry.item.warmthAttribute,
           warmth.value < requirements.minimumOuterLayerWarmth {
            notes.append(
                PracticalNote(
                    id: StableID.make("note", "thinLayer", layerEntry.item.id.uuidString),
                    kind: .weather,
                    text: "\(layerEntry.item.name) may not be warm enough on its own for the day you described.",
                    confidence: warmth.isUserConfirmed ? .high : .low,
                    layerID: layerEntry.slot.id
                )
            )
        }

        // Pieces whose warmth Lumii has never been told.
        let unknownWarmth = items.filter { $0.attributes.warmth == nil }
        if !unknownWarmth.isEmpty {
            notes.append(
                PracticalNote(
                    id: StableID.make(["note", "unknownWarmth"] + unknownWarmth.map(\.id.uuidString)),
                    kind: .weather,
                    text: "Lumii does not know how warm \(unknownWarmth.map(\.name).joined(separator: " or ")) is yet.",
                    confidence: .unknown
                )
            )
        }

        // Something the user would have reached for, left out for a reason.
        let skipped = context.closet.unavailableToday().filter { entry in
            requirements.requiredCategories.contains(entry.item.category)
        }
        if let first = skipped.first {
            notes.append(
                PracticalNote(
                    id: StableID.make("note", "skipped", first.item.id.uuidString),
                    kind: .care,
                    text: "\(first.item.name) is not in this look because \(first.reason).",
                    confidence: .certain
                )
            )
        }

        // The user's own fit notes for the body state they described today.
        let todaysStates = context.constraints.allBodyState.map { $0.rawValue.lowercased() }
        if !todaysStates.isEmpty {
            for entry in assembly.filled {
                for note in entry.item.fitNotes {
                    guard let noteState = note.bodyState?.lowercased(),
                          todaysStates.contains(where: { $0.contains(noteState) || noteState.contains($0) })
                    else { continue }
                    notes.append(
                        PracticalNote(
                            id: StableID.make("note", "fitNote", note.id.uuidString),
                            kind: .comfort,
                            text: "You said about \(entry.item.name): \u{201C}\(note.wording.originalText)\u{201D}",
                            confidence: .certain,
                            layerID: entry.slot.id
                        )
                    )
                }
            }
        }

        // Fit rules that work only with a specific styling solution.
        for entry in assembly.filled {
            for rule in context.profile.activeFitRules(for: entry.item.category, at: context.now, session: context.session) {
                guard case .onlyWithSolution(let solution) = rule.stance,
                      matchedToken(rule.wording.originalText, in: entry.item) != nil
                else { continue }
                notes.append(
                    PracticalNote(
                        id: StableID.make("note", "solution", rule.id.uuidString, entry.item.id.uuidString),
                        kind: .comfort,
                        text: "\(entry.item.name): you said \(rule.wording.originalText) only works with \(solution).",
                        confidence: .certain,
                        layerID: entry.slot.id
                    )
                )
            }
        }

        // A long day in something that costs a trip to the cleaners.
        if context.isLongDay {
            for entry in assembly.filled where entry.item.attributes.care?.value.isHighEffortToReset == true {
                notes.append(
                    PracticalNote(
                        id: StableID.make("note", "care", entry.item.id.uuidString),
                        kind: .care,
                        text: "\(entry.item.name) is not machine washable, and it is a long day.",
                        confidence: entry.item.attributes.care?.isUserConfirmed == true ? .certain : .medium,
                        layerID: entry.slot.id
                    )
                )
            }
        }

        _ = layers
        return notes
    }

    // MARK: Alternatives

    /// The ranked swap set for every filled layer.
    ///
    /// Each candidate is scored *in this look*, with the rest of the outfit
    /// held fixed, so the delta is honestly "what changes if you swap this one
    /// piece" rather than a standalone rating.
    func alternatives(
        for assembly: Assembly,
        weights: RecommendationWeights,
        order: [UUID: Int],
        signals: [UUID: LearnedItemSignal],
        context: RecommendationContext,
        limit: Int = 4
    ) -> [SlotAlternatives] {
        let wearable = context.closet.wearableToday()
        let usedIDs = Set(assembly.filled.map(\.item.id))
        let baselineItems = assembly.filled.map(\.item)
        let baselineLook = lookFactors(for: baselineItems, weights: weights, context: context)
            .reduce(0) { $0 + $1.contribution }

        return assembly.filled.map { entry in
            let currentTotal = entry.factors.reduce(0) { $0 + $1.contribution } + baselineLook
            let accepted = entry.slot.roles

            var options: [AlternativeOption] = []
            for candidate in wearable {
                guard candidate.id != entry.item.id, !usedIDs.contains(candidate.id) else { continue }
                guard let role = RoleGroup.role(for: candidate, filling: accepted) else { continue }
                guard !isExcludedByHardRule(candidate, context: context) else { continue }

                let candidateFactors = factors(
                    for: candidate,
                    role: role,
                    slot: entry.slot,
                    weights: weights,
                    signals: signals,
                    context: context
                )
                let swappedItems = baselineItems.map { $0.id == entry.item.id ? candidate : $0 }
                let swappedLook = lookFactors(for: swappedItems, weights: weights, context: context)
                    .reduce(0) { $0 + $1.contribution }
                let total = candidateFactors.reduce(0) { $0 + $1.contribution } + swappedLook

                let (kind, reason) = changeDescription(
                    from: entry.item,
                    fromFactors: entry.factors,
                    to: candidate,
                    toFactors: candidateFactors,
                    context: context
                )

                options.append(
                    AlternativeOption(
                        item: candidate,
                        scoreDelta: total - currentTotal,
                        kind: kind,
                        reason: reason
                    )
                )
            }

            options.sort { lhs, rhs in
                let left = lhs.scoreDelta.comparableValue
                let right = rhs.scoreDelta.comparableValue
                if left != right { return left > right }
                let leftOrder = order[lhs.item.id] ?? Int.max
                let rightOrder = order[rhs.item.id] ?? Int.max
                if leftOrder != rightOrder { return leftOrder < rightOrder }
                return lhs.item.name < rhs.item.name
            }

            return SlotAlternatives(
                layerID: entry.slot.id,
                role: entry.role,
                label: entry.slot.label,
                currentItemID: entry.item.id,
                options: Array(options.prefix(limit))
            )
        }
    }

    /// The one thing a swap changes, in the user's language.
    private func changeDescription(
        from current: ClosetItem,
        fromFactors: [ScoreFactor],
        to candidate: ClosetItem,
        toFactors: [ScoreFactor],
        context: RecommendationContext
    ) -> (ScoringFactorKind, String) {
        // A dependency the swap removes is the most useful thing to say first.
        if exposesStraps(current), !exposesStraps(candidate), candidate.attributes.neckline != nil {
            return (.coverage, "works with your everyday bra")
        }
        if current.opacity?.showsWhatIsUnderneath == true, let opacity = candidate.opacity, !opacity.showsWhatIsUnderneath {
            return (.coverage, "nothing needed underneath")
        }

        var deltas: [ScoringFactorKind: Double] = [:]
        for factor in fromFactors where factor.direction != .unknown {
            deltas[factor.kind, default: 0] -= factor.contribution
        }
        for factor in toFactors where factor.direction != .unknown {
            deltas[factor.kind, default: 0] += factor.contribution
        }

        let best = deltas
            .filter { $0.key != .roleFit && abs($0.value) > 0.0001 }
            .sorted { lhs, rhs in
                let left = abs(lhs.value).comparableValue
                let right = abs(rhs.value).comparableValue
                return left == right ? lhs.key < rhs.key : left > right
            }
            .first

        guard let best else {
            return (.roleFit, "a different read on the same job")
        }
        return (best.key, phrase(for: best.key, improves: best.value > 0, context: context))
    }

    private func exposesStraps(_ item: ClosetItem) -> Bool {
        (item.neckline?.exposesEverydayBraStraps ?? false) || (item.backExposure?.exposesBraBand ?? false)
    }

    private func phrase(for kind: ScoringFactorKind, improves: Bool, context: RecommendationContext) -> String {
        switch kind {
        case .warmth, .coherence:
            return improves ? "warmer for later" : "lighter to wear"
        case .movement:
            let demand = context.constraints.allMovementDemands.first?.displayName ?? "moving around"
            return improves ? "steadier for \(demand)" : "less steady for \(demand)"
        case .comfort:
            return improves ? "more comfortable for what you asked for" : "less comfortable than what you have on"
        case .bodyState:
            return improves ? "kinder to how you said you feel today" : "harder on how you said you feel today"
        case .coverage:
            return improves ? "more coverage" : "less coverage"
        case .occasion:
            return improves ? "closer to what the occasion expects" : "more casual than the occasion expects"
        case .fitRule:
            return improves ? "a shape you said you love" : "a shape you usually avoid"
        case .styleDirection:
            return improves ? "more your direction" : "further from your usual direction"
        case .palette:
            return improves ? "closer to your palette" : "outside your palette"
        case .freshness:
            return improves ? "clean rather than worn" : "worn rather than clean"
        case .effort:
            return improves ? "less to deal with afterwards" : "more to deal with afterwards"
        case .learnedFeedback:
            return improves ? "one you told Lumii worked" : "one you told Lumii did not work"
        case .formula:
            return improves ? "closer to your saved formula" : "away from your saved formula"
        case .roleFit, .multiRole, .sessionOverride:
            return "a different read on the same job"
        }
    }
}
