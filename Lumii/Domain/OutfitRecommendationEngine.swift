import Foundation

/// One proposed look, with the reasons that produced it.
///
/// `items` is the ordered wearing sequence. `reasons` and `caveats` are not
/// decoration: the product rule is that every recommendation carries the reason
/// it was made, traceable to a rule or a user-approved input.
public struct OutfitRecommendation: Sendable, Equatable {
    /// Chosen items, in the order they go on.
    public let items: [ClosetItem]
    /// Plain-language reasons, one per decision that mattered.
    public let reasons: [String]
    /// Honest caveats, including what Lumii could not determine.
    public let caveats: [PracticalNote]

    public init(items: [ClosetItem], reasons: [String] = [], caveats: [PracticalNote] = []) {
        self.items = items
        self.reasons = reasons
        self.caveats = caveats
    }

    /// The recommendation as a dependency graph, ready to edit on a canvas.
    public func outfit(
        for request: StyleRequest? = nil,
        representation: OutfitRepresentation = .flatLay,
        createdAt: Date = Date()
    ) -> Outfit {
        var slotCounters: [OutfitLayerSlot: Int] = [:]
        let layers = items.map { item -> OutfitLayer in
            let slot = item.category.defaultSlot
            let order = slotCounters[slot, default: 0]
            slotCounters[slot] = order + 1
            return OutfitLayer(
                slot: slot,
                role: item.roles.sorted(by: { $0.rawValue < $1.rawValue }).first ?? .shirt,
                itemID: item.id,
                orderWithinSlot: order
            )
        }

        return Outfit(
            layers: layers,
            representation: representation,
            request: request,
            practicalNotes: caveats,
            status: .proposed,
            createdAt: createdAt
        )
    }
}

/// The deterministic Slice-1 outfit builder.
///
/// Deliberately boring and fully explainable. It is the fallback that must keep
/// working when the on-device language model is unavailable, so it uses nothing
/// but the closet, availability, and the requirements handed to it.
public struct OutfitRecommendationEngine: Sendable {
    public init() {}

    /// Builds one complete look, or returns nil when the closet cannot make one.
    ///
    /// Returning nil rather than a partial outfit is the point: a look missing
    /// its shoes is not a smaller answer, it is a wrong one.
    public func recommend(
        from items: [ClosetItem],
        for requirements: OutfitRequirements
    ) -> OutfitRecommendation? {
        let wearable = items.wearableToday()

        guard
            let top = firstWearableItem(in: wearable, for: .top),
            let bottom = firstWearableItem(in: wearable, for: .bottom)
        else {
            return nil
        }

        var outfit = [top, bottom]
        var reasons = ["\(top.name) and \(bottom.name) are clean and ready."]

        if requirements.needsWarmLayer {
            guard let layer = firstWearableItem(in: wearable, for: .layer) else {
                return nil
            }
            outfit.append(layer)
            reasons.append("\(layer.name) is your layer for the temperature you described.")
        }

        if requirements.requiresShoes {
            guard let shoes = firstWearableItem(in: wearable, for: .shoes) else {
                return nil
            }
            outfit.append(shoes)
            reasons.append("\(shoes.name) finishes it.")
        }

        return OutfitRecommendation(
            items: outfit,
            reasons: reasons,
            caveats: caveats(for: outfit, requirements: requirements, closet: items)
        )
    }

    /// Items that could take a role in this look, best first — the shortlist
    /// behind a Swap tray.
    public func alternatives(
        to item: ClosetItem,
        in closet: [ClosetItem],
        for requirements: OutfitRequirements
    ) -> [ClosetItem] {
        closet
            .wearableToday()
            .filter { $0.id != item.id && !$0.roles.isDisjoint(with: item.roles) }
            .sorted { $0.name < $1.name }
    }

    private func firstWearableItem(in items: [ClosetItem], for category: ClosetCategory) -> ClosetItem? {
        items.first { $0.category == category }
    }

    /// Honest caveats, including "Lumii does not know". Never invents a fit,
    /// material, body, or weather claim.
    private func caveats(
        for outfit: [ClosetItem],
        requirements: OutfitRequirements,
        closet: [ClosetItem]
    ) -> [PracticalNote] {
        var notes: [PracticalNote] = []

        if requirements.needsWarmLayer,
           let layer = outfit.first(where: { $0.category == .layer }),
           let warmth = layer.warmthAttribute,
           warmth.value < requirements.minimumOuterLayerWarmth {
            notes.append(
                PracticalNote(
                    kind: .weather,
                    text: "\(layer.name) may not be warm enough on its own for the day you described.",
                    confidence: warmth.isUserConfirmed ? .high : .low
                )
            )
        }

        let unknownWarmth = outfit.filter { $0.attributes.warmth == nil }
        if !unknownWarmth.isEmpty {
            notes.append(
                PracticalNote(
                    kind: .weather,
                    text: "Lumii does not know how warm \(unknownWarmth.map(\.name).joined(separator: " or ")) is yet.",
                    confidence: .unknown
                )
            )
        }

        // Something the user would otherwise have reached for, skipped for a
        // reason worth saying out loud.
        let skipped = closet.unavailableToday().filter { entry in
            requirements.requiredCategories.contains(entry.item.category)
        }
        if let first = skipped.first {
            notes.append(
                PracticalNote(
                    kind: .care,
                    text: "\(first.item.name) is not in this look because \(first.reason).",
                    confidence: .certain
                )
            )
        }

        return notes
    }
}
