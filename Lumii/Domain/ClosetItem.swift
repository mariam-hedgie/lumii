import Foundation

/// A season the person has explicitly attached to a garment. This is never
/// inferred from colour, fabric, or a sample fixture.
public enum ConfirmedSeason: String, Sendable, CaseIterable, Codable, Hashable {
    case spring, summer, autumn, winter

    /// Lumii's interface language is lowercase, so a season names itself the way
    /// it is written on screen rather than being capitalised at the call site.
    public var displayName: String { rawValue }
}

/// The measurable properties of a garment, each one carrying where it came from.
///
/// Every field is optional and every present field is `Attributed`, so "Lumii
/// does not know the fabric" and "the label says 100% cotton" and "you told me
/// it is cotton" are three different, distinguishable states rather than one
/// undifferentiated string.
public struct GarmentAttributes: Sendable, Equatable, Codable, Hashable {
    /// Exact colours, dominant first where known.
    public var colors: [Attributed<GarmentColor>]
    public var fabric: Attributed<FabricDescription>?
    public var opacity: Attributed<Opacity>?
    public var stretch: Attributed<StretchLevel>?
    public var warmth: Attributed<WarmthLevel>?
    public var weight: Attributed<GarmentWeight>?
    public var formality: Attributed<FormalityLevel>?
    public var care: Attributed<CareInstructions>?
    /// How the garment is built at the neck. Nil means Lumii does not know, and
    /// nothing may be inferred from the absence.
    public var neckline: Attributed<Neckline>?
    /// How much of the back it leaves open. Nil means unknown.
    public var backExposure: Attributed<BackExposure>?
    /// How a shoe is built. Nil means unknown, or not a shoe.
    public var footConstruction: Attributed<FootConstruction>?

    public init(
        colors: [Attributed<GarmentColor>] = [],
        fabric: Attributed<FabricDescription>? = nil,
        opacity: Attributed<Opacity>? = nil,
        stretch: Attributed<StretchLevel>? = nil,
        warmth: Attributed<WarmthLevel>? = nil,
        weight: Attributed<GarmentWeight>? = nil,
        formality: Attributed<FormalityLevel>? = nil,
        care: Attributed<CareInstructions>? = nil,
        neckline: Attributed<Neckline>? = nil,
        backExposure: Attributed<BackExposure>? = nil,
        footConstruction: Attributed<FootConstruction>? = nil
    ) {
        self.colors = colors
        self.fabric = fabric
        self.opacity = opacity
        self.stretch = stretch
        self.warmth = warmth
        self.weight = weight
        self.formality = formality
        self.care = care
        self.neckline = neckline
        self.backExposure = backExposure
        self.footConstruction = footConstruction
    }

    /// Attributes still waiting on the user, so a review card can ask about the
    /// few that matter instead of every field.
    public var attributesAwaitingConfirmation: [String] {
        var pending: [String] = []
        if let opacity, !opacity.isUserConfirmed { pending.append("opacity") }
        if let stretch, !stretch.isUserConfirmed { pending.append("stretch") }
        if let warmth, !warmth.isUserConfirmed { pending.append("warmth") }
        if let weight, !weight.isUserConfirmed { pending.append("weight") }
        if let formality, !formality.isUserConfirmed { pending.append("formality") }
        if let fabric, !fabric.isUserConfirmed { pending.append("fabric") }
        if colors.contains(where: { !$0.isUserConfirmed }) { pending.append("colour") }
        if let neckline, !neckline.isUserConfirmed { pending.append("neckline") }
        if let backExposure, !backExposure.isUserConfirmed { pending.append("back") }
        if let footConstruction, !footConstruction.isUserConfirmed { pending.append("shoe construction") }
        return pending
    }

    /// Inferences that arrived after the user had already answered, held for
    /// review rather than applied.
    public var hasProposalsHeldForReview: Bool {
        [opacity?.pendingProposal != nil,
         stretch?.pendingProposal != nil,
         warmth?.pendingProposal != nil,
         weight?.pendingProposal != nil,
         formality?.pendingProposal != nil,
         fabric?.pendingProposal != nil,
         care?.pendingProposal != nil,
         neckline?.pendingProposal != nil,
         backExposure?.pendingProposal != nil,
         footConstruction?.pendingProposal != nil,
         colors.contains { $0.pendingProposal != nil }]
            .contains(true)
    }
}

/// One physical thing the user owns.
///
/// The important structural claim here is `roles`: a physical item is not one
/// slot in an outfit. A button-down is a shirt, an overshirt, and a waist layer;
/// which of those it is depends entirely on the outfit being built.
public struct ClosetItem: Identifiable, Sendable, Codable, Equatable, Hashable {
    /// Stable across renames, re-photographs, and edits.
    public let id: UUID
    /// The user's name for it, as they typed it.
    public var name: String
    /// The shelf it is filed on.
    public var category: ClosetCategory
    /// Everything it can do in an outfit. Never empty in practice — capture
    /// seeds it from the category and the user edits from there.
    public var roles: Set<GarmentRole>
    /// Measurable properties, each with provenance and confidence.
    public var attributes: GarmentAttributes
    /// The user's note, preserved verbatim, with any derived translation
    /// stored separately beside it.
    public var note: UserWording
    public var availability: Availability
    public var condition: GarmentCondition
    /// Where it physically is, when the user has said.
    public var location: PhysicalLocation?
    /// Paths to local images only. No image data lives in the domain.
    public var images: [LocalImageReference]
    /// Comfort and fit observations the user confirmed. Lumii never writes here
    /// from an inference.
    public var fitNotes: [FitNote]
    public let addedAt: Date
    /// Local, user-confirmed wardrobe memory. Defaults deliberately describe no
    /// history rather than inventing one for existing closets or sample items.
    public var isFavourite: Bool
    public var wearCount: Int
    public var lastWornAt: Date?
    public var confirmedSeasons: Set<ConfirmedSeason>

    public init(
        id: UUID = UUID(),
        name: String,
        category: ClosetCategory,
        roles: Set<GarmentRole>? = nil,
        availability: Availability = .clean,
        warmth: Int? = nil,
        originalNote: String = "",
        attributes: GarmentAttributes = GarmentAttributes(),
        condition: GarmentCondition = .good,
        location: PhysicalLocation? = nil,
        images: [LocalImageReference] = [],
        fitNotes: [FitNote] = [],
        addedAt: Date = Date(),
        isFavourite: Bool = false,
        wearCount: Int = 0,
        lastWornAt: Date? = nil,
        confirmedSeasons: Set<ConfirmedSeason> = []
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.roles = roles ?? category.defaultRoles
        self.availability = availability
        self.note = UserWording(originalNote, writtenAt: addedAt)
        self.condition = condition
        self.location = location
        self.images = images
        self.fitNotes = fitNotes
        self.addedAt = addedAt
        self.isFavourite = isFavourite
        self.wearCount = max(0, wearCount)
        self.lastWornAt = lastWornAt
        self.confirmedSeasons = confirmedSeasons

        var resolved = attributes
        if let warmth {
            // A warmth the user set on the capture card is something they said,
            // so it is confirmed. Vision-proposed warmth arrives through
            // `attributes` as a derived value instead.
            resolved.warmth = .confirmed(WarmthLevel(clamping: warmth), at: addedAt)
        }
        self.attributes = resolved
    }

    // MARK: Convenience reads

    /// The user's note exactly as written. Never a translation.
    public var originalNote: String { note.originalText }

    /// Warmth on the 0-5 capture scale, 0 when unknown.
    public var warmth: Int { attributes.warmth?.value.rawValue ?? 0 }

    /// Warmth with its provenance intact, for anything that must reason
    /// honestly about how much this is actually known.
    public var warmthAttribute: Attributed<WarmthLevel>? { attributes.warmth }

    public var colors: [GarmentColor] { attributes.colors.map(\.value) }

    public var dominantColor: GarmentColor? {
        attributes.colors.first(where: { $0.value.isDominant })?.value ?? attributes.colors.first?.value
    }

    /// Can this be worn today? Availability, condition, and reachability all
    /// have to hold — a clean coat that needs a repair is still not an answer.
    public var isWearableToday: Bool {
        availability.isWearableToday
            && condition.isWearableAsIs
            && (location?.place.isReachableWhileDressing ?? true)
    }

    /// Why it was skipped, in plain language, or nil when it was not.
    public var unavailabilityExplanation: String? {
        if let reason = availability.unavailabilityExplanation { return reason }
        if !condition.isWearableAsIs {
            switch condition {
            case .needsRepair: return "it needs a repair"
            case .needsTailoring: return "it needs tailoring"
            case .damaged: return "it is damaged"
            default: return "it is not in a wearable condition"
            }
        }
        if let location, !location.place.isReachableWhileDressing {
            let detail = location.detail.trimmingCharacters(in: .whitespacesAndNewlines)
            return detail.isEmpty
                ? "it is \(location.place.awayPhrase)"
                : "it is \(location.place.awayPhrase) (\(detail))"
        }
        return nil
    }

    public func canPlay(_ role: GarmentRole) -> Bool { roles.contains(role) }

    /// Whether this item can fill any of a set of roles — the question
    /// dependency resolution actually asks.
    public func canPlayAny(of candidateRoles: Set<GarmentRole>) -> Bool {
        !roles.isDisjoint(with: candidateRoles)
    }

    // MARK: Editing

    /// Adds a role the user says this item can play.
    public mutating func addRole(_ role: GarmentRole) {
        roles.insert(role)
    }

    public mutating func removeRole(_ role: GarmentRole) {
        roles.remove(role)
    }

    /// Records a fit observation. Only the user gets to write one of these.
    public mutating func confirmFitNote(
        _ text: String,
        bodyState: String? = nil,
        situation: String? = nil,
        at date: Date = Date()
    ) {
        fitNotes.append(
            FitNote(
                wording: UserWording(text, writtenAt: date),
                bodyState: bodyState,
                situation: situation,
                confirmedAt: date
            )
        )
    }

    /// Called only from an explicit "worn" action. A not-worn reflection never
    /// changes this record, and an older correction cannot make recency move
    /// backwards.
    public mutating func recordWear(at date: Date = Date()) {
        wearCount += 1
        if lastWornAt == nil || date > lastWornAt! {
            lastWornAt = date
        }
    }

    /// Reverses one wear the person is now taking back — they corrected their
    /// own reflection from "worn" to "not worn".
    ///
    /// Lumii keeps a count and a most-recent date, not a list of every wear, so
    /// once a wear is withdrawn there is no honest date left to show for it.
    /// `lastWornAt` becomes nil rather than silently reverting to a date Lumii
    /// cannot actually derive. Unknown is the truthful answer here.
    public mutating func withdrawWear(recordedAt date: Date) {
        guard wearCount > 0 else { return }
        wearCount -= 1
        if wearCount == 0 || lastWornAt == date {
            lastWornAt = nil
        }
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, category, roles, attributes, note, availability, condition
        case location, images, fitNotes, addedAt
        case isFavourite, wearCount, lastWornAt, confirmedSeasons
    }

    /// Existing protected JSON predates wardrobe memory. Decode its absence as
    /// unknown/no-record rather than failing the whole closet migration.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        category = try c.decode(ClosetCategory.self, forKey: .category)
        roles = try c.decode(Set<GarmentRole>.self, forKey: .roles)
        attributes = try c.decode(GarmentAttributes.self, forKey: .attributes)
        note = try c.decode(UserWording.self, forKey: .note)
        availability = try c.decode(Availability.self, forKey: .availability)
        condition = try c.decode(GarmentCondition.self, forKey: .condition)
        location = try c.decodeIfPresent(PhysicalLocation.self, forKey: .location)
        images = try c.decodeIfPresent([LocalImageReference].self, forKey: .images) ?? []
        fitNotes = try c.decodeIfPresent([FitNote].self, forKey: .fitNotes) ?? []
        addedAt = try c.decode(Date.self, forKey: .addedAt)
        isFavourite = try c.decodeIfPresent(Bool.self, forKey: .isFavourite) ?? false
        wearCount = max(0, try c.decodeIfPresent(Int.self, forKey: .wearCount) ?? 0)
        lastWornAt = try c.decodeIfPresent(Date.self, forKey: .lastWornAt)
        confirmedSeasons = try c.decodeIfPresent(Set<ConfirmedSeason>.self, forKey: .confirmedSeasons) ?? []
    }
}
