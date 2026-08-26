import Foundation

/// Whether an item can realistically be worn right now, and why not when it
/// cannot. Laundry state is a first-class styling constraint, not a footnote.
public enum Availability: String, Sendable, CaseIterable, Codable, Equatable, Hashable {
    /// Ready to wear.
    case clean
    /// Worn once and fine to wear again — most jeans, most knitwear.
    case wornButRewearable
    /// In the hamper.
    case laundry
    /// Washed, not dry yet.
    case drying
    /// With a tailor.
    case tailoring
    /// Waiting on or undergoing a repair.
    case repair
    /// Lent to someone.
    case lent
    /// In a suitcase for a trip.
    case packed
    /// In off-season or long-term storage.
    case stored
    /// Listed for resale.
    case listed
    /// Given away.
    case donated
    /// Cannot be found.
    case lost
    /// Unavailable for a reason that does not fit the others.
    case unavailable

    public var displayName: String {
        switch self {
        case .clean: "clean"
        case .wornButRewearable: "worn, still fine"
        case .laundry: "in the laundry"
        case .drying: "drying"
        case .tailoring: "at the tailor"
        case .repair: "being repaired"
        case .lent: "lent out"
        case .packed: "packed"
        case .stored: "in storage"
        case .listed: "listed for resale"
        case .donated: "donated"
        case .lost: "lost"
        case .unavailable: "unavailable"
        }
    }

    /// Can this be put on today without any intervening step?
    ///
    /// The single rule the recommendation engine filters on. Anything requiring
    /// a wash, a trip, a tailor, or another person is not wearable today.
    public var isWearableToday: Bool {
        switch self {
        case .clean, .wornButRewearable: true
        case .laundry, .drying, .tailoring, .repair, .lent, .packed,
             .stored, .listed, .donated, .lost, .unavailable: false
        }
    }

    /// Is the item still part of the wardrobe at all?
    ///
    /// Distinguishes "not today" from "gone". Something in the laundry still
    /// counts for closet-gap and packing reasoning; something donated does not.
    public var isStillOwned: Bool {
        switch self {
        case .clean, .wornButRewearable, .laundry, .drying, .tailoring,
             .repair, .lent, .packed, .stored, .listed: true
        case .donated, .lost, .unavailable: false
        }
    }

    /// Will this become wearable again on its own, given time?
    ///
    /// Used to say "your cream cardigan is drying" instead of silently omitting
    /// it, which is the difference between an explanation and a shrug.
    public var becomesAvailableAgain: Bool {
        switch self {
        case .laundry, .drying, .tailoring, .repair, .lent, .packed, .stored: true
        case .clean, .wornButRewearable, .listed, .donated, .lost, .unavailable: false
        }
    }

    /// Plain-language reason to show when an item is skipped.
    public var unavailabilityExplanation: String? {
        switch self {
        case .clean, .wornButRewearable: nil
        case .laundry: "it is in the laundry"
        case .drying: "it is still drying"
        case .tailoring: "it is at the tailor"
        case .repair: "it is waiting on a repair"
        case .lent: "you have lent it out"
        case .packed: "it is packed"
        case .stored: "it is in storage"
        case .listed: "it is listed for resale"
        case .donated: "you donated it"
        case .lost: "it is missing"
        case .unavailable: "it is not available"
        }
    }

    /// The states worth offering during capture. The rest are reached from the
    /// item's own care and wardrobe-operations surfaces.
    public static let captureChoices: [Availability] = [
        .clean, .wornButRewearable, .laundry, .drying, .packed, .stored, .unavailable
    ]
}

// MARK: - Availability filtering

public extension Collection where Element == ClosetItem {
    /// Items that can genuinely be worn today: available, in a wearable
    /// condition, and physically reachable.
    ///
    /// Condition matters as much as laundry state — a coat that needs a repair
    /// is not a credible recommendation just because it is clean.
    func wearableToday() -> [ClosetItem] {
        filter(\.isWearableToday)
    }

    /// Items still in the wardrobe, whatever today's state.
    func stillOwned() -> [ClosetItem] {
        filter { $0.availability.isStillOwned }
    }

    /// Wearable items that can fill a given role.
    func wearableToday(playing role: GarmentRole) -> [ClosetItem] {
        wearableToday().filter { $0.roles.contains(role) }
    }

    /// Wearable items filed under a category.
    func wearableToday(in category: ClosetCategory) -> [ClosetItem] {
        wearableToday().filter { $0.category == category }
    }

    /// Items excluded today, each with the plain-language reason, so a surface
    /// can say "your cardigan is drying" rather than pretending it is not there.
    func unavailableToday() -> [(item: ClosetItem, reason: String)] {
        compactMap { item in
            guard !item.isWearableToday, let reason = item.unavailabilityExplanation else { return nil }
            return (item, reason)
        }
    }
}
