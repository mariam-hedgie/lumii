import Foundation
import Observation

/// The Lookbook feature's state: the lookbooks, the references, and the one
/// place either of them is written.
///
/// It reads and writes a `LookbookStoring`, and mirrors anything new into the
/// shared `LumiiAppModel` so a reference saved here is visible to Today without
/// either feature knowing about the other.
@MainActor
@Observable
public final class LookbookWorkspace {

    public private(set) var library: LookbookLibrary
    /// The last storage problem, in plain language. Nil when everything is
    /// fine; never used to hide a failure.
    public private(set) var storageProblem: String?

    private let store: any LookbookStoring
    /// Where the bytes behind a picked photo live. Nil in previews and tests,
    /// which never touch the user's disk.
    public let media: LocalReferenceMediaStore?
    private var hasLoaded = false

    public init(
        store: any LookbookStoring,
        media: LocalReferenceMediaStore? = nil,
        library: LookbookLibrary = LookbookLibrary()
    ) {
        self.store = store
        self.media = media
        self.library = library
    }

    /// The real feature: on-disk library, on-disk media.
    public static func live() -> LookbookWorkspace {
        LookbookWorkspace(
            store: LocalLookbookRepository.applicationDefault(),
            media: LocalReferenceMediaStore.applicationDefault()
        )
    }

    /// An in-memory workspace for previews and tests. Touches nothing on disk.
    public static func preview(library: LookbookLibrary = LookbookLibrary()) -> LookbookWorkspace {
        LookbookWorkspace(store: InMemoryLookbookStore(library: library), media: nil, library: library)
    }

    // MARK: Loading

    /// Reads what is on disk once and reconciles it with whatever the shared
    /// model already holds, so neither side duplicates the other.
    public func loadIfNeeded(mergingFrom model: LumiiAppModel? = nil) {
        guard !hasLoaded else { return }
        hasLoaded = true

        do {
            library = try store.load()
        } catch {
            storageProblem = "lumii could not read your saved lookbooks. nothing has been lost — this session starts empty until it can."
        }

        if let model {
            library.merge(LookbookLibrary(lookbooks: model.lookbooks, references: model.references))
            mirror(into: model)
        }
    }

    // MARK: References

    public var references: [StyleReference] {
        library.references.sorted { $0.addedAt > $1.addedAt }
    }

    public var lookbooks: [Lookbook] {
        library.lookbooks.sorted { $0.createdAt > $1.createdAt }
    }

    public func add(_ reference: StyleReference, to lookbookID: UUID? = nil, in model: LumiiAppModel? = nil) {
        library.upsert(reference)
        if let lookbookID {
            library.file(referenceID: reference.id, into: lookbookID)
        }
        persist()
        if let model { mirror(into: model) }
    }

    public func update(_ reference: StyleReference, in model: LumiiAppModel? = nil) {
        library.upsert(reference)
        persist()
        model?.updateReference(reference)
    }

    /// Removes a reference, every mention of it, and its image file. Deleting
    /// is a real delete: the picture leaves the device.
    public func removeReference(id: UUID) {
        if let reference = library.reference(id: id), let image = reference.localSourceReference {
            media?.delete(image)
        }
        library.removeReference(id: id)
        persist()
    }

    // MARK: Lookbooks

    public func add(_ lookbook: Lookbook, in model: LumiiAppModel? = nil) {
        library.upsert(lookbook)
        persist()
        if let model { mirror(into: model) }
    }

    public func removeLookbook(id: UUID) {
        library.removeLookbook(id: id)
        persist()
    }

    @discardableResult
    public func file(referenceID: UUID, into lookbookID: UUID) -> Bool {
        let filed = library.file(referenceID: referenceID, into: lookbookID)
        if filed { persist() }
        return filed
    }

    @discardableResult
    public func unfile(referenceID: UUID, from lookbookID: UUID) -> Bool {
        guard let index = library.lookbooks.firstIndex(where: { $0.id == lookbookID }),
              library.lookbooks[index].referenceIDs.contains(referenceID)
        else { return false }
        library.lookbooks[index].referenceIDs.removeAll { $0 == referenceID }
        persist()
        return true
    }

    // MARK: Checklist

    @discardableResult
    public func addChecklistEntry(_ text: String, to lookbookID: UUID) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let index = library.lookbooks.firstIndex(where: { $0.id == lookbookID })
        else { return false }
        library.lookbooks[index].checklist.append(ChecklistEntry(text: trimmed))
        persist()
        return true
    }

    @discardableResult
    public func toggleChecklistEntry(_ entryID: UUID, in lookbookID: UUID) -> Bool {
        guard let bookIndex = library.lookbooks.firstIndex(where: { $0.id == lookbookID }),
              let entryIndex = library.lookbooks[bookIndex].checklist.firstIndex(where: { $0.id == entryID })
        else { return false }
        library.lookbooks[bookIndex].checklist[entryIndex].isDone.toggle()
        persist()
        return true
    }

    // MARK: Private

    /// Pushes anything the shared model has not seen into it. Additive only —
    /// this never removes from the model, because it does not own it.
    private func mirror(into model: LumiiAppModel) {
        for reference in library.references where !model.references.contains(where: { $0.id == reference.id }) {
            model.addReference(reference)
        }
        for lookbook in library.lookbooks where !model.lookbooks.contains(where: { $0.id == lookbook.id }) {
            model.addLookbook(lookbook)
        }
    }

    private func persist() {
        do {
            try store.save(library)
            storageProblem = nil
        } catch {
            storageProblem = "lumii could not save that yet. it is still here for this session — please try again."
        }
    }
}
