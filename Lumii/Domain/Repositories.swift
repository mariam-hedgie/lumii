import Foundation

/// The closet, from the domain's point of view: something you can read and
/// write, with no opinion about files, databases, or platforms.
public protocol ClosetStoring: Sendable {
    func load() throws -> [ClosetItem]
    func save(_ items: [ClosetItem]) throws
}

/// Saved looks, same idea.
public protocol OutfitStoring: Sendable {
    func save(_ outfit: SavedOutfit) throws
}
