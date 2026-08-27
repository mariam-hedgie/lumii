import Foundation

/// Somewhere to keep the bytes behind a `LocalImageReference`.
///
/// The domain deliberately holds only a relative path — no image data lives in
/// a `ClosetItem`, so a closet can be serialised, exported, and reasoned about
/// without dragging megabytes along. That leaves a gap: something has to own
/// the files. This is the seam to it.
///
/// It is a protocol so capture can be tested against a store in a temporary
/// directory, and so a garment photograph and a lookbook clipping can be kept
/// apart without either feature knowing which concrete store it holds.
///
/// **Optional by construction.** Every caller treats a store as something that
/// may be absent or may fail, and adds the piece anyway — storage is an
/// enhancement of capture, never a precondition for it. A full disk must not
/// stop someone adding a garment by name.
public protocol GarmentMediaStoring: Sendable {

    /// Writes image bytes and returns the reference to them.
    ///
    /// - Returns: a reference whose `relativePath` is a bare filename, so a
    ///   stored path can never point outside the store.
    func write(
        _ data: Data,
        fileExtension: String,
        kind: LocalImageReference.Kind,
        capturedAt: Date?
    ) throws -> LocalImageReference

    /// The bytes, or nil when the file is no longer there — a state the
    /// interface has to show honestly rather than crash on.
    func data(for reference: LocalImageReference) -> Data?

    /// Deletes the file. Missing is success: the goal state is "not on this
    /// device", and a delete that throws because the work was already done
    /// would make callers write pointless error handling.
    func delete(_ reference: LocalImageReference)
}
