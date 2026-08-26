import Foundation

// MARK: - Role families

/// The roles that compete for the same job in a look.
///
/// A reference saying "skirt" and a closet holding only trousers is not a
/// match, but it is not nothing either: they are both the bottom of the look.
/// Families are how the paste engine tells "a different piece doing the same
/// job" apart from "an unrelated garment", which is the distinction that keeps
/// it from silently swapping one for the other.
public enum ReferenceRoleFamily: String, Sendable, CaseIterable, Codable, Hashable {
    case foundation
    case top
    case bottom
    case onePiece
    case layer
    case feet
    case accessory
    case practical

    public init(_ role: GarmentRole) {
        switch role {
        case .bra, .convertibleBra, .stickOnBra, .bralette, .underwear,
             .seamlessUnderwear, .shapewear, .slip, .hosiery, .baseLayer:
            self = .foundation
        case .shirt, .tee, .cami, .bodysuit, .sweater:
            self = .top
        case .trousers, .jeans, .skirt, .shorts, .skirtSubstitute:
            self = .bottom
        case .dress, .jumpsuit, .swim, .coverUp:
            self = .onePiece
        case .undershirt, .thermal, .overshirt, .waistLayer, .midLayer, .outerLayer, .rainLayer:
            self = .layer
        case .socks, .shoes, .insole, .blisterPrevention:
            self = .feet
        case .jewelry, .belt, .bag, .scarf, .hat, .hairAccessory, .glasses:
            self = .accessory
        case .umbrella, .spareLayer, .fashionTape, .stainStrategy, .practicalExtra:
            self = .practical
        }
    }

    /// What to call the job in a sentence a person would read.
    public var displayName: String {
        switch self {
        case .foundation: "foundation piece"
        case .top: "top"
        case .bottom: "bottom"
        case .onePiece: "one-piece"
        case .layer: "layer"
        case .feet: "shoe"
        case .accessory: "accessory"
        case .practical: "practical extra"
        }
    }

    /// The families a piece of this family displaces when it goes on.
    /// A dress takes the place of both the top and the bottom, and saying so
    /// out loud is the difference between a starting point and a nonsense look.
    public var displacedFamilies: Set<ReferenceRoleFamily> {
        switch self {
        case .onePiece: [.onePiece, .top, .bottom]
        case .top: [.top, .onePiece]
        case .bottom: [.bottom, .onePiece]
        default: [self]
        }
    }

    /// The families a complete look needs filled before it is wearable.
    public static let essentials: [ReferenceRoleFamily] = [.top, .bottom, .feet]
}

// MARK: - Scope

/// What the user asked to copy.
public enum ReferencePasteScope: Sendable, Equatable, Hashable, Codable {
    /// The whole formula: every layer the reference describes.
    case wholeOutfit
    /// One visible piece, dropped into the role it plays.
    case singleIngredient(UUID)

    public var isWholeOutfit: Bool { self == .wholeOutfit }
}

// MARK: - Outcomes

/// One reference idea that made it onto the look, and why it is credible.
public struct ReferencePlacement: Identifiable, Sendable, Equatable, Hashable {
    public var id: UUID { ingredientID }
    public let ingredientID: UUID
    /// The role the reference idea plays.
    public let referenceRole: GarmentRole
    /// The role the owned piece is actually playing. Different when the closest
    /// credible owned piece does the same job by another name.
    public let placedRole: GarmentRole
    public let itemID: UUID
    /// The layer it occupies in the preview.
    public let layerID: UUID
    public let confidence: Confidence
    /// Plain language, always. This is what the user reads.
    public let explanation: String

    public init(
        ingredientID: UUID,
        referenceRole: GarmentRole,
        placedRole: GarmentRole,
        itemID: UUID,
        layerID: UUID,
        confidence: Confidence,
        explanation: String
    ) {
        self.ingredientID = ingredientID
        self.referenceRole = referenceRole
        self.placedRole = placedRole
        self.itemID = itemID
        self.layerID = layerID
        self.confidence = confidence
        self.explanation = explanation
    }
}

/// A reference idea Lumii will not pretend to own.
///
/// A gap is the honest answer, not a failure: it carries what is missing, the
/// closest owned piece *offered separately and labelled as a substitute*, and
/// a search the user can run. It never silently becomes a placement.
public struct ReferenceGap: Identifiable, Sendable, Equatable, Hashable {
    public enum Reason: Sendable, Equatable, Hashable {
        /// Nothing owned does this job at all.
        case nothingInThatRole
        /// Something owned does the job, but it is a different piece and Lumii
        /// will not swap it in without being asked.
        case onlyADistantSubstitute
        /// Owned, does the job, but not wearable today.
        case ownedButUnavailable(String)
    }

    public var id: UUID { ingredientID }
    public let ingredientID: UUID
    public let referenceRole: GarmentRole
    public let reason: Reason
    /// The closest owned piece, offered as a substitute the user can accept.
    /// Never applied on its own.
    public let closestSubstituteItemID: UUID?
    /// A search phrased in the user's own terms, for the targeted-search route.
    public let suggestedSearch: String
    public let explanation: String

    public init(
        ingredientID: UUID,
        referenceRole: GarmentRole,
        reason: Reason,
        closestSubstituteItemID: UUID? = nil,
        suggestedSearch: String,
        explanation: String
    ) {
        self.ingredientID = ingredientID
        self.referenceRole = referenceRole
        self.reason = reason
        self.closestSubstituteItemID = closestSubstituteItemID
        self.suggestedSearch = suggestedSearch
        self.explanation = explanation
    }
}

/// A layer kept from the look the user already had.
///
/// The reference says nothing about shoes, so the boots stay — and the preview
/// says so rather than leaving a hole the user has to notice.
public struct ReferenceCarriedLayer: Identifiable, Sendable, Equatable, Hashable {
    public var id: UUID { layerID }
    public let layerID: UUID
    public let itemID: UUID
    public let role: GarmentRole
    public let explanation: String

    public init(layerID: UUID, itemID: UUID, role: GarmentRole, explanation: String) {
        self.layerID = layerID
        self.itemID = itemID
        self.role = role
        self.explanation = explanation
    }
}

/// An idea from the reference that is not a garment — the colour relationship,
/// the proportion, the energy. It cannot be placed, but it is most of why the
/// picture was saved, so it travels with the recipe.
public struct ReferenceStylingNote: Identifiable, Sendable, Equatable, Hashable {
    public var id: UUID { ingredientID }
    public let ingredientID: UUID
    public let kind: IngredientKind
    public let text: String
    public let confidence: Confidence

    public init(ingredientID: UUID, kind: IngredientKind, text: String, confidence: Confidence) {
        self.ingredientID = ingredientID
        self.kind = kind
        self.text = text
        self.confidence = confidence
    }
}

/// The result of copying a reference onto a look.
///
/// It is a **temporary style recipe**. `originalOutfit` is kept intact so the
/// paste can be undone exactly, and nothing here claims the user owns the
/// garment in the picture.
public struct ReferencePasteResult: Sendable, Equatable {
    public let referenceID: UUID
    public let scope: ReferencePasteScope
    /// The look as it was. Preserved until the user keeps the paste.
    public let originalOutfit: Outfit
    /// The starting point to preview.
    public let previewOutfit: Outfit
    public let placements: [ReferencePlacement]
    public let gaps: [ReferenceGap]
    public let carriedLayers: [ReferenceCarriedLayer]
    public let stylingNotes: [ReferenceStylingNote]
    /// One mapping per placeable ingredient, including the honest empty ones.
    /// This is the record that goes back onto the `StyleReference`.
    public let mappings: [ReferenceClosetMapping]
    /// A structural consequence the user should be told about before keeping,
    /// e.g. a dress replacing both the top and the bottom.
    public let structuralNotes: [String]

    public init(
        referenceID: UUID,
        scope: ReferencePasteScope,
        originalOutfit: Outfit,
        previewOutfit: Outfit,
        placements: [ReferencePlacement],
        gaps: [ReferenceGap],
        carriedLayers: [ReferenceCarriedLayer],
        stylingNotes: [ReferenceStylingNote],
        mappings: [ReferenceClosetMapping],
        structuralNotes: [String]
    ) {
        self.referenceID = referenceID
        self.scope = scope
        self.originalOutfit = originalOutfit
        self.previewOutfit = previewOutfit
        self.placements = placements
        self.gaps = gaps
        self.carriedLayers = carriedLayers
        self.stylingNotes = stylingNotes
        self.mappings = mappings
        self.structuralNotes = structuralNotes
    }

    /// Every garment idea in the reference was answered by something owned.
    public var isFullyMapped: Bool { gaps.isEmpty && !placements.isEmpty }

    /// Nothing owned could carry any of it. The honest dead end.
    public var isEmptyResult: Bool { placements.isEmpty }

    /// Whether anything actually changed on the look.
    public var changesTheLook: Bool { previewOutfit.itemIDs != originalOutfit.itemIDs }

    /// The items that went on, in the order the preview wears them.
    public var addedItemIDs: [UUID] {
        let before = Set(originalOutfit.itemIDs)
        return previewOutfit.itemIDs.filter { !before.contains($0) }
    }

    /// The items that came off.
    public var removedItemIDs: [UUID] {
        let after = Set(previewOutfit.itemIDs)
        return originalOutfit.itemIDs.filter { !after.contains($0) }
    }

    /// The jobs in the look whose occupant changed. A single-piece paste is
    /// expected to change exactly one.
    public var changedFamilies: [ReferenceRoleFamily] {
        func occupants(_ outfit: Outfit) -> [ReferenceRoleFamily: Set<UUID>] {
            var map: [ReferenceRoleFamily: Set<UUID>] = [:]
            for layer in outfit.layers {
                guard let itemID = layer.itemID else { continue }
                map[ReferenceRoleFamily(layer.role), default: []].insert(itemID)
            }
            return map
        }
        let before = occupants(originalOutfit)
        let after = occupants(previewOutfit)
        return Set(before.keys).union(after.keys)
            .filter { (before[$0] ?? []) != (after[$0] ?? []) }
            .sorted { $0.rawValue < $1.rawValue }
    }

    /// The roles whose occupant changed between the original and the preview.
    public var changedRoles: [GarmentRole] {
        let before = Dictionary(originalOutfit.layers.map { ($0.role, $0.itemID) }, uniquingKeysWith: { first, _ in first })
        let after = Dictionary(previewOutfit.layers.map { ($0.role, $0.itemID) }, uniquingKeysWith: { first, _ in first })
        let roles = Set(before.keys).union(after.keys)
        return roles
            .filter { (before[$0] ?? nil) != (after[$0] ?? nil) }
            .sorted { $0.rawValue < $1.rawValue }
    }

    /// One sentence for the top of the preview. Says what happened, including
    /// what did not.
    public var summary: String {
        if placements.isEmpty && gaps.isEmpty {
            return "there is no garment in this reference to copy yet — only the styling ideas."
        }
        if placements.isEmpty {
            return "nothing in your closet is close enough to build this. lumii has not swapped in anything unrelated."
        }
        let placed = "\(placements.count) \(placements.count == 1 ? "piece" : "pieces") from your closet"
        if gaps.isEmpty {
            return "a starting point built from \(placed)."
        }
        return "a starting point built from \(placed). \(gaps.count) \(gaps.count == 1 ? "idea has" : "ideas have") nothing close enough that you own."
    }
}

// MARK: - Engine

/// Maps a saved reference onto pieces the user actually owns.
///
/// The design rule, from `first-screen-flow.md`: a paste is a temporary style
/// recipe, never a claim that the exact external garment is owned, and Lumii
/// **never silently replaces a recognisable reference item with an unrelated
/// one**. Every decision this engine makes comes back with its confidence and
/// the reason it was made.
public struct ReferencePasteEngine: Sendable {

    /// Score at or above which an owned piece is credible enough to place
    /// without asking. Below it, the piece is offered as a labelled substitute.
    public let credibleScore: Double
    /// Score at or above which a placement is stated without a caveat.
    public let confidentScore: Double
    private let detector: OutfitDependencyDetector

    public init(
        credibleScore: Double = 3.0,
        confidentScore: Double = 4.4,
        detector: OutfitDependencyDetector = OutfitDependencyDetector()
    ) {
        self.credibleScore = credibleScore
        self.confidentScore = confidentScore
        self.detector = detector
    }

    // MARK: The one entry point

    /// Copies a reference onto the active look.
    ///
    /// - Parameters:
    ///   - reference: the saved inspiration.
    ///   - scope: the whole formula, or one visible piece.
    ///   - outfit: the look the user is wearing right now. It is never mutated;
    ///     it comes back untouched on `ReferencePasteResult.originalOutfit`.
    ///   - closet: everything the user owns.
    ///   - now: injected for testability.
    public func paste(
        _ reference: StyleReference,
        scope: ReferencePasteScope = .wholeOutfit,
        into outfit: Outfit,
        from closet: [ClosetItem],
        now: Date = Date()
    ) -> ReferencePasteResult {
        switch scope {
        case .wholeOutfit:
            pasteWholeOutfit(reference, into: outfit, from: closet, now: now)
        case .singleIngredient(let ingredientID):
            pasteSinglePiece(reference, ingredientID: ingredientID, into: outfit, from: closet, now: now)
        }
    }

    // MARK: Whole outfit

    private func pasteWholeOutfit(
        _ reference: StyleReference,
        into outfit: Outfit,
        from closet: [ClosetItem],
        now: Date
    ) -> ReferencePasteResult {
        let palette = colourWords(in: reference)
        var placements: [ReferencePlacement] = []
        var gaps: [ReferenceGap] = []
        var mappings: [ReferenceClosetMapping] = []
        var layers: [OutfitLayer] = []
        var usedItemIDs: Set<UUID> = []
        var filledFamilies: Set<ReferenceRoleFamily> = []

        for ingredient in placeableIngredients(of: reference) {
            guard let role = ingredient.role else { continue }
            let decision = decide(
                for: ingredient,
                role: role,
                closet: closet,
                palette: palette,
                excluding: usedItemIDs
            )

            switch decision {
            case .place(let candidate, let confidence, let explanation):
                let layer = OutfitLayer(
                    slot: candidate.role.slot,
                    role: candidate.role,
                    itemID: candidate.item.id,
                    isRequired: ReferenceRoleFamily(candidate.role) != .accessory,
                    orderWithinSlot: layers.filter { $0.slot == candidate.role.slot }.count,
                    note: ingredient.description.value
                )
                layers.append(layer)
                usedItemIDs.insert(candidate.item.id)
                filledFamilies.formUnion(ReferenceRoleFamily(candidate.role).displacedFamilies)
                placements.append(
                    ReferencePlacement(
                        ingredientID: ingredient.id,
                        referenceRole: role,
                        placedRole: candidate.role,
                        itemID: candidate.item.id,
                        layerID: layer.id,
                        confidence: confidence,
                        explanation: explanation
                    )
                )
                mappings.append(
                    ReferenceClosetMapping(
                        ingredientID: ingredient.id,
                        closetItemID: candidate.item.id,
                        confidence: confidence,
                        explanation: explanation
                    )
                )

            case .gap(let gap):
                gaps.append(gap)
                mappings.append(
                    ReferenceClosetMapping(
                        ingredientID: ingredient.id,
                        closetItemID: nil,
                        confidence: .unknown,
                        explanation: gap.explanation
                    )
                )
            }
        }

        // Anything essential the reference is silent about stays as it was, so
        // the preview is a wearable starting point rather than a half-look.
        let gapFamilies = Set(gaps.map { ReferenceRoleFamily($0.referenceRole) })
        var carried: [ReferenceCarriedLayer] = []
        for layer in outfit.layers {
            guard let itemID = layer.itemID, !usedItemIDs.contains(itemID) else { continue }
            let family = ReferenceRoleFamily(layer.role)
            guard !filledFamilies.contains(family) else { continue }
            layers.append(layer)
            usedItemIDs.insert(itemID)
            filledFamilies.insert(family)
            let name = closet.first { $0.id == itemID }?.name ?? "the piece you had on"
            // Two different truths, and saying the wrong one would be a lie:
            // the reference was silent about this job, or it spoke and nothing
            // owned could answer.
            let explanation = gapFamilies.contains(family)
                ? "nothing you own carries this reference's \(family.displayName), so \(name) stayed on."
                : "this reference says nothing about your \(family.displayName), so \(name) stayed."
            carried.append(
                ReferenceCarriedLayer(
                    layerID: layer.id,
                    itemID: itemID,
                    role: layer.role,
                    explanation: explanation
                )
            )
        }

        let keptLayerIDs = Set(layers.map(\.id))
        var preview = Outfit(
            id: outfit.id,
            layers: layers,
            representation: outfit.representation,
            request: outfit.request,
            practicalNotes: outfit.practicalNotes.filter { note in
                note.layerID.map { keptLayerIDs.contains($0) } ?? true
            },
            status: .draft,
            referenceSourceID: reference.id,
            createdAt: outfit.createdAt
        )
        preview = detector.applying(to: preview, closet: closet, needsFootLayerForTheDay: nil)

        return ReferencePasteResult(
            referenceID: reference.id,
            scope: .wholeOutfit,
            originalOutfit: outfit,
            previewOutfit: preview,
            placements: placements,
            gaps: gaps,
            carriedLayers: carried,
            stylingNotes: stylingNotes(of: reference),
            mappings: mappings,
            structuralNotes: []
        )
    }

    // MARK: Single piece

    private func pasteSinglePiece(
        _ reference: StyleReference,
        ingredientID: UUID,
        into outfit: Outfit,
        from closet: [ClosetItem],
        now: Date
    ) -> ReferencePasteResult {
        let notes = stylingNotes(of: reference)

        guard
            let ingredient = reference.ingredients.first(where: { $0.id == ingredientID }),
            let role = ingredient.role
        else {
            return ReferencePasteResult(
                referenceID: reference.id,
                scope: .singleIngredient(ingredientID),
                originalOutfit: outfit,
                previewOutfit: outfit,
                placements: [],
                gaps: [],
                carriedLayers: [],
                stylingNotes: notes,
                mappings: [],
                structuralNotes: ["that idea is a styling note rather than a garment, so there is no piece to place."]
            )
        }

        let palette = colourWords(in: reference)
        let alreadyWorn = Set(outfit.itemIDs)
        let decision = decide(
            for: ingredient,
            role: role,
            closet: closet,
            palette: palette,
            excluding: alreadyWorn
        )

        switch decision {
        case .gap(let gap):
            return ReferencePasteResult(
                referenceID: reference.id,
                scope: .singleIngredient(ingredientID),
                originalOutfit: outfit,
                previewOutfit: outfit,
                placements: [],
                gaps: [gap],
                carriedLayers: [],
                stylingNotes: notes,
                mappings: [
                    ReferenceClosetMapping(
                        ingredientID: ingredient.id,
                        closetItemID: nil,
                        confidence: .unknown,
                        explanation: gap.explanation
                    )
                ],
                structuralNotes: []
            )

        case .place(let candidate, let confidence, let explanation):
            let placed = place(
                itemID: candidate.item.id,
                as: candidate.role,
                note: ingredient.description.value,
                into: outfit,
                from: closet
            )
            var preview = placed.outfit
            preview.referenceSourceID = reference.id
            preview = detector.applying(to: preview, closet: closet, needsFootLayerForTheDay: nil)
            let survivingLayerIDs = Set(preview.layers.map(\.id))

            let placement = ReferencePlacement(
                ingredientID: ingredient.id,
                referenceRole: role,
                placedRole: candidate.role,
                itemID: candidate.item.id,
                layerID: placed.layerID,
                confidence: confidence,
                explanation: explanation
            )

            return ReferencePasteResult(
                referenceID: reference.id,
                scope: .singleIngredient(ingredientID),
                originalOutfit: outfit,
                previewOutfit: preview,
                placements: [placement],
                gaps: [],
                carriedLayers: outfit.layers.compactMap { layer in
                    guard let itemID = layer.itemID, layer.id != placed.layerID,
                          survivingLayerIDs.contains(layer.id) else { return nil }
                    return ReferenceCarriedLayer(
                        layerID: layer.id,
                        itemID: itemID,
                        role: layer.role,
                        explanation: "kept from the look you had on."
                    )
                },
                stylingNotes: notes,
                mappings: [
                    ReferenceClosetMapping(
                        ingredientID: ingredient.id,
                        closetItemID: candidate.item.id,
                        confidence: confidence,
                        explanation: explanation
                    )
                ],
                structuralNotes: placed.structuralNotes
            )
        }
    }

    // MARK: - Accepting an offered substitute

    /// The user taking Lumii up on the substitute a gap offered.
    ///
    /// This is the only route by which a distant substitute reaches the look,
    /// and it exists because the alternative — quietly placing it — is exactly
    /// what the product forbids. The mapping it produces is user-confirmed,
    /// because the user is the one who confirmed it.
    ///
    /// Returns the result unchanged when the gap offers nothing, when the gap
    /// is not part of this result, or when the substitute is no longer owned.
    public func accepting(
        _ gap: ReferenceGap,
        in result: ReferencePasteResult,
        from closet: [ClosetItem]
    ) -> ReferencePasteResult {
        guard
            result.gaps.contains(where: { $0.ingredientID == gap.ingredientID }),
            let substituteID = gap.closestSubstituteItemID,
            let item = closet.first(where: { $0.id == substituteID })
        else { return result }

        let playedRole = item.canPlay(gap.referenceRole)
            ? gap.referenceRole
            : item.roles
                .filter { ReferenceRoleFamily($0) == ReferenceRoleFamily(gap.referenceRole) }
                .sorted { $0.rawValue < $1.rawValue }
                .first ?? gap.referenceRole

        let placed = place(
            itemID: item.id,
            as: playedRole,
            note: gap.suggestedSearch,
            into: result.previewOutfit,
            from: closet
        )
        var preview = placed.outfit
        preview.referenceSourceID = result.referenceID
        preview = detector.applying(to: preview, closet: closet, needsFootLayerForTheDay: nil)

        let explanation = "you chose \(item.name) as the stand-in for \"\(gap.suggestedSearch)\". lumii would not have put it on by itself."

        var mappings = result.mappings
        if let index = mappings.firstIndex(where: { $0.ingredientID == gap.ingredientID }) {
            mappings[index].confirm(closetItemID: item.id)
            mappings[index].explanation = explanation
        } else {
            var mapping = ReferenceClosetMapping(
                ingredientID: gap.ingredientID,
                confidence: .unknown,
                explanation: explanation
            )
            mapping.confirm(closetItemID: item.id)
            mappings.append(mapping)
        }

        return ReferencePasteResult(
            referenceID: result.referenceID,
            scope: result.scope,
            originalOutfit: result.originalOutfit,
            previewOutfit: preview,
            placements: result.placements + [
                ReferencePlacement(
                    ingredientID: gap.ingredientID,
                    referenceRole: gap.referenceRole,
                    placedRole: playedRole,
                    itemID: item.id,
                    layerID: placed.layerID,
                    confidence: .certain,
                    explanation: explanation
                )
            ],
            gaps: result.gaps.filter { $0.ingredientID != gap.ingredientID },
            carriedLayers: result.carriedLayers,
            stylingNotes: result.stylingNotes,
            mappings: mappings,
            structuralNotes: result.structuralNotes + placed.structuralNotes
        )
    }

    // MARK: - Placing one piece

    /// Puts one owned piece into the role it plays and leaves the rest of the
    /// look alone. Anything the piece displaces is named in `structuralNotes`
    /// rather than disappearing quietly.
    func place(
        itemID: UUID,
        as role: GarmentRole,
        note: String?,
        into outfit: Outfit,
        from closet: [ClosetItem]
    ) -> (outfit: Outfit, layerID: UUID, structuralNotes: [String]) {
        var preview = outfit
        var structural: [String] = []
        let family = ReferenceRoleFamily(role)
        let itemName = name(of: itemID, in: closet)
        let layerID: UUID

        if let existing = preview.layers.first(where: { $0.role == role }) {
            // The cleanest case: the look already has this exact job.
            preview.setItem(itemID, forLayerID: existing.id)
            layerID = existing.id
        } else if let sibling = preview.layers.first(where: {
            $0.isFilled && ReferenceRoleFamily($0.role) == family
        }) {
            // Same job, a different name for it.
            let replacement = OutfitLayer(
                slot: role.slot,
                role: role,
                itemID: itemID,
                isRequired: sibling.isRequired,
                orderWithinSlot: sibling.orderWithinSlot,
                note: note
            )
            let displacedName = name(of: sibling.itemID, in: closet)
            preview.removeLayer(id: sibling.id)
            preview.addLayer(replacement)
            layerID = replacement.id
            structural.append("\(itemName) goes on in place of \(displacedName).")
        } else {
            // A job the look does not have yet — a jacket over what is already
            // on. Anything this piece displaces is named out loud.
            let displaced = preview.layers.filter {
                $0.isFilled && family.displacedFamilies.contains(ReferenceRoleFamily($0.role))
            }
            for layer in displaced {
                structural.append("\(name(of: layer.itemID, in: closet)) comes off — \(itemName) does that job now.")
                preview.removeLayer(id: layer.id)
            }
            let added = OutfitLayer(
                slot: role.slot,
                role: role,
                itemID: itemID,
                isRequired: family != .accessory,
                orderWithinSlot: preview.layers(in: role.slot).count,
                note: note
            )
            preview.addLayer(added)
            layerID = added.id
        }

        let survivingLayerIDs = Set(preview.layers.map(\.id))
        preview.practicalNotes = preview.practicalNotes.filter { practicalNote in
            guard let noteLayerID = practicalNote.layerID else { return true }
            return survivingLayerIDs.contains(noteLayerID) && noteLayerID != layerID
        }
        return (preview, layerID, structural)
    }

    // MARK: Matching

    /// A closet item considered for one reference idea.
    struct Candidate {
        let item: ClosetItem
        /// The role this item would play — the reference's role when it can, a
        /// sibling role when it does the same job by another name.
        let role: GarmentRole
        let isExactRole: Bool
        let sharedWords: [String]
        let sharedColours: [String]
        let score: Double
    }

    private enum Decision {
        case place(Candidate, Confidence, String)
        case gap(ReferenceGap)
    }

    private func decide(
        for ingredient: StylingIngredient,
        role: GarmentRole,
        closet: [ClosetItem],
        palette: Set<String>,
        excluding excluded: Set<UUID>
    ) -> Decision {
        let phrase = ingredient.description.value
        let words = significantWords(in: phrase)
        let family = ReferenceRoleFamily(role)

        let considered = closet.filter { !excluded.contains($0.id) }
        let candidates = considered
            .compactMap { candidate(for: $0, role: role, family: family, words: words, palette: palette) }
            .sorted { $0.score > $1.score }

        let wearable = candidates.filter { $0.item.isWearableToday }
        guard let best = wearable.first else {
            // Nothing wearable. Say which of the two honest answers this is.
            if let unavailable = candidates.first {
                let why = unavailable.item.unavailabilityExplanation ?? "it is not wearable today"
                return .gap(
                    ReferenceGap(
                        ingredientID: ingredient.id,
                        referenceRole: role,
                        reason: .ownedButUnavailable(why),
                        closestSubstituteItemID: unavailable.item.id,
                        suggestedSearch: searchPhrase(for: phrase, role: role),
                        explanation: "\(unavailable.item.name) is the piece that would carry \"\(phrase)\", but \(why)."
                    )
                )
            }
            return .gap(
                ReferenceGap(
                    ingredientID: ingredient.id,
                    referenceRole: role,
                    reason: .nothingInThatRole,
                    closestSubstituteItemID: nil,
                    suggestedSearch: searchPhrase(for: phrase, role: role),
                    explanation: "you do not own anything that works as \(article(for: role.displayName)) \(role.displayName), so lumii has left \"\(phrase)\" out rather than putting something unrelated in its place."
                )
            )
        }

        guard best.score >= credibleScore else {
            return .gap(
                ReferenceGap(
                    ingredientID: ingredient.id,
                    referenceRole: role,
                    reason: .onlyADistantSubstitute,
                    closestSubstituteItemID: best.item.id,
                    suggestedSearch: searchPhrase(for: phrase, role: role),
                    explanation: "nothing you own reads as \"\(phrase)\". the closest \(family.displayName) you own is \(best.item.name) — lumii has not put it on for you, because it is a different piece."
                )
            )
        }

        // High confidence needs the role to actually match. A different piece
        // doing the same job is a credible starting point, never a certainty.
        let confidence: Confidence = (best.isExactRole && best.score >= confidentScore) ? .high : .medium
        return .place(best, confidence, explain(best, phrase: phrase, role: role, family: family, confidence: confidence))
    }

    private func candidate(
        for item: ClosetItem,
        role: GarmentRole,
        family: ReferenceRoleFamily,
        words: [String],
        palette: Set<String>
    ) -> Candidate? {
        let itemWords = Set(significantWords(in: item.name) + item.colors.flatMap { significantWords(in: $0.name) })

        let playableRole: GarmentRole?
        let isExact: Bool
        if item.canPlay(role) {
            playableRole = role
            isExact = true
        } else if let sibling = item.roles
            .filter({ ReferenceRoleFamily($0) == family })
            .sorted(by: { $0.rawValue < $1.rawValue })
            .first {
            playableRole = sibling
            isExact = false
        } else {
            playableRole = nil
            isExact = false
        }
        guard let playableRole else { return nil }

        let shared = words.filter { itemWords.contains($0) }
        let sharedColours = palette.filter { itemWords.contains($0) }.sorted()

        var score = isExact ? 3.0 : 1.0
        score += min(Double(shared.count) * 1.4, 2.8)
        score += sharedColours.isEmpty ? 0 : 1.0

        return Candidate(
            item: item,
            role: playableRole,
            isExactRole: isExact,
            sharedWords: shared,
            sharedColours: sharedColours,
            score: score
        )
    }

    private func explain(
        _ candidate: Candidate,
        phrase: String,
        role: GarmentRole,
        family: ReferenceRoleFamily,
        confidence: Confidence
    ) -> String {
        var reasons: [String] = []
        if candidate.isExactRole {
            reasons.append("it plays the same \(role.displayName) role")
        } else {
            reasons.append("it is the \(family.displayName) in your closet that does this job, as \(article(for: candidate.role.displayName)) \(candidate.role.displayName)")
        }
        if !candidate.sharedWords.isEmpty {
            reasons.append("it matches on \(list(candidate.sharedWords))")
        }
        if !candidate.sharedColours.isEmpty {
            reasons.append("it sits in the reference's \(list(candidate.sharedColours))")
        }
        let hedge = confidence >= .high ? "" : " this is a starting point, not a match for the exact piece in the picture."
        return "\(candidate.item.name) stands in for \"\(phrase)\" because \(list(reasons, conjunction: "and")).\(hedge)"
    }

    // MARK: Reading the reference

    private func placeableIngredients(of reference: StyleReference) -> [StylingIngredient] {
        reference.ingredients.filter { $0.role != nil }
    }

    private func stylingNotes(of reference: StyleReference) -> [ReferenceStylingNote] {
        reference.ingredients
            .filter { $0.role == nil }
            .map {
                ReferenceStylingNote(
                    ingredientID: $0.id,
                    kind: $0.kind,
                    text: $0.description.value,
                    confidence: $0.description.confidence
                )
            }
    }

    /// Colour words the reference itself talks about, taken from its colour
    /// relationship and its garment phrases.
    private func colourWords(in reference: StyleReference) -> Set<String> {
        var found: Set<String> = []
        for ingredient in reference.ingredients {
            for word in significantWords(in: ingredient.description.value)
            where ReferenceVocabulary.colourWords.contains(word) {
                found.insert(word)
            }
        }
        return found
    }

    // MARK: Words

    private func significantWords(in text: String) -> [String] {
        text
            .lowercased()
            .split(whereSeparator: { !$0.isLetter })
            .map(String.init)
            .filter { $0.count > 2 && !ReferenceVocabulary.stopWords.contains($0) }
    }

    private func searchPhrase(for phrase: String, role: GarmentRole) -> String {
        let trimmed = phrase.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? role.displayName : trimmed
    }

    private func name(of itemID: UUID?, in closet: [ClosetItem]) -> String {
        guard let itemID, let item = closet.first(where: { $0.id == itemID }) else {
            return "the piece you had on"
        }
        return item.name
    }

    private func article(for word: String) -> String {
        guard let first = word.lowercased().first else { return "a" }
        return "aeiou".contains(first) ? "an" : "a"
    }

    private func list(_ parts: [String], conjunction: String = "and") -> String {
        switch parts.count {
        case 0: return ""
        case 1: return parts[0]
        case 2: return "\(parts[0]) \(conjunction) \(parts[1])"
        default:
            return parts.dropLast().joined(separator: ", ") + " \(conjunction) " + (parts.last ?? "")
        }
    }
}
