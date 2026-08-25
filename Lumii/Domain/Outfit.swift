import Foundation

// MARK: - Slots

/// The bands an outfit is built in, innermost first.
///
/// An outfit is not a top plus a bottom. The foundation band exists because a
/// neckline can rule out an everyday bra, and the practical band exists because
/// an umbrella is part of the decision on a rainy day.
public enum OutfitLayerSlot: String, Sendable, CaseIterable, Codable, Hashable, Comparable {
    /// Bra, bralette, tape, underwear, shapewear, slip, hosiery, base layer.
    case foundation
    /// Top, bottom, dress, jumpsuit, set.
    case mainGarment
    /// Undershirt, thermal, cardigan, jacket, coat, rain layer.
    case functionalLayer
    /// Socks or hosiery, shoes, insoles, blister prevention.
    case footSystem
    /// Jewellery, belt, bag, scarf, hat, hair accessories, glasses.
    case accessory
    /// Umbrella, stain strategy, spare layer, fashion tape, safety pin.
    case practicalExtra

    private var order: Int {
        switch self {
        case .foundation: 0
        case .mainGarment: 1
        case .functionalLayer: 2
        case .footSystem: 3
        case .accessory: 4
        case .practicalExtra: 5
        }
    }

    public static func < (lhs: OutfitLayerSlot, rhs: OutfitLayerSlot) -> Bool { lhs.order < rhs.order }

    public var displayName: String {
        switch self {
        case .foundation: "Foundation"
        case .mainGarment: "Main garments"
        case .functionalLayer: "Layers"
        case .footSystem: "Feet"
        case .accessory: "Accessories"
        case .practicalExtra: "Practical extras"
        }
    }

    /// Whether the getting-ready scope reaches this slot.
    public func isIncluded(in scope: GettingReadyScope) -> Bool {
        switch scope {
        case .fastClothesAndShoes:
            self == .mainGarment || self == .footSystem
        case .outfitWithLayers:
            self <= .footSystem || self == .accessory
        case .fullLook:
            true
        }
    }
}

// MARK: - Layers

/// One position in the outfit, and what is (or is not yet) filling it.
///
/// A layer with a nil `itemID` is an honest, visible hole — the shape of the
/// outfit is known, but nothing owned fills it yet.
public struct OutfitLayer: Identifiable, Sendable, Equatable, Codable, Hashable {
    public let id: UUID
    public var slot: OutfitLayerSlot
    /// The job this layer does. The same physical item can appear as a
    /// different role in a different outfit.
    public var role: GarmentRole
    /// The closet item filling it. Nil means unresolved.
    public var itemID: UUID?
    /// Whether the outfit fails without this layer.
    public var isRequired: Bool
    /// Position within the slot, for things like a cami under a cardigan.
    public var orderWithinSlot: Int
    /// A short, decision-relevant note for this piece.
    public var note: String?

    public init(
        id: UUID = UUID(),
        slot: OutfitLayerSlot,
        role: GarmentRole,
        itemID: UUID? = nil,
        isRequired: Bool = true,
        orderWithinSlot: Int = 0,
        note: String? = nil
    ) {
        self.id = id
        self.slot = slot
        self.role = role
        self.itemID = itemID
        self.isRequired = isRequired
        self.orderWithinSlot = orderWithinSlot
        self.note = note
    }

    public var isFilled: Bool { itemID != nil }
}

// MARK: - Dependencies

/// What kind of relationship one layer has with another.
public enum OutfitDependencyKind: String, Sendable, CaseIterable, Codable, Hashable {
    /// This layer needs a specific kind of solution before it works.
    /// "This neckline exposes your everyday bra straps."
    case requiresSolution
    /// These two do not work together.
    case conflictsWith
    /// Better with, but fine without.
    case recommends
    /// Practically speaking, do not go out without the other one.
    case requires
}

/// How an outfit dependency ended up.
///
/// `acceptedByUser` matters as much as `satisfied`: "embrace the visible straps
/// intentionally" is a real, complete answer, not an unsolved problem.
public enum DependencyResolution: Sendable, Equatable, Codable, Hashable {
    /// Nothing addresses it yet.
    case unresolved
    /// Another layer in this outfit addresses it.
    case satisfied(byLayerID: UUID)
    /// The user decided it is fine as it is, in their own words.
    case acceptedByUser(note: String)
    /// Lumii cannot tell, and says so rather than guessing.
    case unknown(reason: String)

    public var isOutstanding: Bool {
        switch self {
        case .unresolved: true
        case .satisfied, .acceptedByUser, .unknown: false
        }
    }
}

/// An edge in the outfit graph, always carrying its own explanation.
///
/// `explanation` is non-optional on purpose. A dependency the product cannot
/// explain in plain language is a dependency it has no business enforcing.
public struct OutfitDependency: Identifiable, Sendable, Equatable, Codable, Hashable {
    public let id: UUID
    /// The layer that creates the requirement.
    public let sourceLayerID: UUID
    public let kind: OutfitDependencyKind
    /// Any of these roles satisfies it. Empty when the requirement is about a
    /// specific other layer rather than a role.
    public let satisfyingRoles: Set<GarmentRole>
    /// The specific other layer involved, for conflicts.
    public let relatedLayerID: UUID?
    /// Why, in the user's language. Required.
    public let explanation: String
    /// The options a user has, in plain language, when it is outstanding.
    public let options: [String]
    public var resolution: DependencyResolution

    public init(
        id: UUID = UUID(),
        sourceLayerID: UUID,
        kind: OutfitDependencyKind,
        satisfyingRoles: Set<GarmentRole> = [],
        relatedLayerID: UUID? = nil,
        explanation: String,
        options: [String] = [],
        resolution: DependencyResolution = .unresolved
    ) {
        self.id = id
        self.sourceLayerID = sourceLayerID
        self.kind = kind
        self.satisfyingRoles = satisfyingRoles
        self.relatedLayerID = relatedLayerID
        self.explanation = explanation
        self.options = options
        self.resolution = resolution
    }

    /// The user deciding it is fine as it stands.
    public mutating func accept(note: String) {
        resolution = .acceptedByUser(note: note)
    }
}

// MARK: - Representation and status

/// The canvas the outfit is shown on. All three are styling canvases, never
/// verified fit simulation.
public enum OutfitRepresentation: String, Sendable, CaseIterable, Codable, Hashable {
    case flatLay
    case bodyDouble
    case garmentStudio

    public var displayName: String {
        switch self {
        case .flatLay: "Flat lay"
        case .bodyDouble: "Body double"
        case .garmentStudio: "Garment studio"
        }
    }

    /// Every non-photographic representation is labelled a visual preview.
    public var requiresVisualPreviewLabel: Bool { true }
}

public enum OutfitStatus: String, Sendable, CaseIterable, Codable, Hashable {
    case draft
    case proposed
    case saved
    case worn
    case archived
}

/// A practical caveat attached to the outfit, with the evidence behind it.
public struct PracticalNote: Identifiable, Sendable, Equatable, Codable, Hashable {
    public enum Kind: String, Sendable, CaseIterable, Codable, Hashable {
        case comfort
        case weather
        case movement
        case coverage
        case support
        case care
        case timing
        case whatToBring
    }

    public let id: UUID
    public let kind: Kind
    /// Plain-language text. This is what the user reads.
    public let text: String
    /// How sure Lumii is. Low confidence is shown, not hidden.
    public let confidence: Confidence
    /// The layer it is about, when it is about one.
    public let layerID: UUID?

    public init(
        id: UUID = UUID(),
        kind: Kind,
        text: String,
        confidence: Confidence = .medium,
        layerID: UUID? = nil
    ) {
        self.id = id
        self.kind = kind
        self.text = text
        self.confidence = confidence
        self.layerID = layerID
    }
}

// MARK: - Outfit

/// A complete look, modelled as a dependency graph rather than a list of items.
public struct Outfit: Identifiable, Sendable, Equatable, Codable, Hashable {
    public let id: UUID
    /// Layers in the order they go on.
    public private(set) var layers: [OutfitLayer]
    /// Edges between layers, each with its explanation.
    public private(set) var dependencies: [OutfitDependency]
    public var representation: OutfitRepresentation
    /// The request this look answers, with the user's original wording intact.
    public var request: StyleRequest?
    public var practicalNotes: [PracticalNote]
    public var status: OutfitStatus
    public var savedAt: Date?
    /// The reference or lookbook entry this look came from, when it did.
    public var referenceSourceID: UUID?
    public let createdAt: Date

    public init(
        id: UUID = UUID(),
        layers: [OutfitLayer] = [],
        dependencies: [OutfitDependency] = [],
        representation: OutfitRepresentation = .flatLay,
        request: StyleRequest? = nil,
        practicalNotes: [PracticalNote] = [],
        status: OutfitStatus = .draft,
        savedAt: Date? = nil,
        referenceSourceID: UUID? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.layers = Outfit.sorted(layers)
        self.dependencies = dependencies
        self.representation = representation
        self.request = request
        self.practicalNotes = practicalNotes
        self.status = status
        self.savedAt = savedAt
        self.referenceSourceID = referenceSourceID
        self.createdAt = createdAt
    }

    private static func sorted(_ layers: [OutfitLayer]) -> [OutfitLayer] {
        layers.sorted {
            $0.slot == $1.slot ? $0.orderWithinSlot < $1.orderWithinSlot : $0.slot < $1.slot
        }
    }

    // MARK: Reading

    /// Item ids in wearing order. Unfilled layers contribute nothing.
    public var itemIDs: [UUID] { layers.compactMap(\.itemID) }

    public func layers(in slot: OutfitLayerSlot) -> [OutfitLayer] {
        layers.filter { $0.slot == slot }
    }

    public func layer(id: UUID) -> OutfitLayer? {
        layers.first { $0.id == id }
    }

    /// The layer a given closet item is filling, if any.
    public func layer(forItemID itemID: UUID) -> OutfitLayer? {
        layers.first { $0.itemID == itemID }
    }

    /// Required layers with nothing in them yet.
    public var unfilledRequiredLayers: [OutfitLayer] {
        layers.filter { $0.isRequired && !$0.isFilled }
    }

    /// Dependencies that still need a decision.
    public var outstandingDependencies: [OutfitDependency] {
        dependencies.filter { $0.resolution.isOutstanding }
    }

    /// Complete means every required layer is filled and nothing is left
    /// hanging — including a foundation question the user has not answered.
    public var isComplete: Bool {
        unfilledRequiredLayers.isEmpty && outstandingDependencies.isEmpty
    }

    /// What still stands between this look and being wearable, in plain language.
    public var outstandingExplanations: [String] {
        outstandingDependencies.map(\.explanation)
    }

    // MARK: Editing

    public mutating func addLayer(_ layer: OutfitLayer) {
        layers = Outfit.sorted(layers + [layer])
    }

    /// Swaps the item in a layer, keeping the rest of the look stable, and
    /// re-resolves dependencies because the swap may have solved or created one.
    @discardableResult
    public mutating func setItem(_ itemID: UUID?, forLayerID layerID: UUID) -> Bool {
        guard let index = layers.firstIndex(where: { $0.id == layerID }) else { return false }
        layers[index].itemID = itemID
        resolveDependencies()
        return true
    }

    public mutating func removeLayer(id layerID: UUID) {
        layers.removeAll { $0.id == layerID }
        dependencies.removeAll { $0.sourceLayerID == layerID || $0.relatedLayerID == layerID }
        resolveDependencies()
    }

    public mutating func addDependency(_ dependency: OutfitDependency) {
        dependencies.append(dependency)
        resolveDependencies()
    }

    /// The user deciding an outstanding dependency is fine as it is.
    @discardableResult
    public mutating func acceptDependency(id dependencyID: UUID, note: String) -> Bool {
        guard let index = dependencies.firstIndex(where: { $0.id == dependencyID }) else { return false }
        dependencies[index].accept(note: note)
        return true
    }

    /// Marks each role-based dependency satisfied when a filled layer in this
    /// outfit plays one of the roles that would solve it.
    ///
    /// Deliberately conservative: it only ever moves `unresolved` forward. A
    /// dependency the user has already accepted, or that Lumii has admitted it
    /// cannot judge, is left exactly as the user left it.
    public mutating func resolveDependencies(using closet: [ClosetItem] = []) {
        let itemsByID = Dictionary(uniqueKeysWithValues: closet.map { ($0.id, $0) })

        for index in dependencies.indices {
            guard dependencies[index].resolution == .unresolved else { continue }
            let dependency = dependencies[index]
            guard !dependency.satisfyingRoles.isEmpty else { continue }

            let solver = layers.first { layer in
                guard layer.id != dependency.sourceLayerID, let itemID = layer.itemID else { return false }
                if dependency.satisfyingRoles.contains(layer.role) { return true }
                // The layer's declared role is not a match, but the physical
                // item may still be able to play one that is.
                return itemsByID[itemID]?.canPlayAny(of: dependency.satisfyingRoles) ?? false
            }

            if let solver {
                dependencies[index].resolution = .satisfied(byLayerID: solver.id)
            }
        }
    }

    /// A non-mutating form, for previewing a change before keeping it.
    public func resolvingDependencies(using closet: [ClosetItem] = []) -> Outfit {
        var copy = self
        copy.resolveDependencies(using: closet)
        return copy
    }

    public mutating func markSaved(at date: Date = Date()) {
        status = .saved
        savedAt = date
    }
}

// MARK: - Well-known dependencies

public extension OutfitDependency {
    /// The canonical example from the product brief: a neckline or back that
    /// exposes everyday bra straps.
    ///
    /// Note the three options. Lumii offers a solution, an intentional choice,
    /// and a way out — it does not tell the user the look is wrong.
    static func exposedBraStraps(sourceLayerID: UUID, necklineDescription: String) -> OutfitDependency {
        OutfitDependency(
            sourceLayerID: sourceLayerID,
            kind: .requiresSolution,
            satisfyingRoles: GarmentRole.braSolutions,
            explanation: "\(necklineDescription) exposes everyday bra straps.",
            options: [
                "Use a convertible bra from your closet",
                "Wear the straps visible on purpose",
                "Swap the top"
            ]
        )
    }

    /// A sheer or semi-sheer main garment needing something underneath.
    static func needsUnderlayer(sourceLayerID: UUID, itemName: String) -> OutfitDependency {
        OutfitDependency(
            sourceLayerID: sourceLayerID,
            kind: .requiresSolution,
            satisfyingRoles: [.cami, .slip, .baseLayer, .undershirt, .bodysuit],
            explanation: "\(itemName) is sheer enough that what is underneath will read through.",
            options: [
                "Add a cami or slip underneath",
                "Choose seamless, matching underwear",
                "Swap the piece"
            ]
        )
    }

    /// Shoes that need socks or hosiery to be wearable for the day.
    static func needsFootLayer(sourceLayerID: UUID, itemName: String) -> OutfitDependency {
        OutfitDependency(
            sourceLayerID: sourceLayerID,
            kind: .requires,
            satisfyingRoles: [.socks, .hosiery],
            explanation: "\(itemName) needs socks or hosiery for a full day of walking.",
            options: [
                "Add socks or hosiery",
                "Add blister prevention",
                "Swap to a shoe you can wear bare"
            ]
        )
    }
}
