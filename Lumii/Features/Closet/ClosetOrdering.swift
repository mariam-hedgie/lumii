import Foundation

/// How the closet is ordered while browsing it.
///
/// This lives outside `ClosetView` on purpose. It is the one place where local
/// wardrobe memory turns into an order the person reads as a statement about
/// their own clothes, so it needs to be testable without a view.
///
/// Two rules run through every case:
///
/// 1. **Every comparison ends in a total order.** `sorted(by:)` is not stable in
///    Swift, so any case that leaves two pieces "equal" lets them swap places
///    between one render and the next. A closet that reshuffles under the
///    person's thumb reads as a bug in their data. Each case therefore falls
///    through to `addedAt` and finally to `id`.
/// 2. **"Never worn" is not "worn long ago."** A piece with no recorded wear has
///    no wear date to rank, so it is grouped rather than given a fake one. It
///    sorts to the end of *recently worn* and to the front of *not worn in a
///    while*, and never claims a date Lumii was never told.
public enum ClosetSort: String, Sendable, CaseIterable, Hashable {
    /// The order pieces were added, oldest first.
    case added
    case recentlyWorn
    case notWornInAWhile
    case mostWorn
    case favourites

    public static let `default` = ClosetSort.added

    public var displayName: String {
        switch self {
        case .added: "order you added them"
        case .recentlyWorn: "worn most recently"
        case .notWornInAWhile: "not worn in a while"
        case .mostWorn: "worn most often"
        case .favourites: "favourites first"
        }
    }

    public func apply(to pieces: [ClosetItem]) -> [ClosetItem] {
        pieces.sorted(by: precedes)
    }

    private func precedes(_ left: ClosetItem, _ right: ClosetItem) -> Bool {
        switch self {
        case .added:
            return byAddedAt(left, right)

        case .recentlyWorn:
            switch (left.lastWornAt, right.lastWornAt) {
            case let (l?, r?) where l != r: return l > r
            case (nil, .some): return false   // no recorded wear sorts last
            case (.some, nil): return true
            default: return byAddedAt(left, right)
            }

        case .notWornInAWhile:
            switch (left.lastWornAt, right.lastWornAt) {
            case let (l?, r?) where l != r: return l < r
            case (nil, .some): return true    // never worn is the furthest thing from recent
            case (.some, nil): return false
            default: return byAddedAt(left, right)
            }

        case .mostWorn:
            guard left.wearCount == right.wearCount else { return left.wearCount > right.wearCount }
            return byAddedAt(left, right)

        case .favourites:
            guard left.isFavourite == right.isFavourite else { return left.isFavourite }
            return byAddedAt(left, right)
        }
    }

    /// The final tie-break, so equal pieces still have exactly one order.
    private func byAddedAt(_ left: ClosetItem, _ right: ClosetItem) -> Bool {
        left.addedAt == right.addedAt
            ? left.id.uuidString < right.id.uuidString
            : left.addedAt < right.addedAt
    }
}

/// How the closet is laid out.
///
/// Wave 6 added the second mode. It is a choice rather than a replacement
/// because the two answer different questions: a list is better for "is my
/// grey coat clean", a wall of pictures is better for "what do I feel like
/// wearing". Neither is the fallback for the other.
public enum ClosetBrowsing: String, Sendable, CaseIterable, Codable, Hashable {
    /// Named rows with the availability sentence on the same line.
    case pieces
    /// A wall of garments, photographed where there is a photograph.
    case photos

    public var displayName: String {
        switch self {
        case .pieces: "as a list"
        case .photos: "as pictures"
        }
    }

    public var symbolName: String {
        switch self {
        case .pieces: "list.bullet"
        case .photos: "square.grid.2x2"
        }
    }

    public var other: ClosetBrowsing {
        switch self {
        case .pieces: .photos
        case .photos: .pieces
        }
    }

    /// What the control says. A toggle is labelled with what it will *do*, not
    /// with the state it is in — "as pictures" while showing a list, so nobody
    /// has to work out whether the label is a description or a promise.
    public var otherName: String { other.displayName }
    public var otherSymbolName: String { other.symbolName }
}
