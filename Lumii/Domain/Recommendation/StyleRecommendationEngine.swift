import Foundation

// MARK: - Output

/// One clause of the answer, in plain language, tied to the evidence for it.
public struct ReasonClause: Sendable, Equatable, Codable, Hashable {
    /// The piece it is about, when it is about one.
    public let itemID: UUID?
    public let kind: ScoringFactorKind
    public let evidence: FactorEvidence
    /// The sentence fragment the user reads.
    public let text: String

    public init(itemID: UUID?, kind: ScoringFactorKind, evidence: FactorEvidence, text: String) {
        self.itemID = itemID
        self.kind = kind
        self.evidence = evidence
        self.text = text
    }
}

/// Why this look, said the way a person would say it.
///
/// The clauses are the structure; `sentence` is a convenience for a label. The
/// reasoning itself never lives only in the string.
public struct RecommendationReason: Sendable, Equatable, Codable, Hashable {
    public let clauses: [ReasonClause]

    public init(clauses: [ReasonClause]) {
        self.clauses = clauses
    }

    /// "the fitted base keeps the shape you like; the cardigan brings in the
    /// soft feminine layer; the trousers make it work-ready."
    public var sentence: String {
        guard !clauses.isEmpty else { return "" }
        return clauses.map(\.text).joined(separator: "; ") + "."
    }
}

/// A role the look wants and the closet cannot fill today.
///
/// `isBlocking` is the difference between "this outfit does not exist yet" and
/// "you could add socks". Both are honest answers; only one is a refusal.
public struct WardrobeGap: Sendable, Equatable, Codable, Hashable {
    public let slot: OutfitLayerSlot
    public let roles: [GarmentRole]
    /// The job in the user's language.
    public let label: String
    public let isBlocking: Bool
    /// What Lumii needs next, said once, plainly.
    public let request: String
    /// Items that could play this role but cannot be worn today, with why.
    public let ownedButUnavailable: [UUID]

    public init(
        slot: OutfitLayerSlot,
        roles: [GarmentRole],
        label: String,
        isBlocking: Bool,
        request: String,
        ownedButUnavailable: [UUID] = []
    ) {
        self.slot = slot
        self.roles = roles
        self.label = label
        self.isBlocking = isBlocking
        self.request = request
        self.ownedButUnavailable = ownedButUnavailable
    }
}

/// One credible replacement for a piece, and the one thing it changes.
public struct AlternativeOption: Sendable, Equatable {
    public let item: ClosetItem
    /// How the whole look's score moves if this is swapped in.
    public let scoreDelta: Double
    /// The factor that changed most.
    public let kind: ScoringFactorKind
    /// "more comfortable sitting", "warmer later", "works with your everyday bra".
    public let reason: String

    public init(item: ClosetItem, scoreDelta: Double, kind: ScoringFactorKind, reason: String) {
        self.item = item
        self.scoreDelta = scoreDelta
        self.kind = kind
        self.reason = reason
    }
}

/// The ranked swap set for one layer — the data behind a swap tray.
public struct SlotAlternatives: Sendable, Equatable {
    public let layerID: UUID
    public let role: GarmentRole
    public let label: String
    /// The item currently in the layer. Never present in `options`.
    public let currentItemID: UUID
    public let options: [AlternativeOption]

    public init(layerID: UUID, role: GarmentRole, label: String, currentItemID: UUID, options: [AlternativeOption]) {
        self.layerID = layerID
        self.role = role
        self.label = label
        self.currentItemID = currentItemID
        self.options = options
    }
}

/// One strong, complete look with everything needed to show and edit it.
public struct StyledRecommendation: Sendable, Equatable {
    /// The look as a dependency graph, with detected dependencies attached.
    public let outfit: Outfit
    /// The chosen items in wearing order.
    public let items: [ClosetItem]
    /// The structured explanation. Not a string.
    public let score: OutfitScore
    public let reason: RecommendationReason
    public let caveats: [PracticalNote]
    /// Roles the look could still use. Never blocking here — a blocking gap
    /// comes back as `.needs` instead.
    public let gaps: [WardrobeGap]
    /// Ranked replacements per filled layer.
    public let alternatives: [SlotAlternatives]

    public var total: Double { score.total }

    public func alternatives(forLayerID layerID: UUID) -> SlotAlternatives? {
        alternatives.first { $0.layerID == layerID }
    }
}

/// What came back from asking for a look.
public enum RecommendationOutcome: Sendable, Equatable {
    case look(StyledRecommendation)
    /// The closet cannot make this look yet. The gaps say exactly what is
    /// missing, in order, rather than presenting a bad outfit or an empty state.
    case needs([WardrobeGap])

    public var look: StyledRecommendation? {
        if case .look(let recommendation) = self { return recommendation }
        return nil
    }
}

// MARK: - Engine

/// The scored, deterministic complete-outfit engine.
///
/// It works over the outfit's slot plan rather than a top/bottom/shoes list,
/// scores whole combinations rather than pieces in isolation, and emits its
/// reasoning as structured factors. Given the same closet, request, and
/// profile it returns the identical answer every time; ties break on an
/// explicit, explainable rule.
public struct StyleRecommendationEngine: Sendable {
    /// How many candidates per slot enter combination search.
    public let shortlistSize: Int
    /// A ceiling on combinations examined, so an interactive call stays cheap.
    public let combinationBudget: Int
    public let detector: OutfitDependencyDetector

    public init(
        shortlistSize: Int = 4,
        combinationBudget: Int = 4_000,
        detector: OutfitDependencyDetector = OutfitDependencyDetector()
    ) {
        self.shortlistSize = max(1, shortlistSize)
        self.combinationBudget = max(1, combinationBudget)
        self.detector = detector
    }

    // MARK: Entry point

    public func recommend(_ context: RecommendationContext) -> RecommendationOutcome {
        let (weights, overrideFactors) = context.weights()
        let wearable = context.closet.wearableToday()
        let order = Dictionary(
            context.closet.enumerated().map { ($0.element.id, $0.offset) },
            uniquingKeysWith: { first, _ in first }
        )
        let signals = context.learnedSignals()

        var bestAssembly: Assembly?
        var blockingGaps: [WardrobeGap] = []

        for plan in OutfitSlotPlan.plans(for: context) {
            switch assemble(plan: plan, wearable: wearable, order: order, signals: signals, weights: weights, context: context) {
            case .success(let assembly):
                if let current = bestAssembly {
                    bestAssembly = better(assembly, than: current, order: order) ? assembly : current
                } else {
                    bestAssembly = assembly
                }
            case .blocked(let gaps):
                // Keep the first plan's gaps: the separates plan is the one a
                // user with an empty closet is actually being asked to fill.
                if blockingGaps.isEmpty { blockingGaps = gaps }
            }
        }

        guard var assembly = bestAssembly else {
            return .needs(blockingGaps)
        }

        assembly.lookFactors.append(contentsOf: overrideFactors)
        return .look(finish(assembly, context: context, weights: weights, order: order, signals: signals))
    }

    // MARK: Assembly

    /// A candidate look: which item fills which planned slot, and every factor.
    struct Assembly {
        var plan: OutfitSlotPlan
        /// Filled slots in plan order.
        var filled: [(slot: OutfitSlotPlan.PlannedSlot, item: ClosetItem, role: GarmentRole, factors: [ScoreFactor])]
        var lookFactors: [ScoreFactor]
        var coveredByAnotherItem: [(slot: OutfitSlotPlan.PlannedSlot, itemID: UUID)]
        var openGaps: [WardrobeGap]

        var total: Double {
            filled.reduce(0) { $0 + $1.factors.reduce(0) { $0 + $1.contribution } }
                + lookFactors.reduce(0) { $0 + $1.contribution }
        }
    }

    private enum AssemblyResult {
        case success(Assembly)
        case blocked([WardrobeGap])
    }

    private func assemble(
        plan: OutfitSlotPlan,
        wearable: [ClosetItem],
        order: [UUID: Int],
        signals: [UUID: LearnedItemSignal],
        weights: RecommendationWeights,
        context: RecommendationContext
    ) -> AssemblyResult {
        // 1. Candidates per slot, pre-scored in isolation and shortlisted.
        var shortlists: [(slot: OutfitSlotPlan.PlannedSlot, candidates: [Candidate])] = []
        var blocking: [WardrobeGap] = []

        for slot in plan.slots {
            let candidates = shortlist(for: slot, wearable: wearable, order: order, signals: signals, weights: weights, context: context)
            if candidates.isEmpty, slot.isRequired {
                blocking.append(gap(for: slot, context: context, isBlocking: true))
            }
            shortlists.append((slot, candidates))
        }

        guard blocking.isEmpty else { return .blocked(blocking) }

        // 2. Search combinations over the required slots only. Optional slots
        //    are filled greedily against the chosen core, which keeps an
        //    interactive call cheap without changing which core look wins.
        let requiredSlots = shortlists.filter { $0.slot.isRequired }
        let cores = combinations(of: trimmed(requiredSlots))

        var best: (core: [(OutfitSlotPlan.PlannedSlot, Candidate)], factors: [ScoreFactor], total: Double)?

        for core in cores {
            let items = core.map(\.1.item)
            let lookFactors = self.lookFactors(for: items, weights: weights, context: context)
            let total = core.reduce(0) { $0 + $1.1.total } + lookFactors.reduce(0) { $0 + $1.contribution }

            if let current = best {
                let left = total.comparableValue
                let right = current.total.comparableValue
                let wins = left > right || (left == right && tieBreakKey(items, order: order) < tieBreakKey(current.core.map(\.1.item), order: order))
                if wins { best = (core, lookFactors, total) }
            } else {
                best = (core, lookFactors, total)
            }
        }

        guard let chosen = best else {
            return .blocked(plan.requiredSlots.map { gap(for: $0, context: context, isBlocking: true) })
        }

        var assembly = Assembly(
            plan: plan,
            filled: chosen.core.map { ($0.0, $0.1.item, $0.1.role, $0.1.factors) },
            lookFactors: chosen.factors,
            coveredByAnotherItem: [],
            openGaps: []
        )

        // 3. Optional slots: covered by something already chosen, filled by the
        //    best remaining candidate, or reported as a non-blocking gap.
        var usedIDs = Set(assembly.filled.map(\.item.id))

        for entry in shortlists where !entry.slot.isRequired {
            let accepted = Set(entry.slot.roles)

            if let existing = assembly.filled.first(where: { $0.item.canPlayAny(of: accepted) }) {
                assembly.coveredByAnotherItem.append((entry.slot, existing.item.id))
                assembly.lookFactors.append(
                    .supports(
                        .multiRole,
                        weights.multiRole,
                        evidence: .rule("\(existing.item.name) can also be your \(entry.slot.label)"),
                        detail: "\(existing.item.name) doubles as \(entry.slot.label), so the look needs one piece fewer."
                    )
                )
                continue
            }

            let available = entry.candidates.filter { !usedIDs.contains($0.item.id) }
            guard let pick = available.first, pick.total > 0 else {
                assembly.openGaps.append(gap(for: entry.slot, context: context, isBlocking: false))
                continue
            }
            usedIDs.insert(pick.item.id)
            assembly.filled.append((entry.slot, pick.item, pick.role, pick.factors))
        }

        assembly.filled.sort { lhs, rhs in
            lhs.slot.slot == rhs.slot.slot
                ? (lhs.slot.orderWithinSlot == rhs.slot.orderWithinSlot ? lhs.slot.key < rhs.slot.key : lhs.slot.orderWithinSlot < rhs.slot.orderWithinSlot)
                : lhs.slot.slot < rhs.slot.slot
        }

        return .success(assembly)
    }

    /// One scored candidate for one slot.
    struct Candidate {
        let item: ClosetItem
        let role: GarmentRole
        let factors: [ScoreFactor]
        var total: Double { factors.reduce(0) { $0 + $1.contribution } }
    }

    private func shortlist(
        for slot: OutfitSlotPlan.PlannedSlot,
        wearable: [ClosetItem],
        order: [UUID: Int],
        signals: [UUID: LearnedItemSignal],
        weights: RecommendationWeights,
        context: RecommendationContext
    ) -> [Candidate] {
        let candidates: [Candidate] = wearable.compactMap { item in
            guard let role = RoleGroup.role(for: item, filling: slot.roles) else { return nil }
            // A hard constraint the user set is the one thing that removes an
            // item outright. Everything else is a weight, not a ban.
            guard !isExcludedByHardRule(item, context: context) else { return nil }
            return Candidate(
                item: item,
                role: role,
                factors: factors(for: item, role: role, slot: slot, weights: weights, signals: signals, context: context)
            )
        }

        return candidates
            .sorted { lhs, rhs in
                let left = lhs.total.comparableValue
                let right = rhs.total.comparableValue
                if left != right { return left > right }
                return tieBreakKey([lhs.item], order: order) < tieBreakKey([rhs.item], order: order)
            }
            .prefix(shortlistSize)
            .map { $0 }
    }

    /// Trims shortlists until the combination count fits the budget, always
    /// trimming the widest slot first so the trim itself is deterministic.
    private func trimmed(
        _ slots: [(slot: OutfitSlotPlan.PlannedSlot, candidates: [Candidate])]
    ) -> [(slot: OutfitSlotPlan.PlannedSlot, candidates: [Candidate])] {
        var working = slots
        func product() -> Int {
            working.reduce(1) { $0 * max(1, $1.candidates.count) }
        }
        while product() > combinationBudget {
            guard let widest = working.indices.max(by: { lhs, rhs in
                working[lhs].candidates.count == working[rhs].candidates.count
                    ? working[lhs].slot.key > working[rhs].slot.key
                    : working[lhs].candidates.count < working[rhs].candidates.count
            }), working[widest].candidates.count > 1 else { break }
            working[widest].candidates.removeLast()
        }
        return working
    }

    private func combinations(
        of slots: [(slot: OutfitSlotPlan.PlannedSlot, candidates: [Candidate])]
    ) -> [[(OutfitSlotPlan.PlannedSlot, Candidate)]] {
        var results: [[(OutfitSlotPlan.PlannedSlot, Candidate)]] = [[]]
        for entry in slots {
            var next: [[(OutfitSlotPlan.PlannedSlot, Candidate)]] = []
            for partial in results {
                let used = Set(partial.map(\.1.item.id))
                for candidate in entry.candidates where !used.contains(candidate.item.id) {
                    next.append(partial + [(entry.slot, candidate)])
                }
            }
            // A slot every candidate is already wearing elsewhere leaves the
            // combination unfillable; drop it rather than repeating a piece.
            if next.isEmpty { return [] }
            results = next
        }
        return results
    }

    private func better(_ lhs: Assembly, than rhs: Assembly, order: [UUID: Int]) -> Bool {
        let left = lhs.total.comparableValue
        let right = rhs.total.comparableValue
        if left != right { return left > right }
        let leftKey = tieBreakKey(lhs.filled.map(\.item), order: order)
        let rightKey = tieBreakKey(rhs.filled.map(\.item), order: order)
        if leftKey != rightKey { return leftKey < rightKey }
        return lhs.plan.shape < rhs.plan.shape
    }

    /// The published tie-break: closet order first, then name, then identifier.
    ///
    /// Closet order is what the user actually sees, so "the first one you
    /// added" is an explanation a person can accept. Nothing here depends on
    /// dictionary or set iteration order.
    private func tieBreakKey(_ items: [ClosetItem], order: [UUID: Int]) -> String {
        items
            .map { item in
                let index = order[item.id] ?? Int.max
                return String(format: "%08d|%@|%@", index, item.name, item.id.uuidString)
            }
            .sorted()
            .joined(separator: "#")
    }
}
