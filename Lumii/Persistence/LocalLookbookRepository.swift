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

/// The image files behind everything Lumii keeps a picture of.
///
/// The domain never carries image data — a `LocalImageReference` is a relative
/// path — so something has to own the bytes. This does, inside the app's own
/// container, with complete file protection, and never anywhere else. Nothing
/// here is uploaded, shared, or analysed for people.
///
/// **Two stores, not one.** A garment photograph and a reference image someone
/// clipped are different things with different lifecycles: deleting a garment
/// must take its photograph with it, and must not reach into a lookbook. They
/// get separate directories so a bug in one cannot delete the other.
///
/// Complete file protection matters more here than the word "media" suggests.
/// A garment photograph is a picture of the inside of somebody's home, and on
/// a locked phone it should be unreadable — `ClosetBrowsingTests` asserts the
/// protection class rather than trusting the write options to stay correct.
public struct LocalMediaStore: Sendable, GarmentMediaStoring {
    /// The directory these images live in.
    public let directory: URL

    public init(directory: URL) {
        self.directory = directory
    }

    private static func applicationDirectory(
        named name: String,
        fileManager: FileManager
    ) -> LocalMediaStore {
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Lumii", isDirectory: true)
            .appendingPathComponent("media", isDirectory: true)
            .appendingPathComponent(name, isDirectory: true)
        return LocalMediaStore(directory: base)
    }

    /// Reference images a person clipped into a lookbook.
    public static func references(fileManager: FileManager = .default) -> LocalMediaStore {
        applicationDirectory(named: "references", fileManager: fileManager)
    }

    /// Photographs of the person's own garments.
    public static func garments(fileManager: FileManager = .default) -> LocalMediaStore {
        applicationDirectory(named: "garments", fileManager: fileManager)
    }

    /// Writes image bytes into the store and returns the domain reference to
    /// them. `relativePath` is a bare filename, relative to `directory`, so the
    /// record stays portable if the container path changes underneath it — and
    /// so a stored path can never point outside the store.
    /// How every image in Lumii is written.
    ///
    /// Named rather than inlined so a test can assert it, because the thing it
    /// guarantees cannot be observed where Lumii is verified: **the iOS
    /// Simulator does not implement data protection.** It reports
    /// `completeUntilFirstUserAuthentication` for every file — measured, on a
    /// write with no protection option at all — so reading the protection class
    /// back proves nothing there. A test can still hold the *intent*, which is
    /// what a future edit would drop.
    static let writingOptions: Data.WritingOptions = [.atomic, .completeFileProtection]

    public func write(
        _ data: Data,
        fileExtension: String = "jpg",
        kind: LocalImageReference.Kind = .front,
        capturedAt: Date? = nil
    ) throws -> LocalImageReference {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let safeExtension = fileExtension.isEmpty ? "jpg" : fileExtension
        let name = "\(UUID().uuidString).\(safeExtension)"
        try data.write(to: directory.appendingPathComponent(name), options: Self.writingOptions)
        return LocalImageReference(relativePath: name, kind: kind, capturedAt: capturedAt)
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
