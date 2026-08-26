import Foundation

/// The closet on disk: one local JSON file, written with complete file
/// protection, never leaving the device.
public struct LocalClosetRepository: ClosetStoring {
    public let fileURL: URL

    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    public static func applicationDefault(fileManager: FileManager = .default) -> LocalClosetRepository {
        let directory = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Lumii", isDirectory: true)
        return LocalClosetRepository(fileURL: directory.appendingPathComponent("closet.json"))
    }

    /// A closet file exists once anything has been saved — including an
    /// explicit "remove everything", which writes an empty array.
    public var hasStoredCloset: Bool {
        FileManager.default.fileExists(atPath: fileURL.path)
    }

    public func load() throws -> [ClosetItem] {
        guard hasStoredCloset else {
            return []
        }

        return try JSONDecoder().decode([ClosetItem].self, from: Data(contentsOf: fileURL))
    }

    public func save(_ items: [ClosetItem]) throws {
        let directory = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(items)
        try data.write(to: fileURL, options: [.atomic, .completeFileProtection])
    }
}

/// Saved looks on disk, appended to a single local file.
public struct LocalOutfitRepository: OutfitStoring {
    public let fileURL: URL

    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    public static func applicationDefault(fileManager: FileManager = .default) -> LocalOutfitRepository {
        let directory = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Lumii", isDirectory: true)
        return LocalOutfitRepository(fileURL: directory.appendingPathComponent("outfits.json"))
    }

    public func load() throws -> [SavedOutfit] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return []
        }

        return try JSONDecoder().decode([SavedOutfit].self, from: Data(contentsOf: fileURL))
    }

    public func save(_ outfit: SavedOutfit) throws {
        let directory = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let existing = try load()
        let data = try JSONEncoder().encode(existing + [outfit])
        try data.write(to: fileURL, options: [.atomic, .completeFileProtection])
    }

    /// Reflections are stored separately from outfit snapshots. The missing
    /// sibling file is the safe migration path for existing saved looks.
    public func loadFeedback() throws -> FeedbackLedger {
        guard FileManager.default.fileExists(atPath: feedbackFileURL.path) else {
            return FeedbackLedger()
        }
        return try JSONDecoder().decode(FeedbackLedger.self, from: Data(contentsOf: feedbackFileURL))
    }

    public func saveFeedback(_ feedback: FeedbackLedger) throws {
        let directory = feedbackFileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(feedback)
        try data.write(to: feedbackFileURL, options: [.atomic, .completeFileProtection])
    }

    private var feedbackFileURL: URL {
        fileURL.deletingLastPathComponent().appendingPathComponent("outfit-feedback.json")
    }
}
