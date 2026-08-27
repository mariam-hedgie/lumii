import Foundation
import Observation

/// The one piece of state every feature shares: the closet, what has been
/// saved, and the seams out to storage and language understanding.
///
/// Features own their own view state. They do **not** own the closet — one
/// list, one writer, so a piece captured in Closet is immediately available to
/// Today without either feature knowing the other exists.
///
/// Everything here is local. There is no network client to inject, because
/// there is no network.
@MainActor
@Observable
public final class LumiiAppModel {

    private struct LocalExport: Codable {
        let exportedAt: Date
        let closet: [ClosetItem]
        let savedOutfits: [SavedOutfit]
        let lookbooks: [Lookbook]
        let references: [StyleReference]
        let styleSystem: PersonalStyleSystem
        let feedback: FeedbackLedger
    }

    // MARK: Shared state

    /// Every piece Lumii can dress from, sample or personal.
    public private(set) var closet: [ClosetItem] = []
    /// Looks the user chose to keep.
    public private(set) var savedOutfits: [SavedOutfit] = []
    /// Reference images and the lookbooks they are filed in.
    public private(set) var lookbooks: [Lookbook] = []
    public private(set) var references: [StyleReference] = []
    /// The user's editable style system, and today's overrides.
    ///
    /// One writer, like the closet. The editor owns the writes and the
    /// persistence; everything else reads `styleSystem` and `session` through
    /// it, so a direction set aside for today is set aside everywhere at once.
    public let styleEditor: StyleSystemEditor

    /// The style system as it stands, for the engine.
    public var styleSystem: PersonalStyleSystem { styleEditor.system }

    /// What the person has set aside just for today.
    public var session: SessionContext { styleEditor.session }
    /// Wear feedback. Only what the user released is ever readable as signal.
    public private(set) var feedback = FeedbackLedger()

    /// Interface personalisation. The root applies this via `.lumiiTheme(_:)`.
    public let theme: LumiiThemeController

    /// The language seam. `ComposedStyleIntelligence.onDevice()` races the
    /// on-device model against a timeout and falls back to the deterministic
    /// parser, recording which path answered.
    public let intelligence: any StyleIntelligence

    /// The deterministic outfit engine. Never optional, never remote.
    public let engine: StyleRecommendationEngine

    /// The last storage problem, in plain language, for a feature to surface.
    /// Nil when everything is fine — it is never used to hide a failure.
    public var storageProblem: String?

    // MARK: Seams

    private let closetStore: any ClosetStoring
    private let outfitStore: LocalOutfitRepository

    /// Where garment photographs live. Optional so a preview or a test can run
    /// without touching a real directory — and so nothing here can assume the
    /// files exist.
    private let media: (any GarmentMediaStoring)?

    // MARK: Init

    public init(
        closetStore: any ClosetStoring,
        outfitStore: LocalOutfitRepository,
        theme: LumiiThemeController,
        intelligence: any StyleIntelligence,
        engine: StyleRecommendationEngine = StyleRecommendationEngine(),
        media: (any GarmentMediaStoring)? = nil,
        styleSystemStore: (any StyleSystemStoring)? = nil
    ) {
        self.closetStore = closetStore
        self.outfitStore = outfitStore
        self.theme = theme
        self.intelligence = intelligence
        self.engine = engine
        self.media = media
        self.styleEditor = StyleSystemEditor(store: styleSystemStore)
    }

    /// The real app: on-disk repositories, the user's saved preferences, and
    /// the on-device language path.
    public static func live() -> LumiiAppModel {
        LumiiAppModel(
            closetStore: LocalClosetRepository.applicationDefault(),
            outfitStore: LocalOutfitRepository.applicationDefault(),
            theme: LumiiThemeController(),
            intelligence: ComposedStyleIntelligence.onDevice(),
            media: LocalMediaStore.garments(),
            styleSystemStore: LocalStyleSystemRepository.applicationDefault()
        )
    }

    /// An in-memory model for previews and tests. Touches nothing on disk and
    /// nothing in the user's real preferences.
    public static func preview(
        closet: [ClosetItem] = LumiiSampleCloset.items,
        media: (any GarmentMediaStoring)? = nil,
        styleSystemStore: (any StyleSystemStoring)? = nil
    ) -> LumiiAppModel {
        let model = LumiiAppModel(
            closetStore: InMemoryClosetStore(items: closet),
            outfitStore: LocalOutfitRepository(
                fileURL: FileManager.default.temporaryDirectory
                    .appendingPathComponent("lumii-preview-\(UUID().uuidString).json")
            ),
            theme: .ephemeral(),
            intelligence: DeterministicStyleIntelligence(),
            media: media,
            styleSystemStore: styleSystemStore
        )
        model.closet = closet
        return model
    }

    // MARK: Loading

    private var hasLoaded = false

    /// Reads what is on disk once.
    ///
    /// A closet that has **never been written** falls back to the sample, so a
    /// brand-new install has something to reason about rather than an empty
    /// state that reads as broken. A closet the person has emptied is a
    /// different thing entirely, and stays empty: bringing the sample back
    /// after someone deleted every piece would look like their deletions did
    /// not take.
    public func loadIfNeeded() {
        guard !hasLoaded else { return }
        hasLoaded = true
        do {
            let stored = try closetStore.load()
            closet = (stored.isEmpty && !closetStore.hasStoredCloset) ? LumiiSampleCloset.items : stored
        } catch {
            closet = LumiiSampleCloset.items
            storageProblem = "lumii could not read your saved closet. nothing has been lost — this session is using the sample closet until it can."
        }
        do {
            savedOutfits = try outfitStore.load()
        } catch {
            storageProblem = "lumii could not read your saved looks. anything you keep now will still be written."
        }
        do {
            feedback = try outfitStore.loadFeedback()
        } catch {
            storageProblem = "lumii could not read your saved reflections. anything you record now will still be written."
        }
    }

    // MARK: Closet writes

    public func add(_ item: ClosetItem) {
        closet.append(item)
        persistCloset()
    }

    public func update(_ item: ClosetItem) {
        guard let index = closet.firstIndex(where: { $0.id == item.id }) else { return }
        closet[index] = item
        persistCloset()
    }

    /// Removes a piece, and takes its photograph off the phone with it.
    ///
    /// The files are deleted *before* the record, and the record is what the
    /// closet is read from, so the only way to fail is to leave an orphaned
    /// file rather than a piece pointing at nothing. Deleting a photograph a
    /// person can no longer see is not a nice-to-have: the record is the only
    /// index of those files, so a file left behind is a picture of the inside
    /// of somebody's home that nothing in the app can ever show them again,
    /// let alone let them delete.
    public func remove(itemID: UUID) {
        if let media, let piece = closet.first(where: { $0.id == itemID }) {
            for image in piece.images { media.delete(image) }
        }
        closet.removeAll { $0.id == itemID }
        persistCloset()
    }

    /// All wardrobe-memory writes are deliberate user actions. Nothing in
    /// recommendations, sample data, or an omitted reflection calls these.
    public func toggleFavourite(itemID: UUID) {
        mutateItem(itemID) { $0.isFavourite.toggle() }
    }

    public func setConfirmedSeasons(_ seasons: Set<ConfirmedSeason>, for itemID: UUID) {
        mutateItem(itemID) { $0.confirmedSeasons = seasons }
    }

    public func recordWear(of itemID: UUID, at date: Date = Date()) {
        mutateItem(itemID) { $0.recordWear(at: date) }
    }

    /// Replaces the whole closet — used by "start from the sample closet" and
    /// by Settings' data controls. Always an explicit user action.
    public func replaceCloset(with items: [ClosetItem]) {
        closet = items
        persistCloset()
    }

    public var personalPieces: [ClosetItem] { LumiiSampleCloset.personalPieces(in: closet) }

    public var isShowingSampleCloset: Bool { LumiiSampleCloset.isSample(closet) }

    // MARK: Saved looks

    @discardableResult
    public func saveOutfit(_ outfit: SavedOutfit) -> Bool {
        do {
            try outfitStore.save(outfit)
            savedOutfits.append(outfit)
            return true
        } catch {
            storageProblem = "lumii could not save that look yet. please try again."
            return false
        }
    }

    // MARK: Lookbooks and references

    public func addLookbook(_ lookbook: Lookbook) {
        lookbooks.append(lookbook)
    }

    public func addReference(_ reference: StyleReference) {
        references.append(reference)
    }

    public func updateReference(_ reference: StyleReference) {
        guard let index = references.firstIndex(where: { $0.id == reference.id }) else { return }
        references[index] = reference
    }

    // MARK: Feedback

    /// Records one reflection about one saved look.
    ///
    /// A person can come back and correct what they said, so a saved look holds
    /// **one** reflection — their latest word — rather than a growing pile the
    /// history screen would have to pick between arbitrarily.
    ///
    /// Wear memory follows that correction rather than accumulating from it.
    /// Recording "worn" twice is the same day described twice, not two days, so
    /// only a change of answer moves the count. That matters because wear count
    /// and last-worn date are shown to the person as facts about their life.
    public func record(_ entry: WearFeedback) {
        let previous = latestReflection(forOutfitID: entry.outfitID)
        for stale in feedback.all where stale.outfitID == entry.outfitID {
            feedback.remove(id: stale.id)
        }
        feedback.record(entry)

        if let outfit = savedOutfits.first(where: { $0.id == entry.outfitID }) {
            switch (previous?.wasWorn ?? false, entry.wasWorn) {
            case (false, true):
                applyToCloset(outfit.itemIDs) { $0.recordWear(at: entry.recordedAt) }
            case (true, false):
                let recordedAt = previous?.recordedAt ?? entry.recordedAt
                applyToCloset(outfit.itemIDs) { $0.withdrawWear(recordedAt: recordedAt) }
            case (true, true), (false, false):
                break
            }
        }

        do {
            try outfitStore.saveFeedback(feedback)
        } catch {
            storageProblem = "lumii could not save that reflection yet. it is still here for this session — please try again."
        }
    }

    /// The person's latest word about one saved look, or nil if they have not
    /// said anything about it yet.
    public func latestReflection(forOutfitID outfitID: UUID) -> WearFeedback? {
        feedback.all
            .filter { $0.outfitID == outfitID }
            .max { $0.recordedAt < $1.recordedAt }
    }

    /// A portable snapshot made only when the user explicitly exports it.
    /// It never sends data anywhere or creates a file by itself.
    public func localExportData() throws -> Data {
        let snapshot = LocalExport(
            exportedAt: Date(),
            closet: closet,
            savedOutfits: savedOutfits,
            lookbooks: lookbooks,
            references: references,
            styleSystem: styleSystem,
            feedback: feedback
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(snapshot)
    }

    // MARK: Private

    private func persistCloset() {
        do {
            try closetStore.save(closet)
        } catch {
            storageProblem = "lumii could not save that change yet. it is still here for this session — please try again."
        }
    }

    private func mutateItem(_ itemID: UUID, _ action: (inout ClosetItem) -> Void) {
        applyToCloset([itemID], action)
    }

    /// Changes several pieces and writes the closet **once**. A look with five
    /// garments in it is one act by the person, so it is one protected write —
    /// not five, each of which could fail halfway and leave the file disagreeing
    /// with what is on screen.
    private func applyToCloset(_ itemIDs: [UUID], _ action: (inout ClosetItem) -> Void) {
        var changed = false
        for itemID in itemIDs {
            guard let index = closet.firstIndex(where: { $0.id == itemID }) else { continue }
            action(&closet[index])
            changed = true
        }
        if changed { persistCloset() }
    }
}

/// A closet store that keeps everything in memory. Previews and tests only.
public final class InMemoryClosetStore: ClosetStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var items: [ClosetItem]
    private var hasBeenWritten: Bool

    public init(items: [ClosetItem] = []) {
        self.items = items
        // Seeding a store is not the person having saved a closet.
        self.hasBeenWritten = false
    }

    public var hasStoredCloset: Bool { lock.withLock { hasBeenWritten } }

    public func load() throws -> [ClosetItem] {
        lock.withLock { items }
    }

    public func save(_ newItems: [ClosetItem]) throws {
        lock.withLock {
            items = newItems
            hasBeenWritten = true
        }
    }
}
