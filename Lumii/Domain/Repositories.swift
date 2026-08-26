import Foundation

/// The closet, from the domain's point of view: something you can read and
/// write, with no opinion about files, databases, or platforms.
public protocol ClosetStoring: Sendable {
    func load() throws -> [ClosetItem]
    func save(_ items: [ClosetItem]) throws

    /// Whether a closet has ever been written here.
    ///
    /// "No closet yet" and "a closet the person emptied" both `load()` as an
    /// empty array, but they mean opposite things: the first should offer the
    /// sample, the second must stay empty or the deletions look undone.
    var hasStoredCloset: Bool { get }
}

/// Saved looks, same idea.
public protocol OutfitStoring: Sendable {
    func save(_ outfit: SavedOutfit) throws
}
