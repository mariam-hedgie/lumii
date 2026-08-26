import Foundation

// MARK: - Per-item scoring

extension StyleRecommendationEngine {
    /// Everything weighed about one item taking one job.
    ///
    /// Order matters only for readability; the score is a sum. Each rule either
    /// produces a signed factor with named evidence, or an explicit
    /// `undetermined` factor worth zero. Nothing scores off an assumption.
    func factors(
        for item: ClosetItem,
        role: GarmentRole,
        slot: OutfitSlotPlan.PlannedSlot,
        weights: RecommendationWeights,
        signals: [UUID: LearnedItemSignal],
        context: RecommendationContext
    ) -> [ScoreFactor] {
        var factors: [ScoreFactor] = [
            .supports(
                .roleFit,
                weights.roleFit,
                evidence: .rule("\(item.name) can be your \(role.displayName)"),
                detail: "\(item.name) is \(slot.label)."
            )
        ]

        if item.availability == .clean {
            factors.append(
                .supports(
                    .freshness,
                    weights.freshness,
                    evidence: .userConfirmed("\(item.name) is clean"),
                    detail: "\(item.name) is clean and ready."
                )
            )
        }

        if slot.key.hasPrefix("formula.") {
            factors.append(
                .supports(
                    .formula,
                    weights.formula,
                    evidence: .userConfirmed("your saved formula asks for \(slot.label)"),
                    detail: "\(item.name) fills the \(slot.label) step of your saved formula."
                )
            )
        }

        factors.append(contentsOf: warmthFactors(item, slot: slot.slot, weights: weights, context: context))
        factors.append(contentsOf: occasionFactors(item, weights: weights, context: context))
        factors.append(contentsOf: movementFactors(item, role: role, weights: weights, context: context))
        factors.append(contentsOf: comfortFactors(item, role: role, weights: weights, context: context))
        factors.append(contentsOf: bodyStateFactors(item, role: role, weights: weights, context: context))
        factors.append(contentsOf: coverageFactors(item, role: role, weights: weights, context: context))
        factors.append(contentsOf: fitRuleFactors(item, weights: weights, context: context))
        factors.append(contentsOf: styleDirectionFactors(item, weights: weights, context: context))
        factors.append(contentsOf: paletteFactors(item, weights: weights, context: context))
        factors.append(contentsOf: effortFactors(item, weights: weights, context: context))
        factors.append(contentsOf: feedbackFactors(item, weights: weights, signals: signals, context: context))

        return factors
    }

    // MARK: Warmth

    /// The warmth this slot wants, on the 0-5 capture scale, or nil when the
    /// day was never described in temperature terms at all.
    private func warmthTarget(for slot: OutfitLayerSlot, context: RecommendationContext) -> Int? {
        guard let need = context.warmthNeed?.value else {
            // Without a stated warmth need, the only thing Lumii knows is the
            // minimum the requirements carry. A minimum of `none` is not a
            // preference for thin layers, so nothing is scored.
            guard slot == .functionalLayer, context.requirements.minimumOuterLayerWarmth > .none else { return nil }
            return context.requirements.minimumOuterLayerWarmth.rawValue
        }

        switch slot {
        case .functionalLayer:
            return context.requirements.minimumOuterLayerWarmth.rawValue
        case .mainGarment:
            switch need {
            case .cold: return 3
            case .cool, .variableNeedsLayers, .mild: return 2
            case .warm: return 1
            case .hot: return 0
            }
        default:
            return nil
        }
    }

    private func warmthFactors(
        _ item: ClosetItem,
        slot: OutfitLayerSlot,
        weights: RecommendationWeights,
        context: RecommendationContext
    ) -> [ScoreFactor] {
        guard let target = warmthTarget(for: slot, context: context) else { return [] }

        guard let warmth = item.attributes.warmth else {
            return [
                .undetermined(
                    .warmth,
                    detail: "lumii does not know how warm \(item.name) is.",
                    because: "no warmth is recorded for \(item.name)"
                )
            ]
        }

        let difference = Double(warmth.value.rawValue - target)
        let evidence = warmth.evidence("\(item.name) is warmth \(warmth.value.rawValue) of 5")

        if difference >= 0, difference <= 1 {
            return [
                .supports(
                    .warmth,
                    weights.warmth * (1 - difference * 0.25),
                    evidence: evidence,
                    detail: "\(item.name) matches the temperature you described."
                )
            ]
        }
        if difference > 1 {
            return [
                .opposes(
                    .warmth,
                    weights.warmth * min(1, (difference - 1) / 3),
                    evidence: evidence,
                    detail: "\(item.name) is warmer than the day you described needs."
                )
            ]
        }
        return [
            .opposes(
                .warmth,
                weights.warmth * min(1, -difference / 3),
                evidence: evidence,
                detail: "\(item.name) is thinner than the day you described needs."
            )
        ]
    }

    // MARK: Occasion

    private func occasionFactors(
        _ item: ClosetItem,
        weights: RecommendationWeights,
        context: RecommendationContext
    ) -> [ScoreFactor] {
        guard let expected = context.expectedFormality, let mode = context.occasionMode else { return [] }
        guard let formality = item.attributes.formality else {
            return [
                .undetermined(
                    .occasion,
                    detail: "lumii does not know how formal \(item.name) is.",
                    because: "no formality is recorded for \(item.name)"
                )
            ]
        }

        let distance = abs(formality.value.rawValue - expected.rawValue)
        let evidence = formality.evidence("\(item.name) reads \(formality.value)")

        if distance == 0 {
            return [
                .supports(
                    .occasion,
                    weights.occasion,
                    evidence: evidence,
                    detail: "\(item.name) is pitched right for \(mode.name)."
                )
            ]
        }
        if distance == 1 {
            return [
                .supports(
                    .occasion,
                    weights.occasion * 0.4,
                    evidence: evidence,
                    detail: "\(item.name) is close to what \(mode.name) expects."
                )
            ]
        }
        return [
            .opposes(
                .occasion,
                weights.occasion * min(1, Double(distance - 1) / 2),
                evidence: evidence,
                detail: "\(item.name) sits away from what \(mode.name) expects."
            )
        ]
    }

    // MARK: Movement

    private func movementFactors(
        _ item: ClosetItem,
        role: GarmentRole,
        weights: RecommendationWeights,
        context: RecommendationContext
    ) -> [ScoreFactor] {
        var factors: [ScoreFactor] = []
        var sawSeatedDemand = false
        var sawFootDemand = false

        for demand in context.constraints.movementDemands {
            switch demand.value {
            case .sitting, .sittingAfterEating, .driving, .cycling, .bending, .reaching:
                guard RoleGroup.lowerBody.contains(role) || RoleGroup.onePiece.contains(role), !sawSeatedDemand else { continue }
                sawSeatedDemand = true
                factors.append(stretchFactor(item, weights: weights, kind: .movement, demand: demand.value.displayName))
            case .walking, .standingLong, .stairs, .dancing, .sports:
                guard role == .shoes, !sawFootDemand else { continue }
                sawFootDemand = true
                factors.append(footSteadinessFactor(item, weights: weights, kind: .movement, demand: demand.value.displayName))
            case .carryingThings:
                guard role == .bag else { continue }
                factors.append(
                    .supports(
                        .movement,
                        weights.movement * 0.5,
                        evidence: .rule("\(item.name) carries things"),
                        detail: "\(item.name) handles the carrying you mentioned."
                    )
                )
            }
        }

        return factors
    }

    private func stretchFactor(
        _ item: ClosetItem,
        weights: RecommendationWeights,
        kind: ScoringFactorKind,
        demand: String
    ) -> ScoreFactor {
        guard let stretch = item.attributes.stretch else {
            return .undetermined(
                kind,
                detail: "lumii does not know how much \(item.name) gives.",
                because: "no stretch is recorded for \(item.name)"
            )
        }
        let evidence = stretch.evidence("\(item.name) has \(stretch.value) stretch")
        switch stretch.value {
        case .high, .moderate:
            return .supports(
                kind,
                weights[kind] * (stretch.value == .high ? 1.0 : 0.7),
                evidence: evidence,
                detail: "\(item.name) gives enough for \(demand)."
            )
        case .slight:
            return .supports(kind, weights[kind] * 0.2, evidence: evidence, detail: "\(item.name) gives a little for \(demand).")
        case .none:
            return .opposes(kind, weights[kind] * 0.8, evidence: evidence, detail: "\(item.name) has no give, which \(demand) will find.")
        }
    }

    private func footSteadinessFactor(
        _ item: ClosetItem,
        weights: RecommendationWeights,
        kind: ScoringFactorKind,
        demand: String
    ) -> ScoreFactor {
        guard let construction = item.attributes.footConstruction else {
            return .undetermined(
                kind,
                detail: "lumii does not know how \(item.name) is built.",
                because: "no shoe construction is recorded for \(item.name)"
            )
        }
        let evidence = construction.evidence("\(item.name) is a \(construction.value.displayName)")
        return construction.value.isSteadyOnFoot
            ? .supports(kind, weights[kind], evidence: evidence, detail: "\(item.name) is steady for \(demand).")
            : .opposes(kind, weights[kind] * 0.9, evidence: evidence, detail: "\(item.name) is not the shoe for \(demand).")
    }

    // MARK: Comfort

    private func comfortFactors(
        _ item: ClosetItem,
        role: GarmentRole,
        weights: RecommendationWeights,
        context: RecommendationContext
    ) -> [ScoreFactor] {
        var factors: [ScoreFactor] = []

        for priority in context.constraints.comfortPriorities {
            switch priority.value {
            case .looseWaistband, .noTightBand:
                guard RoleGroup.lowerBody.contains(role) else { continue }
                factors.append(stretchFactor(item, weights: weights, kind: .comfort, demand: "a waistband you can forget about"))
            case .softFabricOnly, .noItch:
                factors.append(fabricFeelFactor(item, weights: weights, kind: .comfort))
            case .breathable:
                factors.append(breathabilityFactor(item, weights: weights, kind: .comfort))
            case .supportive:
                guard RoleGroup.foundation.contains(role) else { continue }
                factors.append(
                    .supports(
                        .comfort,
                        weights.comfort * 0.6,
                        evidence: .rule("\(item.name) is a support piece"),
                        detail: "\(item.name) is there for the support you asked for."
                    )
                )
            case .shoesForDistance:
                guard role == .shoes else { continue }
                factors.append(footSteadinessFactor(item, weights: weights, kind: .comfort, demand: "distance"))
            case .easyBathroomAccess:
                guard role == .jumpsuit || role == .bodysuit else { continue }
                factors.append(
                    .opposes(
                        .comfort,
                        weights.comfort * 0.8,
                        evidence: .rule("a \(role.displayName) has to come off entirely"),
                        detail: "\(item.name) is awkward for the easy bathroom access you asked for."
                    )
                )
            case .noAdhesive:
                guard role == .stickOnBra else { continue }
                factors.append(
                    .opposes(
                        .comfort,
                        weights.comfort,
                        evidence: .userConfirmed("no adhesive today"),
                        detail: "\(item.name) is adhesive, which you asked to avoid."
                    )
                )
            }
        }

        return factors
    }

    /// Fibres people describe as soft against skin, and the ones they do not.
    /// A deliberately short, explicit list — an unrecognised fibre is unknown.
    private static let softFibers: Set<String> = ["cotton", "modal", "silk", "cashmere", "bamboo", "jersey", "tencel", "lyocell"]
    private static let scratchyFibers: Set<String> = ["wool", "mohair", "angora", "tweed"]
    private static let breathableFibers: Set<String> = ["cotton", "linen", "silk", "merino", "bamboo", "tencel", "lyocell"]
    private static let unbreathableFibers: Set<String> = ["polyester", "acrylic", "nylon", "pleather", "vinyl"]

    private func fabricFeelFactor(_ item: ClosetItem, weights: RecommendationWeights, kind: ScoringFactorKind) -> ScoreFactor {
        guard let fabric = item.attributes.fabric, let fiber = fabric.value.primaryFiber?.lowercased() else {
            return .undetermined(
                kind,
                detail: "lumii does not know what \(item.name) is made of.",
                because: "no fabric is recorded for \(item.name)"
            )
        }
        let evidence = fabric.evidence("\(item.name) is \(fiber)")
        if Self.softFibers.contains(fiber) {
            return .supports(kind, weights[kind] * 0.7, evidence: evidence, detail: "\(item.name) is soft against skin.")
        }
        if Self.scratchyFibers.contains(fiber) {
            return .opposes(kind, weights[kind] * 0.7, evidence: evidence, detail: "\(item.name) can scratch, and you asked for soft only.")
        }
        return .undetermined(
            kind,
            detail: "lumii cannot say how \(fiber) feels to you.",
            because: "\(fiber) is not one of the fibres lumii has a rule for"
        )
    }

    private func breathabilityFactor(_ item: ClosetItem, weights: RecommendationWeights, kind: ScoringFactorKind) -> ScoreFactor {
        guard let fabric = item.attributes.fabric, let fiber = fabric.value.primaryFiber?.lowercased() else {
            return .undetermined(
                kind,
                detail: "lumii does not know what \(item.name) is made of.",
                because: "no fabric is recorded for \(item.name)"
            )
        }
        let evidence = fabric.evidence("\(item.name) is \(fiber)")
        if Self.breathableFibers.contains(fiber) {
            return .supports(kind, weights[kind] * 0.6, evidence: evidence, detail: "\(item.name) breathes.")
        }
        if Self.unbreathableFibers.contains(fiber) {
            return .opposes(kind, weights[kind] * 0.6, evidence: evidence, detail: "\(item.name) does not breathe much.")
        }
        return .undetermined(
            kind,
            detail: "lumii cannot say how \(fiber) breathes.",
            because: "\(fiber) is not one of the fibres lumii has a rule for"
        )
    }

    // MARK: Body state

    private func bodyStateFactors(
        _ item: ClosetItem,
        role: GarmentRole,
        weights: RecommendationWeights,
        context: RecommendationContext
    ) -> [ScoreFactor] {
        var factors: [ScoreFactor] = []

        for signal in context.constraints.bodyState {
            switch signal.value {
            case .bloated, .tender, .swollen:
                guard RoleGroup.lowerBody.contains(role) || RoleGroup.onePiece.contains(role) else { continue }
                factors.append(stretchFactor(item, weights: weights, kind: .bodyState, demand: "feeling \(signal.value.displayName)"))
            case .runningHot:
                factors.append(warmthPreferenceFactor(item, weights: weights, preferWarmer: false, because: "you said you are running hot"))
            case .runningCold:
                factors.append(warmthPreferenceFactor(item, weights: weights, preferWarmer: true, because: "you said you are running cold"))
            case .soreFeet:
                guard role == .shoes else { continue }
                factors.append(footSteadinessFactor(item, weights: weights, kind: .bodyState, demand: "sore feet"))
            case .sensorySensitive:
                factors.append(fabricFeelFactor(item, weights: weights, kind: .bodyState))
            case .wantingCompression:
                guard RoleGroup.lowerBody.contains(role) || RoleGroup.upperBody.contains(role) else { continue }
                factors.append(compressionFactor(item, weights: weights, wantsCompression: true))
            case .avoidingCompression:
                guard RoleGroup.lowerBody.contains(role) || RoleGroup.upperBody.contains(role) else { continue }
                factors.append(compressionFactor(item, weights: weights, wantsCompression: false))
            case .tired:
                factors.append(
                    .supports(
                        .bodyState,
                        item.attributes.care?.value.isHighEffortToReset == true ? 0 : weights.bodyState * 0.2,
                        evidence: .rule("nothing here asks anything of you"),
                        detail: "\(item.name) asks nothing extra of a tired day."
                    )
                )
            }
        }

        return factors
    }

    private func warmthPreferenceFactor(
        _ item: ClosetItem,
        weights: RecommendationWeights,
        preferWarmer: Bool,
        because reason: String
    ) -> ScoreFactor {
        guard let warmth = item.attributes.warmth else {
            return .undetermined(
                .bodyState,
                detail: "lumii does not know how warm \(item.name) is.",
                because: "no warmth is recorded for \(item.name)"
            )
        }
        let scale = Double(warmth.value.rawValue) / 5.0
        let alignment = preferWarmer ? scale : 1 - scale
        let evidence = warmth.evidence("\(item.name) is warmth \(warmth.value.rawValue) of 5")
        return alignment >= 0.5
            ? .supports(.bodyState, weights.bodyState * (alignment - 0.5) * 2, evidence: evidence, detail: "\(item.name) suits \(reason).")
            : .opposes(.bodyState, weights.bodyState * (0.5 - alignment) * 2, evidence: evidence, detail: "\(item.name) works against \(reason).")
    }

    private func compressionFactor(_ item: ClosetItem, weights: RecommendationWeights, wantsCompression: Bool) -> ScoreFactor {
        guard let stretch = item.attributes.stretch else {
            return .undetermined(
                .bodyState,
                detail: "lumii does not know how \(item.name) holds.",
                because: "no stretch is recorded for \(item.name)"
            )
        }
        let isCompressive = stretch.value >= .moderate
        let evidence = stretch.evidence("\(item.name) has \(stretch.value) stretch")
        let matches = isCompressive == wantsCompression
        let phrase = wantsCompression ? "the compression you wanted" : "staying off your skin"
        return matches
            ? .supports(.bodyState, weights.bodyState * 0.6, evidence: evidence, detail: "\(item.name) gives you \(phrase).")
            : .opposes(.bodyState, weights.bodyState * 0.6, evidence: evidence, detail: "\(item.name) works against \(phrase).")
    }

    // MARK: Coverage

    private func coverageFactors(
        _ item: ClosetItem,
        role: GarmentRole,
        weights: RecommendationWeights,
        context: RecommendationContext
    ) -> [ScoreFactor] {
        guard let coverage = context.constraints.coverage else { return [] }
        var factors: [ScoreFactor] = []

        switch coverage.value {
        case .asUsual:
            return []
        case .moreCoverage, .coverStomach, .coverBack:
            if let opacity = item.attributes.opacity {
                let evidence = opacity.evidence("\(item.name) is \(opacity.value)")
                factors.append(
                    opacity.value.showsWhatIsUnderneath
                        ? .opposes(.coverage, weights.coverage * 0.8, evidence: evidence, detail: "\(item.name) is sheer, and you asked for more coverage.")
                        : .supports(.coverage, weights.coverage * 0.6, evidence: evidence, detail: "\(item.name) covers.")
                )
            } else {
                factors.append(
                    .undetermined(
                        .coverage,
                        detail: "lumii does not know how opaque \(item.name) is.",
                        because: "no opacity is recorded for \(item.name)"
                    )
                )
            }
            if let neckline = item.attributes.neckline, neckline.value.exposesEverydayBraStraps || neckline.value == .deepV {
                factors.append(
                    .opposes(
                        .coverage,
                        weights.coverage * 0.5,
                        evidence: neckline.evidence("\(item.name) has a \(neckline.value.displayName)"),
                        detail: "the \(neckline.value.displayName) on \(item.name) shows more than you asked for."
                    )
                )
            }
        case .coverArms:
            if role == .cami || role == .bodysuit {
                factors.append(
                    .opposes(
                        .coverage,
                        weights.coverage * 0.7,
                        evidence: .rule("a \(role.displayName) leaves the arms bare"),
                        detail: "\(item.name) leaves your arms bare."
                    )
                )
            } else if role == .sweater || role == .shirt {
                factors.append(
                    .supports(
                        .coverage,
                        weights.coverage * 0.6,
                        evidence: .rule("a \(role.displayName) covers the arms"),
                        detail: "\(item.name) covers your arms."
                    )
                )
            }
        case .coverLegs:
            if role == .shorts {
                factors.append(
                    .opposes(
                        .coverage,
                        weights.coverage * 0.8,
                        evidence: .rule("shorts leave the legs bare"),
                        detail: "\(item.name) leaves your legs bare."
                    )
                )
            } else if role == .trousers || role == .jeans {
                factors.append(
                    .supports(
                        .coverage,
                        weights.coverage * 0.6,
                        evidence: .rule("full-length trousers cover the legs"),
                        detail: "\(item.name) covers your legs."
                    )
                )
            }
        case .lessCoverage:
            if let opacity = item.attributes.opacity, opacity.value == .opaque {
                factors.append(
                    .opposes(
                        .coverage,
                        weights.coverage * 0.3,
                        evidence: opacity.evidence("\(item.name) is fully opaque"),
                        detail: "\(item.name) is more covered up than you asked for."
                    )
                )
            }
        }

        return factors
    }

    // MARK: Fit rules

    /// Whether a user-written hard rule rules this item out entirely.
    ///
    /// Only a rule the user marked a hard constraint can exclude. "Usually
    /// avoid" is a strong weight, not a ban — a sparse closet should still get
    /// an answer with the reason attached.
    func isExcludedByHardRule(_ item: ClosetItem, context: RecommendationContext) -> Bool {
        context.profile
            .activeFitRules(for: item.category, at: context.now, session: context.session)
            .contains { rule in
                rule.isHardConstraint && rule.stance.isBlocking && matchedToken(rule.wording.originalText, in: item) != nil
            }
    }

    private func fitRuleFactors(
        _ item: ClosetItem,
        weights: RecommendationWeights,
        context: RecommendationContext
    ) -> [ScoreFactor] {
        context.profile
            .activeFitRules(for: item.category, at: context.now, session: context.session)
            .compactMap { rule -> ScoreFactor? in
                guard matchedToken(rule.wording.originalText, in: item) != nil else { return nil }
                let wording = rule.wording.originalText
                switch rule.stance {
                case .love:
                    return .supports(
                        .fitRule,
                        weights.fitRule,
                        evidence: .userConfirmed("you love \(wording)"),
                        detail: "\(item.name) keeps the shape you like."
                    )
                case .usuallyAvoid:
                    return .opposes(
                        .fitRule,
                        weights.fitRule * 2,
                        evidence: .userConfirmed("you usually avoid \(wording)"),
                        detail: "\(item.name) is a shape you usually avoid."
                    )
                case .onlyWithSolution(let solution):
                    return .opposes(
                        .fitRule,
                        weights.fitRule * 0.5,
                        evidence: .userConfirmed("\(wording) only works with \(solution)"),
                        detail: "\(item.name) needs \(solution) to work."
                    )
                case .openToExperiment:
                    return .supports(
                        .fitRule,
                        weights.fitRule * 0.25,
                        evidence: .userConfirmed("you are open to experimenting with \(wording)"),
                        detail: "\(item.name) is one you said you would try."
                    )
                }
            }
    }

    // MARK: Style system

    private func styleDirectionFactors(
        _ item: ClosetItem,
        weights: RecommendationWeights,
        context: RecommendationContext
    ) -> [ScoreFactor] {
        context.styleDirections.compactMap { direction -> ScoreFactor? in
            let matched = matchedToken(direction.name, in: item) ?? matchedToken(direction.description.originalText, in: item)
            guard matched != nil else { return nil }

            let priorityScale: Double
            switch direction.priority {
            case .primary: priorityScale = 1.0
            case .growingInto: priorityScale = 0.8
            case .available: priorityScale = 0.6
            case .occasional: priorityScale = 0.4
            case .notToday: return nil
            }

            var scale = priorityScale
            if let override = context.session.activeOverride(for: .styleDirection(direction.id), at: context.now) {
                scale *= RecommendationWeights.multiplier(for: override.effect)
            }
            guard scale > 0 else { return nil }

            return .supports(
                .styleDirection,
                weights.styleDirection * scale,
                evidence: .userConfirmed("your \(direction.name) direction"),
                detail: "\(item.name) brings in the \(direction.name) layer."
            )
        }
    }

    private func paletteFactors(
        _ item: ClosetItem,
        weights: RecommendationWeights,
        context: RecommendationContext
    ) -> [ScoreFactor] {
        let palette = context.profile.palette
        guard !palette.core.isEmpty || !palette.accents.isEmpty else { return [] }
        guard !item.attributes.colors.isEmpty else { return [] }

        for entry in palette.core where item.attributes.colors.contains(where: { sameColor($0.value, entry.color) }) {
            return [
                .supports(
                    .palette,
                    weights.palette,
                    evidence: .userConfirmed("\(entry.color.name) is a core colour for you"),
                    detail: "\(item.name) sits in your core palette."
                )
            ]
        }
        for entry in palette.accents where item.attributes.colors.contains(where: { sameColor($0.value, entry.color) }) {
            return [
                .supports(
                    .palette,
                    weights.palette * 0.6,
                    evidence: .userConfirmed("\(entry.color.name) is an accent for you"),
                    detail: "\(item.name) is one of your accents."
                )
            ]
        }
        return []
    }

    private func sameColor(_ lhs: GarmentColor, _ rhs: GarmentColor) -> Bool {
        lhs.name.caseInsensitiveCompare(rhs.name) == .orderedSame
            || (lhs.hex != nil && lhs.hex?.caseInsensitiveCompare(rhs.hex ?? "") == .orderedSame)
    }

    // MARK: Effort

    private func effortFactors(
        _ item: ClosetItem,
        weights: RecommendationWeights,
        context: RecommendationContext
    ) -> [ScoreFactor] {
        let wantsLowEffort = context.scope == .fastClothesAndShoes
            || context.constraints.allIntents.contains(.lowEffort)
            || context.constraints.allIntents.contains(.effortless)
        guard wantsLowEffort, let care = item.attributes.care, care.value.isHighEffortToReset else { return [] }

        return [
            .opposes(
                .effort,
                weights.effort,
                evidence: care.evidence("\(item.name) is not machine washable"),
                detail: "\(item.name) costs you a trip to the cleaners afterwards."
            )
        ]
    }

    // MARK: Learned feedback

    private func feedbackFactors(
        _ item: ClosetItem,
        weights: RecommendationWeights,
        signals: [UUID: LearnedItemSignal],
        context: RecommendationContext
    ) -> [ScoreFactor] {
        guard let signal = signals[item.id] else { return [] }
        var factors: [ScoreFactor] = []

        let net = signal.positives - signal.negatives
        if net != 0 {
            let magnitude = min(1.0, Double(abs(net)) / 2.0)
            let days = signal.positives + signal.negatives
            let evidence = FactorEvidence.userConfirmed(
                "you released \(days) day\(days == 1 ? "" : "s") of feedback about \(item.name)"
            )
            factors.append(
                net > 0
                    ? .supports(.learnedFeedback, weights.learnedFeedback * magnitude, evidence: evidence, detail: "\(item.name) has worked for you before.")
                    : .opposes(.learnedFeedback, weights.learnedFeedback * magnitude, evidence: evidence, detail: "\(item.name) has not worked for you before.")
            )
        }

        if let need = context.warmthNeed?.value {
            let wantsWarm = need == .cold || need == .cool
            if signal.ranWarm > signal.ranCold, wantsWarm == false {
                factors.append(
                    .opposes(
                        .learnedFeedback,
                        weights.learnedFeedback * 0.5,
                        evidence: .userConfirmed("you told lumii \(item.name) ran warm"),
                        detail: "\(item.name) ran warm on you last time."
                    )
                )
            }
            if signal.ranCold > signal.ranWarm, wantsWarm {
                factors.append(
                    .opposes(
                        .learnedFeedback,
                        weights.learnedFeedback * 0.5,
                        evidence: .userConfirmed("you told lumii \(item.name) ran cold"),
                        detail: "\(item.name) ran cold on you last time."
                    )
                )
            }
        }

        return factors
    }

    // MARK: Whole-look factors

    /// What is true about the combination rather than about any one piece.
    ///
    /// This is why the engine scores looks and not garments: a top that is a
    /// fine answer alone can be the wrong answer with these trousers.
    func lookFactors(
        for items: [ClosetItem],
        weights: RecommendationWeights,
        context: RecommendationContext
    ) -> [ScoreFactor] {
        var factors: [ScoreFactor] = []

        // Total warmth across the whole look, against the day described.
        if let need = context.warmthNeed {
            let known = items.compactMap(\.attributes.warmth)
            if known.isEmpty {
                factors.append(
                    .undetermined(
                        .warmth,
                        detail: "lumii cannot judge how warm this look is overall.",
                        because: "none of these pieces has a recorded warmth"
                    )
                )
            } else {
                let total = known.reduce(0) { $0 + $1.value.rawValue }
                let band = warmthBand(for: need.value)
                let allConfirmed = known.allSatisfy(\.isUserConfirmed)
                let evidence: FactorEvidence = allConfirmed
                    ? .userConfirmed("this look adds up to warmth \(total)")
                    : .derived("this look adds up to warmth \(total)", known.map(\.confidence).min() ?? .low)

                if band.contains(total) {
                    factors.append(
                        .supports(
                            .coherence,
                            weights.coherence,
                            evidence: evidence,
                            detail: "together these come to about the right warmth for \(need.value.rawValue) weather."
                        )
                    )
                } else {
                    let distance = total < band.lowerBound ? band.lowerBound - total : total - band.upperBound
                    factors.append(
                        .opposes(
                            .coherence,
                            weights.coherence * min(1, Double(distance) / 4),
                            evidence: evidence,
                            detail: total < band.lowerBound
                                ? "together these come up short for \(need.value.rawValue) weather."
                                : "together these are more than \(need.value.rawValue) weather needs."
                        )
                    )
                }
            }
        }

        // Whether the pieces read at the same level of dress.
        let formalities = items.compactMap(\.attributes.formality)
        if formalities.count >= 2 {
            let values = formalities.map(\.value.rawValue)
            let spread = (values.max() ?? 0) - (values.min() ?? 0)
            let allConfirmed = formalities.allSatisfy(\.isUserConfirmed)
            let description = "these pieces span \(spread) step\(spread == 1 ? "" : "s") of formality"
            let evidence: FactorEvidence = allConfirmed
                ? .userConfirmed(description)
                : .derived(description, formalities.map(\.confidence).min() ?? .low)

            factors.append(
                spread <= 1
                    ? .supports(.coherence, weights.coherence * 0.5, evidence: evidence, detail: "the pieces read at the same level of dress.")
                    : .opposes(.coherence, weights.coherence * min(1, Double(spread - 1) / 3), evidence: evidence, detail: "the pieces pull in different directions on how dressed-up they read.")
            )
        }

        // An occasion Lumii was told about but has no formality for.
        if let occasion = context.constraints.occasion, context.expectedFormality == nil {
            factors.append(
                .undetermined(
                    .occasion,
                    detail: "lumii does not know how dressed \(occasion.value) expects you to be.",
                    because: "no occasion mode with an expected formality matches \(occasion.value)"
                )
            )
        }

        return factors
    }

    private func warmthBand(for need: WarmthNeed) -> ClosedRange<Int> {
        switch need {
        case .cold: 8...16
        case .cool: 6...11
        case .variableNeedsLayers: 5...11
        case .mild: 3...8
        case .warm: 2...6
        case .hot: 0...4
        }
    }

    // MARK: Gaps

    func gap(for slot: OutfitSlotPlan.PlannedSlot, context: RecommendationContext, isBlocking: Bool) -> WardrobeGap {
        let accepted = Set(slot.roles)
        let ownedButAway = context.closet.filter { !$0.isWearableToday && $0.canPlayAny(of: accepted) }
        let roleNames = slot.roles.map(\.displayName).joined(separator: " or ")

        let request: String
        if let first = ownedButAway.first, let reason = first.unavailabilityExplanation {
            request = isBlocking
                ? "this look needs \(slot.label). your \(first.name) would do it, but \(reason)."
                : "you could add \(slot.label). your \(first.name) would do it, but \(reason)."
        } else if isBlocking {
            request = "lumii cannot finish this look without \(slot.label). add \(roleNames) next and it can."
        } else {
            request = "you could add \(slot.label) — lumii has nothing that plays that part today."
        }

        return WardrobeGap(
            slot: slot.slot,
            roles: slot.roles,
            label: slot.label,
            isBlocking: isBlocking,
            request: request,
            ownedButUnavailable: ownedButAway.map(\.id)
        )
    }

    // MARK: Lexical matching

    private static let ignoredWords: Set<String> = [
        "with", "that", "this", "them", "they", "have", "from", "your", "when",
        "only", "very", "then", "than", "into", "over", "under", "some", "more",
        "most", "like", "want", "wear", "look", "make", "keep", "just", "also",
        "same", "does", "doesn", "must", "much", "will", "would", "about"
    ]

    /// The first meaningful word of the user's own wording that also appears in
    /// this item's own wording. Deliberately lexical: Lumii matches what the
    /// user wrote against what the user (or a confirmed attribute) named. It
    /// does not infer that "oversized" describes a garment it has never been
    /// told is oversized.
    func matchedToken(_ wording: String, in item: ClosetItem) -> String? {
        let haystackParts = [item.name, item.originalNote]
            + item.colors.map(\.name)
            + item.roles.map(\.displayName).sorted()
        let haystack = haystackParts.joined(separator: " ").lowercased()
        guard !haystack.isEmpty else { return nil }

        let tokens = wording
            .lowercased()
            .split(whereSeparator: { !$0.isLetter })
            .map(String.init)
            .filter { $0.count >= 4 && !Self.ignoredWords.contains($0) }

        return tokens.first { haystack.contains($0) }
    }
}
