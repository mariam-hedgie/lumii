import Foundation

public enum ClosetItemDraftError: Error, Equatable, Sendable {
    case missingName
}

/// What a capture card holds before it becomes a real closet item.
///
/// A draft is deliberately loose: half-finished, editable, and not yet part of
/// the closet. `validatedItem(id:)` is the one gate between "the user is still
/// typing" and "this is in the wardrobe".
public struct ClosetItemDraft: Equatable, Sendable {
    public var name: String
    public var category: ClosetCategory
    /// Left nil, the item takes the category's default roles and the user edits
    /// them on the review card.
    public var roles: Set<GarmentRole>?
    public var availability: Availability
    public var warmth: Int
    /// Exactly what the user typed. Carried through unaltered.
    public var originalNote: String
    /// Attributes proposed by image analysis. Derived, never confirmed here —
    /// confirming is a separate action the user takes on the review card.
    public var proposedAttributes: GarmentAttributes
    public var condition: GarmentCondition
    public var location: PhysicalLocation?
    public var images: [LocalImageReference]

    public init(
        name: String,
        category: ClosetCategory,
        roles: Set<GarmentRole>? = nil,
        availability: Availability,
        warmth: Int,
        originalNote: String,
        proposedAttributes: GarmentAttributes = GarmentAttributes(),
        condition: GarmentCondition = .good,
        location: PhysicalLocation? = nil,
        images: [LocalImageReference] = []
    ) {
        self.name = name
        self.category = category
        self.roles = roles
        self.availability = availability
        self.warmth = warmth
        self.originalNote = originalNote
        self.proposedAttributes = proposedAttributes
        self.condition = condition
        self.location = location
        self.images = images
    }

    /// Turns the draft into a closet item, or refuses.
    ///
    /// Whitespace is trimmed from the *name* because a name is an identifier the
    /// user is choosing. The note is never trimmed, corrected, or rewritten:
    /// it is what the user said.
    public func validatedItem(id: UUID = UUID(), addedAt: Date = Date()) throws -> ClosetItem {
        let normalizedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedName.isEmpty else {
            throw ClosetItemDraftError.missingName
        }

        return ClosetItem(
            id: id,
            name: normalizedName,
            category: category,
            roles: roles,
            availability: availability,
            warmth: warmth,
            originalNote: originalNote,
            attributes: proposedAttributes,
            condition: condition,
            location: location,
            images: images,
            addedAt: addedAt
        )
    }
}
