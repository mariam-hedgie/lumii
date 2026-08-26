import Foundation

// MARK: - Role groups

/// The roles that can fill each job in a look.
///
/// Kept here rather than on `GarmentRole` because these groupings are a
/// *recommendation* decision — which roles the engine will consider
/// interchangeable for a slot — not a fact about the vocabulary.
public enum RoleGroup {
    public static let upperBody: [GarmentRole] = [.bodysuit, .cami, .shirt, .sweater, .tee]
    public static let lowerBody: [GarmentRole] = [.jeans, .shorts, .skirt, .skirtSubstitute, .trousers]
    public static let onePiece: [GarmentRole] = [.dress, .jumpsuit]
    public static let warmLayer: [GarmentRole] = [.midLayer, .outerLayer, .overshirt, .rainLayer, .thermal]
    public static let shoes: [GarmentRole] = [.shoes]
    public static let footLayer: [GarmentRole] = [.hosiery, .socks]
    /// Ordered so a real bra is preferred, but the domain's own bra
    /// solutions can stand in — which is how one bodysuit ends up doing two
    /// jobs in a look instead of asking for a second piece.
    public static let foundation: [GarmentRole] = [.bra, .convertibleBra, .bralette, .stickOnBra, .bodysuit, .slip]
    public static let accessory: [GarmentRole] = [.bag, .belt, .glasses, .hairAccessory, .hat, .jewelry, .scarf]
    public static let practical: [GarmentRole] = [.fashionTape, .practicalExtra, .spareLayer, .stainStrategy, .umbrella]

    /// The role an item is actually playing when it fills a slot, chosen
    /// deterministically from the slot's accepted roles.
    static func role(for item: ClosetItem, filling roles: [GarmentRole]) -> GarmentRole? {
        roles.first { item.roles.contains($0) }
    }
}

// MARK: - Slot plan

/// The shape of a look before anything fills it.
///
/// The engine works over this rather than a hardcoded top/bottom/shoes list, so
/// a one-piece look, a formula from the user's own occasion mode, and a fast
/// clothes-and-shoes answer are all the same code path with a different plan.
public struct OutfitSlotPlan: Sendable, Equatable {
    public struct PlannedSlot: Identifiable, Sendable, Equatable {
        public let id: UUID
        /// Stable key, used for identity and for tie-breaking. Never shown.
        public let key: String
        public let slot: OutfitLayerSlot
        /// Any of these fills it, in preference order.
        public let roles: [GarmentRole]
        public let isRequired: Bool
        public let orderWithinSlot: Int
        /// The job in the user's language: "fitted base", "the layer".
        public let label: String

        init(
            key: String,
            slot: OutfitLayerSlot,
            roles: [GarmentRole],
            isRequired: Bool,
            orderWithinSlot: Int,
            label: String
        ) {
            self.id = StableID.make("slot", key, slot.rawValue, String(orderWithinSlot))
            self.key = key
            self.slot = slot
            self.roles = roles
            self.isRequired = isRequired
            self.orderWithinSlot = orderWithinSlot
            self.label = label
        }
    }

    /// "separates" or "one-piece" — named so an explanation can say which.
    public let shape: String
    public let slots: [PlannedSlot]

    public init(shape: String, slots: [PlannedSlot]) {
        self.shape = shape
        self.slots = slots
    }

    public var requiredSlots: [PlannedSlot] { slots.filter(\.isRequired) }

    // MARK: Builders

    /// The narrow plan implied by `OutfitRequirements` alone.
    ///
    /// This is what the deterministic fallback path uses: exactly the roles the
    /// machine-checkable requirements ask for, nothing opportunistic.
    public static func minimal(for requirements: OutfitRequirements) -> OutfitSlotPlan {
        var slots: [PlannedSlot] = [
            PlannedSlot(key: "main.upper", slot: .mainGarment, roles: RoleGroup.upperBody, isRequired: true, orderWithinSlot: 0, label: "the base"),
            PlannedSlot(key: "main.lower", slot: .mainGarment, roles: RoleGroup.lowerBody, isRequired: true, orderWithinSlot: 1, label: "the bottom")
        ]
        if requirements.needsWarmLayer {
            slots.append(PlannedSlot(key: "layer.warm", slot: .functionalLayer, roles: RoleGroup.warmLayer, isRequired: true, orderWithinSlot: 0, label: "the layer"))
        }
        if requirements.requiresShoes {
            slots.append(PlannedSlot(key: "foot.shoes", slot: .footSystem, roles: RoleGroup.shoes, isRequired: true, orderWithinSlot: 1, label: "the shoes"))
        }
        return OutfitSlotPlan(shape: "separates", slots: slots)
    }

    /// The one-piece counterpart of `minimal`, for a closet that answers the
    /// day better with a dress than with a top and a bottom.
    public static func minimalOnePiece(for requirements: OutfitRequirements) -> OutfitSlotPlan {
        var slots: [PlannedSlot] = [
            PlannedSlot(key: "main.onepiece", slot: .mainGarment, roles: RoleGroup.onePiece, isRequired: true, orderWithinSlot: 0, label: "the one-piece")
        ]
        if requirements.needsWarmLayer {
            slots.append(PlannedSlot(key: "layer.warm", slot: .functionalLayer, roles: RoleGroup.warmLayer, isRequired: true, orderWithinSlot: 0, label: "the layer"))
        }
        if requirements.requiresShoes {
            slots.append(PlannedSlot(key: "foot.shoes", slot: .footSystem, roles: RoleGroup.shoes, isRequired: true, orderWithinSlot: 1, label: "the shoes"))
        }
        return OutfitSlotPlan(shape: "one-piece", slots: slots)
    }

    /// The plan for a full request: scope decides the depth, the request
    /// decides what is genuinely needed.
    static func plans(for context: RecommendationContext) -> [OutfitSlotPlan] {
        // A saved formula the user wrote for this occasion outranks anything
        // Lumii would assemble from first principles.
        if let formula = context.occasionFormula {
            return [plan(from: formula, context: context)]
        }
        return [
            enriched(.minimal(for: context.requirements), context: context),
            enriched(.minimalOnePiece(for: context.requirements), context: context)
        ]
    }

    private static func plan(from formula: OutfitFormula, context: RecommendationContext) -> OutfitSlotPlan {
        var counters: [OutfitLayerSlot: Int] = [:]
        let slots = formula.steps.enumerated().map { index, step -> PlannedSlot in
            let slot = step.role.slot
            let order = counters[slot, default: 0]
            counters[slot] = order + 1
            return PlannedSlot(
                key: "formula.\(index).\(step.role.rawValue)",
                slot: slot,
                roles: [step.role],
                isRequired: !step.isOptional,
                orderWithinSlot: order,
                label: step.description
            )
        }
        return enriched(OutfitSlotPlan(shape: "your \(formula.name) formula", slots: slots), context: context)
    }

    /// Adds the slots the getting-ready scope reaches that the core plan did
    /// not already cover. Every added slot is optional: Lumii does not refuse a
    /// look because the user has not catalogued a bra.
    private static func enriched(_ plan: OutfitSlotPlan, context: RecommendationContext) -> OutfitSlotPlan {
        let scope = context.scope
        var slots = plan.slots
        var keys = Set(slots.map(\.key))

        func add(_ slot: PlannedSlot) {
            guard !keys.contains(slot.key) else { return }
            keys.insert(slot.key)
            slots.append(slot)
        }

        if OutfitLayerSlot.foundation.isIncluded(in: scope) {
            add(PlannedSlot(key: "foundation.bra", slot: .foundation, roles: RoleGroup.foundation, isRequired: false, orderWithinSlot: 0, label: "the foundation"))
        }
        if OutfitLayerSlot.functionalLayer.isIncluded(in: scope), context.wantsRemovableLayer {
            add(PlannedSlot(key: "layer.warm", slot: .functionalLayer, roles: RoleGroup.warmLayer, isRequired: false, orderWithinSlot: 0, label: "the layer"))
        }
        if OutfitLayerSlot.footSystem.isIncluded(in: scope), context.wantsFootLayer {
            add(PlannedSlot(key: "foot.layer", slot: .footSystem, roles: RoleGroup.footLayer, isRequired: false, orderWithinSlot: 0, label: "socks"))
        }
        if OutfitLayerSlot.accessory.isIncluded(in: scope) {
            add(PlannedSlot(key: "accessory.one", slot: .accessory, roles: RoleGroup.accessory, isRequired: false, orderWithinSlot: 0, label: "one accessory"))
        }
        if OutfitLayerSlot.practicalExtra.isIncluded(in: scope) {
            add(PlannedSlot(key: "practical.one", slot: .practicalExtra, roles: RoleGroup.practical, isRequired: false, orderWithinSlot: 0, label: "what to bring"))
        }

        return OutfitSlotPlan(
            shape: plan.shape,
            slots: slots.sorted { lhs, rhs in
                lhs.slot == rhs.slot
                    ? (lhs.orderWithinSlot == rhs.orderWithinSlot ? lhs.key < rhs.key : lhs.orderWithinSlot < rhs.orderWithinSlot)
                    : lhs.slot < rhs.slot
            }
        )
    }
}

// MARK: - Weights

/// How much each kind of consideration is allowed to move a score.
///
/// The ordering is the product's first principle in numbers: reality before
/// aesthetics. Whether a look survives sitting, walking, and the temperature
/// outweighs whether it matches a saved palette, every time.
public struct RecommendationWeights: Sendable, Equatable {
    public var roleFit: Double = 1.0
    public var multiRole: Double = 0.75
    public var freshness: Double = 0.25
    public var warmth: Double = 3.0
    public var occasion: Double = 2.0
    public var movement: Double = 2.5
    public var comfort: Double = 2.5
    public var bodyState: Double = 2.5
    public var coverage: Double = 2.0
    public var fitRule: Double = 1.5
    public var styleDirection: Double = 1.5
    public var palette: Double = 1.0
    public var formula: Double = 1.25
    public var effort: Double = 1.0
    public var learnedFeedback: Double = 2.0
    public var coherence: Double = 1.5

    public init() {}

    public subscript(kind: ScoringFactorKind) -> Double {
        switch kind {
        case .roleFit: roleFit
        case .multiRole: multiRole
        case .freshness: freshness
        case .warmth: warmth
        case .occasion: occasion
        case .movement: movement
        case .comfort: comfort
        case .bodyState: bodyState
        case .coverage: coverage
        case .fitRule: fitRule
        case .styleDirection: styleDirection
        case .palette: palette
        case .formula: formula
        case .effort: effort
        case .learnedFeedback: learnedFeedback
        case .sessionOverride: 1.0
        case .coherence: coherence
        }
    }

    /// The multiplier a session override applies to whatever it is about.
    static func multiplier(for effect: OverrideEffect) -> Double {
        switch effect {
        case .emphasise: 1.75
        case .soften: 0.4
        case .suspend: 0.0
        case .experiment: 0.6
        }
    }
}

// MARK: - Context

/// Everything the engine is allowed to see.
///
/// Feedback enters only as `[LearnableFeedback]`. There is no initialiser that
/// accepts a raw `WearFeedback`, so feedback the user has not released cannot
/// reach a recommendation — not by convention, but because it does not compile.
public struct RecommendationContext: Sendable {
    public let closet: [ClosetItem]
    public let request: StyleRequest?
    public let requirements: OutfitRequirements
    public let profile: PersonalStyleSystem
    /// Outfits the user has worn before, used only to attach released feedback
    /// to the items it was actually about.
    public let wornHistory: [Outfit]
    public let now: Date

    /// Released feedback. Private, and only ever read through `learnedSignals`.
    private let releasedFeedback: [LearnableFeedback]

    public init(
        closet: [ClosetItem],
        request: StyleRequest? = nil,
        requirements: OutfitRequirements? = nil,
        profile: PersonalStyleSystem = PersonalStyleSystem(),
        feedback: [LearnableFeedback] = [],
        wornHistory: [Outfit] = [],
        now: Date = Date()
    ) {
        self.closet = closet
        self.request = request
        self.requirements = requirements ?? request?.requirements() ?? OutfitRequirements(needsWarmLayer: false, requiresShoes: true)
        self.profile = profile
        self.releasedFeedback = feedback
        self.wornHistory = wornHistory
        self.now = now
    }

    /// The convenience path. A `FeedbackLedger` hands over only what the user
    /// released; everything else in the ledger is history, not training signal.
    public init(
        closet: [ClosetItem],
        request: StyleRequest? = nil,
        requirements: OutfitRequirements? = nil,
        profile: PersonalStyleSystem = PersonalStyleSystem(),
        ledger: FeedbackLedger,
        wornHistory: [Outfit] = [],
        now: Date = Date()
    ) {
        self.init(
            closet: closet,
            request: request,
            requirements: requirements,
            profile: profile,
            feedback: ledger.learnable,
            wornHistory: wornHistory,
            now: now
        )
    }

    // MARK: Derived reads

    public var constraints: RequestConstraints { request?.constraints ?? RequestConstraints() }

    public var session: SessionContext { request?.sessionContext ?? SessionContext() }

    public var scope: GettingReadyScope { requirements.scope }

    public var warmthNeed: Attributed<WarmthNeed>? { constraints.warmthNeeds }

    public var timeWindow: TimeWindow? { request?.timeWindow }

    public var isLongDay: Bool { timeWindow?.isLongDay ?? false }

    /// Overrides that apply at this instant. Expired ones simply are not here.
    public var activeOverrides: [SessionOverride] {
        session.activeOverrides(at: now)
            .sorted { $0.createdAt == $1.createdAt ? $0.id.uuidString < $1.id.uuidString : $0.createdAt < $1.createdAt }
    }

    /// The user's own occasion mode for what they described, when one matches.
    public var occasionMode: OccasionMode? {
        let needles = [constraints.occasion?.value, constraints.activity?.value]
            .compactMap { $0?.lowercased() }
            .filter { !$0.isEmpty }
        guard !needles.isEmpty else { return nil }
        return profile.occasionModes.first { mode in
            let name = mode.name.lowercased()
            return needles.contains { $0 == name || $0.contains(name) || name.contains($0) }
        }
    }

    public var occasionFormula: OutfitFormula? {
        occasionMode?.formulas.first(where: \.isDefaultFallback) ?? occasionMode?.formulas.first
    }

    public var expectedFormality: FormalityLevel? { occasionMode?.expectedFormality }

    public var styleDirections: [StyleDirection] {
        profile.activeDirections(at: now, occasionID: occasionMode?.id, session: session)
    }

    /// A layer is wanted when the day was described as needing one, not because
    /// the scope happens to reach the layer slot.
    var wantsRemovableLayer: Bool {
        requirements.needsWarmLayer || warmthNeed?.value == .variableNeedsLayers
    }

    /// Socks or hosiery are wanted for a long day, or a day of real walking.
    var wantsFootLayer: Bool {
        isLongDay || constraints.allMovementDemands.contains { $0 == .walking || $0 == .standingLong }
    }

    /// The weights for this request, after any live override has adjusted them.
    /// Each adjustment is reported back so it can be shown as a factor.
    func weights() -> (weights: RecommendationWeights, applied: [ScoreFactor]) {
        var weights = RecommendationWeights()
        var applied: [ScoreFactor] = []

        for override in activeOverrides {
            let multiplier = RecommendationWeights.multiplier(for: override.effect)
            let wording = override.statement.originalText.trimmingCharacters(in: .whitespacesAndNewlines)
            let statement = wording.isEmpty ? override.effect.displayName : wording

            switch override.subject {
            case .warmthTolerance:
                weights.warmth *= multiplier
            case .coverage:
                weights.coverage *= multiplier
            case .palette:
                weights.palette *= multiplier
            case .effortScope:
                weights.effort *= multiplier
            case .bodyState:
                weights.bodyState *= multiplier
            case .styleDirection, .fitRule:
                // Handled where directions and rules are read, because
                // `activeDirections`/`activeFitRules` already respect a suspend.
                continue
            case .custom:
                // Lumii does not guess what an unmapped override means. It is
                // recorded so the user can see it was noticed, and weighs nothing.
                applied.append(
                    .undetermined(
                        .sessionOverride,
                        detail: "you said \u{201C}\(statement)\u{201D} for today. lumii kept it visible but could not turn it into a rule.",
                        because: "the override does not map to a factor lumii scores"
                    )
                )
                continue
            }

            applied.append(
                ScoreFactor(
                    kind: .sessionOverride,
                    direction: multiplier >= 1 ? .supports : .opposes,
                    contribution: 0,
                    evidence: .userConfirmed(statement),
                    detail: "just for today: \(override.effect.displayName) — \(statement)."
                )
            )
        }

        return (weights, applied)
    }
}

// MARK: - Evidence helpers

extension Attributed {
    /// The evidence this attribute provides, at its real strength.
    func evidence(_ description: String) -> FactorEvidence {
        isUserConfirmed ? .userConfirmed(description) : .derived(description, confidence)
    }
}

extension Optional {
    /// Evidence for an attribute that may not be there at all. A missing
    /// attribute is an honest unknown, never a default value.
    func evidence<T>(_ description: String, missing: String) -> FactorEvidence where Wrapped == Attributed<T> {
        switch self {
        case .some(let attributed): attributed.evidence(description)
        case .none: .unknown(missing)
        }
    }
}

// MARK: - Learned signals

/// What released feedback adds up to for one item.
///
/// Counts rather than a verdict, so the engine can weigh contradiction and the
/// UI can say "three days you released" instead of implying a score.
public struct LearnedItemSignal: Sendable, Equatable, Hashable {
    public let itemID: UUID
    public var positives: Int = 0
    public var negatives: Int = 0
    public var ranWarm: Int = 0
    public var ranCold: Int = 0
    public var mostRecent: Date

    public var net: Int { positives - negatives }
}

public extension RecommendationContext {
    /// Item-level signal, derived only from feedback the user released.
    ///
    /// `releasedFeedback` is `private` and only ever holds `LearnableFeedback`,
    /// whose sole initialiser fails unless the user granted permission. There
    /// is no other route from a `WearFeedback` into this function's output.
    func learnedSignals() -> [UUID: LearnedItemSignal] {
        guard !releasedFeedback.isEmpty, !wornHistory.isEmpty else { return [:] }

        let outfitsByID = Dictionary(wornHistory.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var signals: [UUID: LearnedItemSignal] = [:]

        let ordered = releasedFeedback.sorted { lhs, rhs in
            lhs.feedback.recordedAt == rhs.feedback.recordedAt
                ? lhs.id.uuidString < rhs.id.uuidString
                : lhs.feedback.recordedAt < rhs.feedback.recordedAt
        }

        for entry in ordered {
            let feedback = entry.feedback
            guard feedback.wasWorn, let outfit = outfitsByID[feedback.outfitID] else { continue }

            // When the user said which piece it was about, only that piece
            // learns from it. A single bad day is never a verdict on the look.
            let attributed = feedback.attributedToLayerIDs.compactMap { outfit.layer(id: $0)?.itemID }
            let targets = attributed.isEmpty ? outfit.itemIDs : attributed

            for itemID in targets {
                var signal = signals[itemID] ?? LearnedItemSignal(itemID: itemID, mostRecent: feedback.recordedAt)
                switch feedback.wentWell {
                case .some(true): signal.positives += 1
                case .some(false): signal.negatives += 1
                case .none: break
                }
                switch feedback.temperature {
                case .tooWarm, .slightlyWarm: signal.ranWarm += 1
                case .tooCold, .slightlyCold: signal.ranCold += 1
                case .right, .none: break
                }
                signal.mostRecent = max(signal.mostRecent, feedback.recordedAt)
                signals[itemID] = signal
            }
        }

        return signals
    }
}
