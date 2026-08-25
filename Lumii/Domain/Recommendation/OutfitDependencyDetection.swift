import Foundation

// MARK: - Reading construction off an item

public extension ClosetItem {
    var neckline: Neckline? { attributes.neckline?.value }
    var backExposure: BackExposure? { attributes.backExposure?.value }
    var footConstruction: FootConstruction? { attributes.footConstruction?.value }
    var opacity: Opacity? { attributes.opacity?.value }
}

// MARK: - Detection

/// Raises the outfit's dependency edges from what the garments actually are.
///
/// The three rules here are the ones the domain already knows how to resolve:
/// exposed everyday bra straps, a sheer piece needing an underlayer, and shoes
/// that need socks for a real day. Each fires only from a construction or
/// opacity attribute that is genuinely present.
///
/// The governing rule for uncertainty: **an absent attribute raises nothing.**
/// A present-but-uncertain attribute raises the dependency with an explicitly
/// `unknown` resolution, so the user sees that Lumii noticed and that Lumii is
/// not sure — it never becomes an outstanding problem on the strength of a guess.
public struct OutfitDependencyDetector: Sendable {
    /// Confidence at or above which a derived attribute is treated as a real
    /// question rather than a flagged maybe.
    public let actionableConfidence: Confidence

    public init(actionableConfidence: Confidence = .high) {
        self.actionableConfidence = actionableConfidence
    }

    /// Dependencies raised by the garments filling this outfit's layers.
    ///
    /// - Parameters:
    ///   - outfit: the assembled look.
    ///   - closet: the items, for looking up what each layer is wearing.
    ///   - needsFootLayerForTheDay: whether the day is genuinely long enough or
    ///     walking enough that closed shoes want socks. Nil means Lumii does not
    ///     know how long the day is, and the rule stays quiet.
    public func dependencies(
        for outfit: Outfit,
        closet: [ClosetItem],
        needsFootLayerForTheDay: Bool?
    ) -> [OutfitDependency] {
        let itemsByID = Dictionary(closet.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var raised: [OutfitDependency] = []

        for layer in outfit.layers {
            guard let itemID = layer.itemID, let item = itemsByID[itemID] else { continue }

            if let dependency = braStrapDependency(layer: layer, item: item) {
                raised.append(dependency)
            }
            if let dependency = underlayerDependency(layer: layer, item: item) {
                raised.append(dependency)
            }
            if let dependency = footLayerDependency(layer: layer, item: item, needsFootLayerForTheDay: needsFootLayerForTheDay) {
                raised.append(dependency)
            }
        }

        return raised
    }

    /// Convenience: the outfit with its detected dependencies attached and
    /// resolved against the pieces already in the look.
    public func applying(
        to outfit: Outfit,
        closet: [ClosetItem],
        needsFootLayerForTheDay: Bool?
    ) -> Outfit {
        var result = outfit
        for dependency in dependencies(for: outfit, closet: closet, needsFootLayerForTheDay: needsFootLayerForTheDay) {
            result.addDependency(dependency)
        }
        result.resolveDependencies(using: closet)
        return result
    }

    // MARK: Rules

    /// A neckline or back that leaves everyday bra straps on show.
    private func braStrapDependency(layer: OutfitLayer, item: ClosetItem) -> OutfitDependency? {
        // Only a garment worn on the upper body can raise this; a skirt with an
        // unknown "neckline" attribute is not a strap problem.
        guard layer.slot == .mainGarment || layer.slot == .functionalLayer else { return nil }

        let neckline = item.attributes.neckline
        let back = item.attributes.backExposure

        let necklineExposes = neckline.map { $0.value.exposesEverydayBraStraps } ?? false
        let backExposes = back.map { $0.value.exposesBraBand } ?? false
        guard necklineExposes || backExposes else { return nil }

        var descriptions: [String] = []
        var evidence: [AttributeCertainty] = []
        if necklineExposes, let neckline {
            descriptions.append("The \(neckline.value.displayName) on \(item.name)")
            evidence.append(.init(isUserConfirmed: neckline.isUserConfirmed, confidence: neckline.confidence))
        }
        if backExposes, let back {
            descriptions.append(
                necklineExposes
                    ? "the \(back.value.displayName)"
                    : "The \(back.value.displayName) on \(item.name)"
            )
            evidence.append(.init(isUserConfirmed: back.isUserConfirmed, confidence: back.confidence))
        }

        var dependency = OutfitDependency.exposedBraStraps(
            sourceLayerID: layer.id,
            necklineDescription: descriptions.joined(separator: " and ")
        )
        dependency = restamped(dependency, key: "braStraps", layerID: layer.id, itemID: item.id)
        return flaggingUncertainty(dependency, evidence: evidence, about: "how \(item.name) is cut")
    }

    /// A piece sheer enough that what is underneath reads through.
    private func underlayerDependency(layer: OutfitLayer, item: ClosetItem) -> OutfitDependency? {
        guard layer.slot == .mainGarment else { return nil }
        guard let opacity = item.attributes.opacity, opacity.value.showsWhatIsUnderneath else { return nil }

        var dependency = OutfitDependency.needsUnderlayer(sourceLayerID: layer.id, itemName: item.name)
        dependency = restamped(dependency, key: "underlayer", layerID: layer.id, itemID: item.id)
        return flaggingUncertainty(
            dependency,
            evidence: [.init(isUserConfirmed: opacity.isUserConfirmed, confidence: opacity.confidence)],
            about: "how sheer \(item.name) is"
        )
    }

    /// Shoes that want socks or hosiery for the day the user described.
    private func footLayerDependency(
        layer: OutfitLayer,
        item: ClosetItem,
        needsFootLayerForTheDay: Bool?
    ) -> OutfitDependency? {
        guard layer.slot == .footSystem, layer.role == .shoes else { return nil }
        guard let construction = item.attributes.footConstruction, construction.value.wantsFootLayerForALongDay else { return nil }
        // Lumii does not know how long the day is, so it does not claim the
        // shoes need socks for it.
        guard let needsFootLayerForTheDay, needsFootLayerForTheDay else { return nil }

        var dependency = OutfitDependency.needsFootLayer(sourceLayerID: layer.id, itemName: item.name)
        dependency = restamped(dependency, key: "footLayer", layerID: layer.id, itemID: item.id)
        return flaggingUncertainty(
            dependency,
            evidence: [.init(isUserConfirmed: construction.isUserConfirmed, confidence: construction.confidence)],
            about: "how \(item.name) is built"
        )
    }

    // MARK: Uncertainty

    /// The confirmation state behind one attribute a rule fired on.
    private struct AttributeCertainty {
        let isUserConfirmed: Bool
        let confidence: Confidence
    }

    private func flaggingUncertainty(
        _ dependency: OutfitDependency,
        evidence: [AttributeCertainty],
        about subject: String
    ) -> OutfitDependency {
        let isActionable = evidence.allSatisfy { $0.isUserConfirmed || $0.confidence >= actionableConfidence }
        guard !isActionable else { return dependency }

        return OutfitDependency(
            id: dependency.id,
            sourceLayerID: dependency.sourceLayerID,
            kind: dependency.kind,
            satisfyingRoles: dependency.satisfyingRoles,
            relatedLayerID: dependency.relatedLayerID,
            explanation: dependency.explanation,
            options: dependency.options,
            resolution: .unknown(reason: "Lumii is not certain about \(subject) — confirm it and this becomes a real question.")
        )
    }

    /// Re-mints a well-known dependency with a deterministic identifier, so the
    /// same closet and request produce a byte-identical graph every time.
    private func restamped(
        _ dependency: OutfitDependency,
        key: String,
        layerID: UUID,
        itemID: UUID
    ) -> OutfitDependency {
        OutfitDependency(
            id: StableID.make("dependency", key, layerID.uuidString, itemID.uuidString),
            sourceLayerID: dependency.sourceLayerID,
            kind: dependency.kind,
            satisfyingRoles: dependency.satisfyingRoles,
            relatedLayerID: dependency.relatedLayerID,
            explanation: dependency.explanation,
            options: dependency.options,
            resolution: dependency.resolution
        )
    }
}

