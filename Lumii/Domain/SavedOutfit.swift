import Foundation

/// A look the user kept.
///
/// The flat item list is the Slice-1 record that Today and the local store
/// round-trip. `graph` carries the full dependency graph when there is one, so
/// a saved look can be reopened with its foundation decisions and explanations
/// intact rather than as an anonymous list of ids.
public struct SavedOutfit: Identifiable, Sendable, Codable, Equatable, Hashable {
    public let id: UUID
    /// Exactly what the user asked for. Preserved verbatim.
    public let originalRequest: String
    public let itemIDs: [UUID]
    public let savedAt: Date
    /// The full graph, when the look was built as one.
    public var graph: Outfit?

    public init(
        id: UUID = UUID(),
        originalRequest: String,
        itemIDs: [UUID],
        savedAt: Date,
        graph: Outfit? = nil
    ) {
        self.id = id
        self.originalRequest = originalRequest
        self.itemIDs = itemIDs
        self.savedAt = savedAt
        self.graph = graph
    }

    /// Builds the record from a complete outfit, keeping both views in step.
    public init(outfit: Outfit, savedAt: Date = Date()) {
        self.id = outfit.id
        self.originalRequest = outfit.request?.originalText ?? ""
        self.itemIDs = outfit.itemIDs
        self.savedAt = savedAt
        var stored = outfit
        stored.markSaved(at: savedAt)
        self.graph = stored
    }
}
