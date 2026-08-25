import Foundation

/// Lookbooks and references on disk: one local JSON file, written with complete
/// file protection, never leaving the device.
public struct LocalLookbookRepository: LookbookStoring {
    public let fileURL: URL

    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    public static func applicationDefault(fileManager: FileManager = .default) -> LocalLookbookRepository {
        let directory = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Lumii", isDirectory: true)
        return LocalLookbookRepository(fileURL: directory.appendingPathComponent("lookbooks.json"))
    }

    public func load() throws -> LookbookLibrary {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return LookbookLibrary()
        }
        return try JSONDecoder().decode(LookbookLibrary.self, from: Data(contentsOf: fileURL))
    }

    public func save(_ library: LookbookLibrary) throws {
        let directory = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(library)
        try data.write(to: fileURL, options: [.atomic, .completeFileProtection])
    }
}

/// A library that stays in memory. Previews and tests only — it touches nothing
/// on disk and nothing of the user's.
public final class InMemoryLookbookStore: LookbookStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var library: LookbookLibrary

    public init(library: LookbookLibrary = LookbookLibrary()) {
        self.library = library
    }

    public func load() throws -> LookbookLibrary {
        lock.withLock { library }
    }

    public func save(_ library: LookbookLibrary) throws {
        lock.withLock { self.library = library }
    }
}

/// The image files behind references the user added from their own photos.
///
/// The domain never carries image data — a `LocalImageReference` is a relative
/// path — so something has to own the bytes. This does, in one directory inside
/// the app's own container, with complete file protection, and never anywhere
/// else. No image is uploaded, shared, or analysed for people: the Lookbook
/// feature stores the picture and reads only what the user typed about it.
public struct LocalReferenceMediaStore: Sendable {
    /// The directory reference images live in.
    public let directory: URL

    public init(directory: URL) {
        self.directory = directory
    }

    public static func applicationDefault(fileManager: FileManager = .default) -> LocalReferenceMediaStore {
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Lumii", isDirectory: true)
            .appendingPathComponent("media", isDirectory: true)
            .appendingPathComponent("references", isDirectory: true)
        return LocalReferenceMediaStore(directory: base)
    }

    /// Writes image bytes into the store and returns the domain reference to
    /// them. `relativePath` is relative to `directory`, so the record stays
    /// portable if the container path changes underneath it.
    public func write(
        _ data: Data,
        fileExtension: String = "jpg",
        capturedAt: Date? = nil
    ) throws -> LocalImageReference {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let safeExtension = fileExtension.isEmpty ? "jpg" : fileExtension
        let name = "\(UUID().uuidString).\(safeExtension)"
        try data.write(to: directory.appendingPathComponent(name), options: [.atomic, .completeFileProtection])
        return LocalImageReference(relativePath: name, kind: .front, capturedAt: capturedAt)
    }

    /// The bytes behind a reference, or nil when the file is no longer there —
    /// which is a state the UI has to show honestly rather than crash on.
    public func data(for reference: LocalImageReference) -> Data? {
        try? Data(contentsOf: url(for: reference))
    }

    public func url(for reference: LocalImageReference) -> URL {
        directory.appendingPathComponent(reference.relativePath)
    }

    /// Deletes the file behind a reference. Missing is success: the goal state
    /// is "not on this device".
    public func delete(_ reference: LocalImageReference) {
        try? FileManager.default.removeItem(at: url(for: reference))
    }
}
