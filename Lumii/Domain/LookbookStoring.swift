import Foundation

/// Everything the Lookbook feature owns, in one value.
///
/// Lookbooks and references travel together because they refer to each other:
/// a lookbook holds reference ids, and a reference is only meaningful next to
/// the collection it was filed in. Reading or writing one without the other is
/// how dangling ids happen.
public struct LookbookLibrary: Sendable, Equatable, Codable, Hashable {
    public var lookbooks: [Lookbook]
    public var references: [StyleReference]

    public init(lookbooks: [Lookbook] = [], references: [StyleReference] = []) {
        self.lookbooks = lookbooks
        self.references = references
    }

    public var isEmpty: Bool { lookbooks.isEmpty && references.isEmpty }

    public func reference(id: UUID) -> StyleReference? {
        references.first { $0.id == id }
    }

    public func lookbook(id: UUID) -> Lookbook? {
        lookbooks.first { $0.id == id }
    }

    /// The references filed in a lookbook, in the order it lists them.
    public func references(in lookbook: Lookbook) -> [StyleReference] {
        lookbook.referenceIDs.compactMap { id in references.first { $0.id == id } }
    }

    /// The lookbooks a reference has been filed into.
    public func lookbooks(containing referenceID: UUID) -> [Lookbook] {
        lookbooks.filter { $0.referenceIDs.contains(referenceID) }
    }

    /// Insert or replace, by id. Insert-or-update rather than append, so a
    /// second save of the same record never duplicates it.
    public mutating func upsert(_ reference: StyleReference) {
        if let index = references.firstIndex(where: { $0.id == reference.id }) {
            references[index] = reference
        } else {
            references.append(reference)
        }
    }

    public mutating func upsert(_ lookbook: Lookbook) {
        if let index = lookbooks.firstIndex(where: { $0.id == lookbook.id }) {
            lookbooks[index] = lookbook
        } else {
            lookbooks.append(lookbook)
        }
    }

    /// Removes a reference and every mention of it, so no lookbook is left
    /// pointing at something that no longer exists.
    public mutating func removeReference(id: UUID) {
        references.removeAll { $0.id == id }
        for index in lookbooks.indices {
            lookbooks[index].referenceIDs.removeAll { $0 == id }
        }
    }

    public mutating func removeLookbook(id: UUID) {
        lookbooks.removeAll { $0.id == id }
    }

    /// Files a reference into a lookbook, creating neither if either is missing.
    @discardableResult
    public mutating func file(referenceID: UUID, into lookbookID: UUID) -> Bool {
        guard references.contains(where: { $0.id == referenceID }),
              let index = lookbooks.firstIndex(where: { $0.id == lookbookID })
        else { return false }
        lookbooks[index].add(referenceID: referenceID)
        return true
    }

    /// Merges records this library does not already have. Used when a shared
    /// in-memory model and the on-disk library have to be reconciled without
    /// either one duplicating the other.
    public mutating func merge(_ other: LookbookLibrary) {
        for reference in other.references where !references.contains(where: { $0.id == reference.id }) {
            references.append(reference)
        }
        for lookbook in other.lookbooks where !lookbooks.contains(where: { $0.id == lookbook.id }) {
            lookbooks.append(lookbook)
        }
    }
}

/// Lookbooks and references, from the domain's point of view: something you can
/// read and write, with no opinion about files, databases, or platforms.
public protocol LookbookStoring: Sendable {
    func load() throws -> LookbookLibrary
    func save(_ library: LookbookLibrary) throws
}
