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

/// The style system on disk, in the app's own container.
public struct LocalStyleSystemRepository: StyleSystemStoring {
    private let fileURL: URL

    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    public static func applicationDefault(fileManager: FileManager = .default) -> LocalStyleSystemRepository {
        let directory = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Lumii", isDirectory: true)
        return LocalStyleSystemRepository(fileURL: directory.appendingPathComponent("style-system.json"))
    }

    public func load() throws -> PersonalStyleSystem {
        // Never written is not the same as unreadable. The first is a first
        // launch; the second is somebody's work, and it must not be swallowed.
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return PersonalStyleSystem()
        }
        let data = try Data(contentsOf: fileURL)
        guard !data.isEmpty else { return PersonalStyleSystem() }
        return try JSONDecoder().decode(PersonalStyleSystem.self, from: data)
    }

    public func save(_ system: PersonalStyleSystem) throws {
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        let data = try JSONEncoder().encode(system)
        try data.write(to: fileURL, options: [.atomic, .completeFileProtection])
    }
}

/// A style-system store that never touches disk. Previews and tests.
public struct InMemoryStyleSystemStore: StyleSystemStoring {
    private final class Box: @unchecked Sendable {
        var system = PersonalStyleSystem()
    }

    private let box = Box()
    private let lock = NSLock()

    public init(system: PersonalStyleSystem = PersonalStyleSystem()) {
        box.system = system
    }

    public func load() throws -> PersonalStyleSystem {
        lock.withLock { box.system }
    }

    public func save(_ system: PersonalStyleSystem) throws {
        lock.withLock { box.system = system }
    }
}
