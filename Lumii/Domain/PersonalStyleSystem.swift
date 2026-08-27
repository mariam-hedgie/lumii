import Foundation

// MARK: - Style directions

/// How much a style direction is in play.
public enum StyleDirectionPriority: String, Sendable, CaseIterable, Codable, Hashable, Comparable {
    /// Not today, but still part of who the user is.
    case notToday
    /// For particular occasions.
    case occasional
    /// In the mix.
    case available
    /// Where the user is heading, worth nudging towards.
    case growingInto
    /// The default reading of the user.
    case primary

    private var rank: Int {
        switch self {
        case .notToday: 0
        case .occasional: 1
        case .available: 2
        case .growingInto: 3
        case .primary: 4
        }
    }

    public static func < (lhs: StyleDirectionPriority, rhs: StyleDirectionPriority) -> Bool {
        lhs.rank < rhs.rank
    }

    public var displayName: String {
        switch self {
        case .notToday: "not today"
        case .growingInto: "growing into"
        default: rawValue
        }
    }
}

/// One of several simultaneous aesthetics the user actually holds.
///
/// The plural is the point. Lumii models a *mix* with relative priority rather
/// than assigning one permanent label, because nobody dresses as one adjective.
public struct StyleDirection: Identifiable, Sendable, Equatable, Codable, Hashable {
    public let id: UUID
    /// The user's name for it: "casual Y2K", "old money for work".
    public var name: String
    /// The user's own description. Preserved verbatim.
    public var description: UserWording
    public var priority: StyleDirectionPriority
    /// Occasion modes where this direction leads. Empty means "anywhere".
    public var applicableOccasionIDs: Set<UUID>
    /// Temporarily set aside without deleting it.
    public var isPaused: Bool
    /// Marked as something being tried rather than settled.
    public var isExperimental: Bool

    public init(
        id: UUID = UUID(),
        name: String,
        description: String = "",
        priority: StyleDirectionPriority = .available,
        applicableOccasionIDs: Set<UUID> = [],
        isPaused: Bool = false,
        isExperimental: Bool = false
    ) {
        self.id = id
        self.name = name
        self.description = UserWording(description)
        self.priority = priority
        self.applicableOccasionIDs = applicableOccasionIDs
        self.isPaused = isPaused
        self.isExperimental = isExperimental
    }

    public func applies(to occasionID: UUID?) -> Bool {
        guard !applicableOccasionIDs.isEmpty else { return true }
        guard let occasionID else { return false }
        return applicableOccasionIDs.contains(occasionID)
    }
}

/// Where the user is now, where they are heading, and what should stay occasional.
///
/// Shopping and suggestions should favour bridges between stages rather than
/// jumping the user straight to the endpoint.
public struct StyleArc: Sendable, Equatable, Codable, Hashable {
    /// Directions that describe the user today.
    public var now: [UUID]
    /// Directions the user is deliberately moving towards.
    public var growingInto: [UUID]
    /// Directions that should stay a small part of the wardrobe.
    public var occasionalOnly: [UUID]
    /// The user's own words about where they are heading.
    public var note: UserWording?

    public init(
        now: [UUID] = [],
        growingInto: [UUID] = [],
        occasionalOnly: [UUID] = [],
        note: UserWording? = nil
    ) {
        self.now = now
        self.growingInto = growingInto
        self.occasionalOnly = occasionalOnly
        self.note = note
    }
}

// MARK: - Fit rules

/// How the user feels about a silhouette or fit.
///
/// The four-way split is deliberate. "Usually avoid" and "only with a solution"
/// are very different instructions, and collapsing them into a single blocklist
/// is how a styling tool starts refusing perfectly good outfits.
public enum FitRuleStance: Sendable, Equatable, Codable, Hashable {
    case love
    case usuallyAvoid
    /// Works, but only when something specific is done about it.
    case onlyWithSolution(String)
    case openToExperiment

    public var isBlocking: Bool {
        switch self {
        case .usuallyAvoid: true
        case .love, .onlyWithSolution, .openToExperiment: false
        }
    }

    public var displayName: String {
        switch self {
        case .love: "love"
        case .usuallyAvoid: "usually avoid"
        case .onlyWithSolution: "only with a solution"
        case .openToExperiment: "open to experiment"
        }
    }
}

/// What a fit rule is about.
public enum FitSubject: String, Sendable, CaseIterable, Codable, Hashable {
    case rise
    case inseam
    case waistPlacement
    case topLength
    case neckline
    case volume
    case structure
    case braCompatibility
    case support
    case coverage
    case garmentBehaviour
    case fabricFeel

    /// Every one of these is a property of a **garment**, and the wording keeps
    /// it that way. "inseam" is how long the leg of a trouser is, not a
    /// measurement of anybody; "support" is what a garment provides, not a
    /// judgement about a body. A fit rule is an opinion somebody holds about
    /// clothes.
    public var displayName: String {
        switch self {
        case .rise: "rise"
        case .inseam: "leg length"
        case .waistPlacement: "where the waist sits"
        case .topLength: "how long a top is"
        case .neckline: "neckline"
        case .volume: "volume"
        case .structure: "structure"
        case .braCompatibility: "what it needs underneath"
        case .support: "support"
        case .coverage: "coverage"
        case .garmentBehaviour: "how it behaves"
        case .fabricFeel: "how the fabric feels"
        }
    }
}

/// One editable rule about shape and fit.
public struct FitRule: Identifiable, Sendable, Equatable, Codable, Hashable {
    public let id: UUID
    public var subject: FitSubject
    /// The user's own wording: "loose high crewnecks", "low-rise straight".
    public var wording: UserWording
    public var stance: FitRuleStance
    /// The categories it applies to. Empty means all of them.
    public var appliesTo: Set<ClosetCategory>
    /// A hard constraint ("must accommodate my bra") outranks a current mood.
    public var isHardConstraint: Bool
    public var isPaused: Bool

    public init(
        id: UUID = UUID(),
        subject: FitSubject,
        wording: String,
        stance: FitRuleStance,
        appliesTo: Set<ClosetCategory> = [],
        isHardConstraint: Bool = false,
        isPaused: Bool = false
    ) {
        self.id = id
        self.subject = subject
        self.wording = UserWording(wording)
        self.stance = stance
        self.appliesTo = appliesTo
        self.isHardConstraint = isHardConstraint
        self.isPaused = isPaused
    }

    public func applies(to category: ClosetCategory) -> Bool {
        appliesTo.isEmpty || appliesTo.contains(category)
    }
}

// MARK: - Palette

/// A colour the user named, and what it means to them.
public struct PaletteEntry: Identifiable, Sendable, Equatable, Codable, Hashable {
    public let id: UUID
    public var color: GarmentColor
    /// "soft", "sharp", "sexy", "calm" — the user's association, not a season.
    public var moodLabels: [String]

    public init(id: UUID = UUID(), color: GarmentColor, moodLabels: [String] = []) {
        self.id = id
        self.color = color
        self.moodLabels = moodLabels
    }
}

public enum MetalPreference: String, Sendable, CaseIterable, Codable, Hashable {
    case gold
    case silver
    case mixed
    case noPreference
}

/// Colour as pinned preferences with moods, never a rigid seasonal verdict.
public struct StylePalette: Sendable, Equatable, Codable, Hashable {
    public var core: [PaletteEntry]
    public var accents: [PaletteEntry]
    public var metalPreference: MetalPreference
    /// The user's own exceptions to their own palette.
    public var exceptions: [UserWording]

    public init(
        core: [PaletteEntry] = [],
        accents: [PaletteEntry] = [],
        metalPreference: MetalPreference = .noPreference,
        exceptions: [UserWording] = []
    ) {
        self.core = core
        self.accents = accents
        self.metalPreference = metalPreference
        self.exceptions = exceptions
    }

    public var allColors: [GarmentColor] { (core + accents).map(\.color) }
}

// MARK: - Occasion modes and formulas

/// One step of a repeatable outfit recipe.
public struct FormulaStep: Identifiable, Sendable, Equatable, Codable, Hashable {
    public let id: UUID
    public var role: GarmentRole
    /// "fitted base", "intentional bottom", "one light third piece".
    public var description: String
    public var isOptional: Bool

    public init(id: UUID = UUID(), role: GarmentRole, description: String, isOptional: Bool = false) {
        self.id = id
        self.role = role
        self.description = description
        self.isOptional = isOptional
    }
}

/// A saved, editable recipe: "lace cami + low-rise bootcut + cream cardigan".
public struct OutfitFormula: Identifiable, Sendable, Equatable, Codable, Hashable {
    public let id: UUID
    public var name: String
    public var steps: [FormulaStep]
    /// The user's own note about when this one works.
    public var note: UserWording?
    /// The fastest thing to fall back to when there is no time.
    public var isDefaultFallback: Bool

    public init(
        id: UUID = UUID(),
        name: String,
        steps: [FormulaStep],
        note: UserWording? = nil,
        isDefaultFallback: Bool = false
    ) {
        self.id = id
        self.name = name
        self.steps = steps
        self.note = note
        self.isDefaultFallback = isDefaultFallback
    }

    /// The formula turned into an empty outfit skeleton, ready to fill.
    public func outfitSkeleton() -> Outfit {
        let layers = steps.enumerated().map { index, step in
            OutfitLayer(
                slot: step.role.slot,
                role: step.role,
                isRequired: !step.isOptional,
                orderWithinSlot: index,
                note: step.description
            )
        }
        return Outfit(layers: layers, status: .draft)
    }
}

/// A named context with its own formulas: campus, date night, internship.
public struct OccasionMode: Identifiable, Sendable, Equatable, Codable, Hashable {
    public let id: UUID
    public var name: String
    public var formulas: [OutfitFormula]
    /// Formality the occasion actually expects, when the user has said.
    public var expectedFormality: FormalityLevel?
    public var note: UserWording?

    public init(
        id: UUID = UUID(),
        name: String,
        formulas: [OutfitFormula] = [],
        expectedFormality: FormalityLevel? = nil,
        note: UserWording? = nil
    ) {
        self.id = id
        self.name = name
        self.formulas = formulas
        self.expectedFormality = expectedFormality
        self.note = note
    }
}

// MARK: - The system

/// The user's living style system: a set of controls, not an assigned identity.
///
/// Everything here is editable, pausable, and overridable for one session. The
/// session-override reads all take a date, so an expired override cannot shape
/// a recommendation just because nothing pruned it.
public struct PersonalStyleSystem: Sendable, Equatable, Codable, Hashable {
    public var directions: [StyleDirection]
    public var arc: StyleArc
    public var fitRules: [FitRule]
    public var palette: StylePalette
    public var occasionModes: [OccasionMode]
    /// Formulas that are not tied to one occasion.
    public var formulas: [OutfitFormula]
    /// Preferences the user explicitly chose to keep. Nothing lands here
    /// without a `UserConfirmation`.
    public private(set) var promotedPreferences: [PromotedPreference]

    public init(
        directions: [StyleDirection] = [],
        arc: StyleArc = StyleArc(),
        fitRules: [FitRule] = [],
        palette: StylePalette = StylePalette(),
        occasionModes: [OccasionMode] = [],
        formulas: [OutfitFormula] = [],
        promotedPreferences: [PromotedPreference] = []
    ) {
        self.directions = directions
        self.arc = arc
        self.fitRules = fitRules
        self.palette = palette
        self.occasionModes = occasionModes
        self.formulas = formulas
        self.promotedPreferences = promotedPreferences
    }

    // MARK: Reading, with session overrides applied

    /// Directions in play right now, strongest first.
    ///
    /// Paused directions, `notToday` directions, and directions a live session
    /// override has suspended are all left out — and an override that has
    /// expired stops applying on its own.
    public func activeDirections(
        at date: Date,
        occasionID: UUID? = nil,
        session: SessionContext = SessionContext()
    ) -> [StyleDirection] {
        directions
            .filter { direction in
                guard !direction.isPaused, direction.priority > .notToday else { return false }
                guard direction.applies(to: occasionID) else { return false }
                return !session.isSuspended(.styleDirection(direction.id), at: date)
            }
            .sorted { lhs, rhs in
                lhs.priority == rhs.priority ? lhs.name < rhs.name : lhs.priority > rhs.priority
            }
    }

    /// Fit rules in force right now for a category.
    public func activeFitRules(
        for category: ClosetCategory,
        at date: Date,
        session: SessionContext = SessionContext()
    ) -> [FitRule] {
        fitRules.filter { rule in
            guard !rule.isPaused, rule.applies(to: category) else { return false }
            // A hard constraint is not something a mood override sets aside.
            if rule.isHardConstraint { return true }
            return !session.isSuspended(.fitRule(rule.id), at: date)
        }
    }

    /// Rules that would rule an item out, and rules that ask for a solution
    /// first — kept apart so the second never gets treated as the first.
    public func blockingAndSolvableRules(
        for category: ClosetCategory,
        at date: Date,
        session: SessionContext = SessionContext()
    ) -> (blocking: [FitRule], needingSolution: [FitRule]) {
        let active = activeFitRules(for: category, at: date, session: session)
        return (
            active.filter { $0.stance.isBlocking },
            active.filter { if case .onlyWithSolution = $0.stance { true } else { false } }
        )
    }

    public var defaultFormula: OutfitFormula? {
        formulas.first(where: \.isDefaultFallback) ?? formulas.first
    }

    public func occasionMode(named name: String) -> OccasionMode? {
        occasionModes.first { $0.name.caseInsensitiveCompare(name) == .orderedSame }
    }

    /// Plain-language sentence naming which parts of the system drove a look.
    public func explanation(for directionIDs: [UUID]) -> String {
        let names = directionIDs.compactMap { id in directions.first { $0.id == id }?.name }
        guard !names.isEmpty else { return "this follows your saved formula." }
        if names.count == 1 { return "this leans on your \(names[0]) direction." }
        return "this mixes your \(names.dropLast().joined(separator: ", ")) and \(names[names.count - 1]) directions."
    }

    // MARK: Editing

    /// Keeps a session override as a lasting preference.
    ///
    /// The `UserConfirmation` is not decoration: without one there is no way to
    /// construct a `PromotedPreference` at all, so nothing that merely observes
    /// the user can add to this list.
    public mutating func adopt(
        _ override: SessionOverride,
        as scope: PreferenceScope,
        confirmedBy confirmation: UserConfirmation
    ) {
        promotedPreferences.append(override.promotion(to: scope, confirmedBy: confirmation))
    }

    public mutating func removePromotedPreference(id preferenceID: UUID) {
        promotedPreferences.removeAll { $0.id == preferenceID }
    }

    public mutating func pauseDirection(id directionID: UUID, _ paused: Bool = true) {
        guard let index = directions.firstIndex(where: { $0.id == directionID }) else { return }
        directions[index].isPaused = paused
    }

    public mutating func setPriority(_ priority: StyleDirectionPriority, forDirectionID directionID: UUID) {
        guard let index = directions.firstIndex(where: { $0.id == directionID }) else { return }
        directions[index].priority = priority
    }
}
