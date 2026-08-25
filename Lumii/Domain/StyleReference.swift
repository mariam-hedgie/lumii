import Foundation

/// Where an inspiration came from.
public enum ReferenceSourceType: String, Sendable, CaseIterable, Codable, Hashable {
    case userPhoto
    case screenshot
    case savedOutfit
    case product
    case sampleFixture
    case textDescription

    public var displayName: String {
        switch self {
        case .userPhoto: "Your photo"
        case .screenshot: "Screenshot"
        case .savedOutfit: "A saved outfit"
        case .product: "A product"
        case .sampleFixture: "Sample"
        case .textDescription: "Something you described"
        }
    }
}

/// What kind of styling idea an ingredient is.
public enum IngredientKind: String, Sendable, CaseIterable, Codable, Hashable {
    case silhouette
    case proportion
    case layering
    case colorRelationship
    case texture
    case pattern
    case contrast
    case stylingGesture
    case mood

    public var displayName: String {
        switch self {
        case .colorRelationship: "colour relationship"
        case .stylingGesture: "styling gesture"
        default: rawValue
        }
    }
}

/// One extracted, editable idea from a reference.
///
/// An ingredient is a *translation* of the picture, which is why its description
/// is `Attributed`. Lumii's reading of an image is a suggestion until the user
/// agrees with it.
public struct StylingIngredient: Identifiable, Sendable, Equatable, Codable, Hashable {
    public let id: UUID
    public var kind: IngredientKind
    /// "long clean line", "cropped over full", "cream on cream".
    public var description: Attributed<String>
    /// The role this idea would occupy in an outfit, when it maps to one.
    public var role: GarmentRole?

    public init(
        id: UUID = UUID(),
        kind: IngredientKind,
        description: Attributed<String>,
        role: GarmentRole? = nil
    ) {
        self.id = id
        self.kind = kind
        self.description = description
        self.role = role
    }
}

/// How well one ingredient maps onto something the user actually owns.
///
/// `closetItemID` is optional on purpose. "You do not own anything that does
/// this" is a real, useful answer, and dressing it up as a loose match is the
/// thing this type exists to prevent.
public struct ReferenceClosetMapping: Identifiable, Sendable, Equatable, Codable, Hashable {
    public let id: UUID
    public let ingredientID: UUID
    /// The closest owned item, or nil when there is genuinely no match.
    public var closetItemID: UUID?
    /// How close the match is. Explicit and separate from the ingredient's own
    /// confidence: reading the picture and matching the closet can fail
    /// independently.
    public var confidence: Confidence
    /// Why this is the match, or why there is not one. Required.
    public var explanation: String
    public var isUserConfirmed: Bool

    public init(
        id: UUID = UUID(),
        ingredientID: UUID,
        closetItemID: UUID? = nil,
        confidence: Confidence,
        explanation: String,
        isUserConfirmed: Bool = false
    ) {
        self.id = id
        self.ingredientID = ingredientID
        self.closetItemID = closetItemID
        self.confidence = confidence
        self.explanation = explanation
        self.isUserConfirmed = isUserConfirmed
    }

    /// A gap the user should be told about rather than a match to paper over.
    public var isUnmatched: Bool { closetItemID == nil }

    /// The explicit confirmation call for a mapping.
    public mutating func confirm(closetItemID: UUID) {
        self.closetItemID = closetItemID
        confidence = .certain
        isUserConfirmed = true
    }
}

/// A saved inspiration and what Lumii made of it.
///
/// A reference is inspiration, never a claim about the person in the picture.
/// Nothing here models a body, and nothing here holds image data.
public struct StyleReference: Identifiable, Sendable, Equatable, Codable, Hashable {
    public let id: UUID
    public let sourceType: ReferenceSourceType
    /// A local, removable file path. No image data, no remote URL.
    public var localSourceReference: LocalImageReference?
    /// The saved outfit or item this came from, for in-app sources.
    public var sourceRecordID: UUID?
    /// Why the user saved it, in their words.
    public var note: UserWording
    /// Editable extracted ideas.
    public var ingredients: [StylingIngredient]
    /// Explicit source-to-closet mapping, one per ingredient at most.
    public var closetMappings: [ReferenceClosetMapping]
    public let addedAt: Date

    public init(
        id: UUID = UUID(),
        sourceType: ReferenceSourceType,
        localSourceReference: LocalImageReference? = nil,
        sourceRecordID: UUID? = nil,
        note: String = "",
        ingredients: [StylingIngredient] = [],
        closetMappings: [ReferenceClosetMapping] = [],
        addedAt: Date = Date()
    ) {
        self.id = id
        self.sourceType = sourceType
        self.localSourceReference = localSourceReference
        self.sourceRecordID = sourceRecordID
        self.note = UserWording(note, writtenAt: addedAt)
        self.ingredients = ingredients
        self.closetMappings = closetMappings
        self.addedAt = addedAt
    }

    public func mapping(forIngredientID ingredientID: UUID) -> ReferenceClosetMapping? {
        closetMappings.first { $0.ingredientID == ingredientID }
    }

    /// Ideas with nothing owned to carry them. Shown honestly as gaps, with a
    /// closest substitute, a search, or a purchase candidate offered separately.
    public var unmatchedIngredients: [StylingIngredient] {
        ingredients.filter { ingredient in
            guard let mapping = mapping(forIngredientID: ingredient.id) else { return true }
            return mapping.isUnmatched
        }
    }

    /// Mappings too uncertain to apply without saying so.
    public var lowConfidenceMappings: [ReferenceClosetMapping] {
        closetMappings.filter { !$0.isUserConfirmed && $0.confidence < .medium }
    }

    /// Whether the whole formula can be pasted without a caveat.
    public var canApplyWholeFormulaCleanly: Bool {
        !ingredients.isEmpty && unmatchedIngredients.isEmpty && lowConfidenceMappings.isEmpty
    }

    public mutating func setMapping(_ mapping: ReferenceClosetMapping) {
        closetMappings.removeAll { $0.ingredientID == mapping.ingredientID }
        closetMappings.append(mapping)
    }
}

// MARK: - Lookbooks

/// One line of a lookbook's practical checklist.
public struct ChecklistEntry: Identifiable, Sendable, Equatable, Codable, Hashable {
    public let id: UUID
    /// The user's own wording.
    public var text: String
    public var isDone: Bool
    /// The item this line is about, when it is about one.
    public var itemID: UUID?

    public init(id: UUID = UUID(), text: String, isDone: Bool = false, itemID: UUID? = nil) {
        self.id = id
        self.text = text
        self.isDone = isDone
        self.itemID = itemID
    }
}

/// A named collection for an occasion, season, trip, or exploration.
///
/// It holds outfits, the items they need, the inspiration behind them, and the
/// practical checklist — the four things that actually travel together when
/// someone plans "Euro summer" or "college week 1".
public struct Lookbook: Identifiable, Sendable, Equatable, Codable, Hashable {
    public let id: UUID
    public var name: String
    public var outfitIDs: [UUID]
    public var itemIDs: [UUID]
    public var referenceIDs: [UUID]
    public var checklist: [ChecklistEntry]
    /// The user's own note about what this lookbook is for.
    public var note: UserWording
    /// The stretch of time it covers, for a trip or a week.
    public var timeWindow: TimeWindow?
    public let createdAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        outfitIDs: [UUID] = [],
        itemIDs: [UUID] = [],
        referenceIDs: [UUID] = [],
        checklist: [ChecklistEntry] = [],
        note: String = "",
        timeWindow: TimeWindow? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.outfitIDs = outfitIDs
        self.itemIDs = itemIDs
        self.referenceIDs = referenceIDs
        self.checklist = checklist
        self.note = UserWording(note, writtenAt: createdAt)
        self.timeWindow = timeWindow
        self.createdAt = createdAt
    }

    public var isEmpty: Bool {
        outfitIDs.isEmpty && itemIDs.isEmpty && referenceIDs.isEmpty && checklist.isEmpty
    }

    public var outstandingChecklist: [ChecklistEntry] {
        checklist.filter { !$0.isDone }
    }

    public mutating func add(outfitID: UUID) {
        guard !outfitIDs.contains(outfitID) else { return }
        outfitIDs.append(outfitID)
    }

    public mutating func add(itemID: UUID) {
        guard !itemIDs.contains(itemID) else { return }
        itemIDs.append(itemID)
    }

    public mutating func add(referenceID: UUID) {
        guard !referenceIDs.contains(referenceID) else { return }
        referenceIDs.append(referenceID)
    }
}
