import Foundation

// MARK: - What a filter can be

/// One thing Search is filtering on.
///
/// Every case is something Lumii can decide from what it actually knows about a
/// garment — a category, a role, a colour it has recorded or that the user put
/// in the name, laundry state, a warmth band. Nothing here asks the closet a
/// question it cannot answer; readings Search cannot act on stay visible as
/// kept readings instead of quietly becoming filters.
public enum SearchFacetValue: Sendable, Equatable, Hashable {
    case category(ClosetCategory)
    case role(GarmentRole)
    /// A colour term, as the user would say it: "black", "cream", "olive".
    case colour(String)
    case availability(Availability)
    /// Available, in a wearable condition, and physically reachable.
    case wearableToday
    /// A warmth band read from a sentence about the day.
    case warmth(WarmthNeed)
    /// A word Search could not place in any vocabulary but which does appear in
    /// the name or note of at least one piece, so it is a useful text filter.
    case nameContains(String)

    /// The heading this facet sits under in the filter sheet.
    public var groupTitle: String {
        switch self {
        case .category: "Category"
        case .role: "Worn as"
        case .colour: "Colour"
        case .availability: "State"
        case .wearableToday: "State"
        case .warmth: "Warmth"
        case .nameContains: "Words"
        }
    }

    /// What the chip says when the facet is included.
    public var displayName: String {
        switch self {
        case .category(let category): category.displayName.lowercased()
        case .role(let role): role.displayName
        case .colour(let name): name
        case .availability(let availability): availability.displayName.lowercased()
        case .wearableToday: "wearable today"
        case .warmth(let need): need.chipName
        case .nameContains(let word): "\u{201C}\(word)\u{201D} in the name"
        }
    }

    /// The rule this facet applies, in plain language, so a filter never has to
    /// be taken on trust.
    public var ruleDescription: String {
        switch self {
        case .category(let category):
            "Pieces filed under \(category.displayName.lowercased())."
        case .role(let role):
            "Pieces you said can be worn as \(role.displayName)."
        case .colour(let name):
            "Pieces with \(name) recorded as a colour, or \(name) in the name or your note."
        case .availability(let availability):
            "Pieces marked \u{201C}\(availability.displayName)\u{201D}."
        case .wearableToday:
            "Pieces that are available, in a wearable condition, and within reach."
        case .warmth(let need):
            if let band = SearchFacetValue.warmthBand(for: need) {
                "Pieces at warmth \(band.lowerBound)\u{2013}\(band.upperBound) on Lumii's 0\u{2013}5 scale, which is what \u{201C}\(need.chipName)\u{201D} asks of one garment."
            } else {
                "A day that changes asks for layers rather than one warmth band."
            }
        case .nameContains(let word):
            "Pieces with \u{201C}\(word)\u{201D} in the name or in your note."
        }
    }

    /// The warmth a single garment can plausibly carry for a given need, on the
    /// 0–5 capture scale.
    ///
    /// Deliberately a band and not a threshold: `WarmthNeed.minimumOuterLayerWarmth`
    /// is a rule about the *outer layer* of a finished outfit, and applying it to
    /// every garment would throw away the tee that belongs under the coat.
    /// `variableNeedsLayers` returns nil — a changing day is a request for
    /// layers, not for a warmth band, and pretending otherwise would filter on a
    /// claim Lumii has not made.
    public static func warmthBand(for need: WarmthNeed) -> ClosedRange<Int>? {
        switch need {
        case .cold: 3...5
        case .cool: 2...5
        case .mild: 1...4
        case .warm: 0...2
        case .hot: 0...1
        case .variableNeedsLayers: nil
        }
    }
}

// MARK: - Where a filter came from

/// How a filter got into the search. Recorded rather than assumed, so the strip
/// of chips can be honest about which ones the user chose and which ones Lumii
/// read out of their sentence.
public enum SearchFacetOrigin: Sendable, Equatable, Hashable {
    /// The user tapped it in the filter sheet.
    case chosen
    /// Search read it out of the words the user typed, quoting them.
    case readFromText(quoted: String)

    public var isFromText: Bool {
        if case .readFromText = self { return true }
        return false
    }
}

// MARK: - A filter

/// One visible, removable filter.
///
/// `isExcluded` is what makes "something that isn't black" expressible without a
/// second parallel vocabulary: the same value, read the other way round.
public struct SearchFacet: Identifiable, Sendable, Equatable, Hashable {
    public let id: UUID
    public let value: SearchFacetValue
    public let isExcluded: Bool
    public let origin: SearchFacetOrigin

    public init(
        id: UUID = UUID(),
        value: SearchFacetValue,
        isExcluded: Bool = false,
        origin: SearchFacetOrigin = .chosen
    ) {
        self.id = id
        self.value = value
        self.isExcluded = isExcluded
        self.origin = origin
    }

    public var displayName: String {
        isExcluded ? "not \(value.displayName)" : value.displayName
    }

    /// Why this chip is here — quoting the user when it was read from their
    /// words, and naming the rule it applies either way.
    public var explanation: String {
        let rule = isExcluded
            ? "Pieces this does *not* describe. " + value.ruleDescription
            : value.ruleDescription
        switch origin {
        case .chosen:
            return "You chose this filter. \(rule)"
        case .readFromText(let quoted):
            return "Lumii read this from what you wrote: \u{201C}\(quoted)\u{201D}. \(rule)"
        }
    }

    public var accessibilityDescription: String {
        let source = origin.isFromText ? "read from your words" : "chosen by you"
        return "\(value.groupTitle) filter: \(displayName), \(source)"
    }

    /// The same facet with the include/exclude sense flipped, keeping its id so
    /// the chip does not jump position when the user changes their mind.
    public func toggledExclusion() -> SearchFacet {
        SearchFacet(id: id, value: value, isExcluded: !isExcluded, origin: origin)
    }
}
