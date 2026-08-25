import Foundation

// MARK: - What the follow-up is talking about

/// A compact description of the look currently on screen.
///
/// A follow-up request only means something relative to an existing outfit:
/// "make it warmer" is a change to *this*, and "keep the pants but" names a
/// piece that must survive the edit. Passing the whole `Outfit` in would drag
/// persistence and representation concerns into the language layer, so this
/// carries only what is needed to resolve a reference.
public struct LookContext: Sendable, Equatable, Hashable, Codable {

    /// One worn piece, as the language layer needs to see it.
    public struct WornPiece: Sendable, Equatable, Hashable, Codable, Identifiable {
        public let id: UUID
        /// The closet item actually worn in this slot.
        public let itemID: UUID
        public let slot: OutfitLayerSlot
        /// The role this item is playing *in this look* — an item with several
        /// possible roles is only playing one of them here.
        public let role: GarmentRole
        /// What the user calls it. Their wording, not a derived tag.
        public let displayName: String

        public init(
            id: UUID = UUID(),
            itemID: UUID,
            slot: OutfitLayerSlot,
            role: GarmentRole,
            displayName: String
        ) {
            self.id = id
            self.itemID = itemID
            self.slot = slot
            self.role = role
            self.displayName = displayName
        }
    }

    public let outfitID: UUID
    public let worn: [WornPiece]
    /// The request that produced this look, so a follow-up can inherit its
    /// constraints instead of starting from nothing.
    public let originatingUnderstanding: StyleUnderstanding?

    public init(
        outfitID: UUID,
        worn: [WornPiece],
        originatingUnderstanding: StyleUnderstanding? = nil
    ) {
        self.outfitID = outfitID
        self.worn = worn
        self.originatingUnderstanding = originatingUnderstanding
    }

    // MARK: Resolving references

    public func piece(in slot: OutfitLayerSlot) -> WornPiece? {
        worn.first { $0.slot == slot }
    }

    public func piece(playing role: GarmentRole) -> WornPiece? {
        worn.first { $0.role == role }
    }

    public var filledSlots: Set<OutfitLayerSlot> {
        Set(worn.map(\.slot))
    }
}

// MARK: - What the user wants changed

/// The kind of edit a follow-up is asking for.
///
/// These are deliberately distinct: a `.adjust` re-scores the whole look along
/// an axis, while a `.replace` changes exactly one slot and must leave the rest
/// alone. Collapsing them would lose the difference between "make it warmer"
/// and "different shoes".
public enum FollowUpIntent: Sendable, Equatable, Hashable, Codable {

    /// Shift the whole look along an axis — warmer, less basic, more covered.
    case adjust(axis: AdjustmentAxis, direction: AdjustmentDirection)

    /// Swap one slot, holding everything else steady.
    case replace(slot: OutfitLayerSlot)

    /// Keep a named piece fixed while other things may change.
    /// "keep the pants but make it warmer" is a `.pin` plus an `.adjust`.
    case pin(slot: OutfitLayerSlot)

    /// Remove a piece entirely — "lose the jacket".
    case remove(slot: OutfitLayerSlot)

    /// Inspect rather than change: "what fails if I sit?", "why this bra?".
    case interrogate(question: InterrogationKind)

    /// View the same look differently: "show me with the jacket off".
    case reframe(scenario: String)

    /// Understood as a follow-up, but not confidently enough to act.
    case unclear
}

public enum AdjustmentAxis: String, Sendable, CaseIterable, Codable, Hashable {
    case warmth
    case formality
    case coverage
    case comfort
    case support
    case boldness
    case effort
    case movement

    public var displayName: String {
        switch self {
        case .warmth: "warmth"
        case .formality: "formality"
        case .coverage: "coverage"
        case .comfort: "comfort"
        case .support: "support"
        case .boldness: "how bold it is"
        case .effort: "effort"
        case .movement: "freedom to move"
        }
    }
}

public enum AdjustmentDirection: String, Sendable, CaseIterable, Codable, Hashable {
    case more
    case less

    public var displayName: String {
        switch self {
        case .more: "more"
        case .less: "less"
        }
    }
}

public enum InterrogationKind: String, Sendable, CaseIterable, Codable, Hashable {
    /// "what fails if I sit?" — run the failure pre-mortem.
    case failureModes
    /// "why this?" — explain the reasoning behind a choice.
    case reasoning
    /// "what bra?" — surface the foundation dependency.
    case dependencies
    /// "will I be warm enough?" — check against the day.
    case weatherFit

    public var displayName: String {
        switch self {
        case .failureModes: "what might not work"
        case .reasoning: "why this was chosen"
        case .dependencies: "what it needs underneath"
        case .weatherFit: "whether it suits the day"
        }
    }
}

// MARK: - The reading

/// A follow-up request, read against the look it refers to.
///
/// Like `StyleUnderstanding`, this preserves the user's exact words and records
/// which parser produced the reading. Any constraints it adds are session-scoped
/// and inherit that scoping from the originating request — a follow-up can no
/// more create a permanent preference than an opening request can.
public struct FollowUpUnderstanding: Sendable, Equatable, Hashable, Codable {

    /// Exactly what the user typed. Verbatim, untrimmed.
    public let originalText: String

    /// The look this was read against.
    public let outfitID: UUID

    public let intent: FollowUpIntent

    /// Slots the user asked to hold steady. The engine must not change these.
    public let pinnedSlots: Set<OutfitLayerSlot>

    /// Any new constraints this request introduces, on top of the originating
    /// request's. Session-scoped and individually editable, as always.
    public private(set) var addedConstraints: [ExtractedConstraint]

    /// Readings the parser was not sure about, surfaced rather than guessed.
    public let ambiguities: [ConstraintAmbiguity]

    /// Which parser produced this. Recorded, never assumed.
    public private(set) var source: IntelligenceSource

    public let interpretedAt: Date

    public init(
        originalText: String,
        outfitID: UUID,
        intent: FollowUpIntent,
        pinnedSlots: Set<OutfitLayerSlot> = [],
        addedConstraints: [ExtractedConstraint] = [],
        ambiguities: [ConstraintAmbiguity] = [],
        source: IntelligenceSource,
        interpretedAt: Date = Date()
    ) {
        self.originalText = originalText
        self.outfitID = outfitID
        self.intent = intent
        self.pinnedSlots = pinnedSlots
        self.addedConstraints = addedConstraints
        self.ambiguities = ambiguities
        self.source = source
        self.interpretedAt = interpretedAt
    }

    // MARK: Reading

    /// True when the reading is too uncertain to act on without asking.
    public var needsClarification: Bool {
        if case .unclear = intent { return true }
        return false
    }

    /// A follow-up that only inspects the look never mutates it.
    public var isReadOnly: Bool {
        switch intent {
        case .interrogate, .reframe: true
        case .adjust, .replace, .pin, .remove, .unclear: false
        }
    }

    /// The slot this request acts on, when it names exactly one.
    public var targetedSlot: OutfitLayerSlot? {
        switch intent {
        case .replace(let slot), .pin(let slot), .remove(let slot): slot
        case .adjust, .interrogate, .reframe, .unclear: nil
        }
    }

    public var unreviewedConstraints: [ExtractedConstraint] {
        addedConstraints.filter { !$0.isUserConfirmed }
    }

    // MARK: Editing

    public func replacing(_ constraint: ExtractedConstraint) -> FollowUpUnderstanding {
        var copy = self
        if let index = copy.addedConstraints.firstIndex(where: { $0.id == constraint.id }) {
            copy.addedConstraints[index] = constraint
        }
        return copy
    }

    /// Rebrands the reading as having come from the fallback path, preserving
    /// *why*. Used by `ComposedStyleIntelligence`, and the reason `source` is
    /// `private(set)` rather than a `let`.
    func recordingFallback(after error: any Error) -> FollowUpUnderstanding {
        var copy = self
        copy.source = .fallback(after: error)
        return copy
    }
}
