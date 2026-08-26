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
    /// The user's editable style system.
    public var styleSystem = PersonalStyleSystem()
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

    // MARK: Init

    public init(
        closetStore: any ClosetStoring,
        outfitStore: LocalOutfitRepository,
        theme: LumiiThemeController,
        intelligence: any StyleIntelligence,
        engine: StyleRecommendationEngine = StyleRecommendationEngine()
    ) {
        self.closetStore = closetStore
        self.outfitStore = outfitStore
        self.theme = theme
        self.intelligence = intelligence
        self.engine = engine
    }

    /// The real app: on-disk repositories, the user's saved preferences, and
    /// the on-device language path.
    public static func live() -> LumiiAppModel {
        LumiiAppModel(
            closetStore: LocalClosetRepository.applicationDefault(),
            outfitStore: LocalOutfitRepository.applicationDefault(),
            theme: LumiiThemeController(),
            intelligence: ComposedStyleIntelligence.onDevice()
        )
    }

    /// An in-memory model for previews and tests. Touches nothing on disk and
    /// nothing in the user's real preferences.
    public static func preview(closet: [ClosetItem] = LumiiSampleCloset.items) -> LumiiAppModel {
        let model = LumiiAppModel(
            closetStore: InMemoryClosetStore(items: closet),
            outfitStore: LocalOutfitRepository(
                fileURL: FileManager.default.temporaryDirectory
                    .appendingPathComponent("lumii-preview-\(UUID().uuidString).json")
            ),
            theme: .ephemeral(),
            intelligence: DeterministicStyleIntelligence()
        )
        model.closet = closet
        return model
    }

    // MARK: Loading

    private var hasLoaded = false

    /// Reads what is on disk once. A closet that has never been written falls
    /// back to the sample, so the first screen has something to reason about
    /// rather than an empty state that reads as broken.
    public func loadIfNeeded() {
        guard !hasLoaded else { return }
        hasLoaded = true
        do {
            let stored = try closetStore.load()
            closet = stored.isEmpty ? LumiiSampleCloset.items : stored
        } catch {
            closet = LumiiSampleCloset.items
            storageProblem = "Lumii could not read your saved closet. Nothing has been lost — this session is using the sample closet until it can."
        }
        do {
            savedOutfits = try outfitStore.load()
        } catch {
            storageProblem = "Lumii could not read your saved looks. Anything you keep now will still be written."
        }
        do {
            feedback = try outfitStore.loadFeedback()
        } catch {
            storageProblem = "Lumii could not read your saved reflections. Anything you record now will still be written."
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

    public func remove(itemID: UUID) {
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
            storageProblem = "Lumii could not save that look yet. Please try again."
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

    public func record(_ entry: WearFeedback) {
        feedback.record(entry)
        if entry.wasWorn, let outfit = savedOutfits.first(where: { $0.id == entry.outfitID }) {
            for itemID in outfit.itemIDs {
                recordWear(of: itemID, at: entry.recordedAt)
            }
        }
        do {
            try outfitStore.saveFeedback(feedback)
        } catch {
            storageProblem = "Lumii could not save that reflection yet. It is still here for this session — please try again."
        }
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
            storageProblem = "Lumii could not save that change yet. It is still here for this session — please try again."
        }
    }

    private func mutateItem(_ itemID: UUID, _ action: (inout ClosetItem) -> Void) {
        guard let index = closet.firstIndex(where: { $0.id == itemID }) else { return }
        action(&closet[index])
        persistCloset()
    }
}

/// A closet store that keeps everything in memory. Previews and tests only.
public final class InMemoryClosetStore: ClosetStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var items: [ClosetItem]

    public init(items: [ClosetItem] = []) {
        self.items = items
    }

    public func load() throws -> [ClosetItem] {
        lock.withLock { items }
    }

    public func save(_ newItems: [ClosetItem]) throws {
        lock.withLock { items = newItems }
    }
}
