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

/// Where the person's editable style system is kept.
///
/// It has existed as a type since Wave 1 and been read by the engine ever
/// since, but nothing ever wrote it down, so every launch started from an
/// empty one. A style system that resets is a data model rather than a feature.
///
/// `load()` distinguishes two things a naive implementation conflates: a store
/// with **nothing in it**, which is an ordinary first launch and returns an
/// empty system, and a store that **cannot be read**, which throws — because
/// silently handing back an empty system in that case discards somebody's work
/// and tells them it went fine.
public protocol StyleSystemStoring: Sendable {
    func load() throws -> PersonalStyleSystem
    func save(_ system: PersonalStyleSystem) throws
}
