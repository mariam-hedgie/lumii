import Foundation
import Observation

/// The Today screen's state machine, deliberately kept out of the view.
///
/// It owns exactly one thing: what the screen is currently showing, and how a
/// user action moves it. Nothing here imports SwiftUI, so every rule that
/// matters — a preview is not a destructive edit, Undo restores the exact
/// prior look, Keep commits it, an empty request never becomes a
/// recommendation — is testable without rendering a pixel.
@MainActor
@Observable
public final class TodaySession {

    // MARK: - What the session needs to answer a request

    /// Everything the session borrows from the app model, passed in rather
    /// than reached for, so the state machine can be exercised in isolation.
    public struct Dependencies {
        public var intelligence: any StyleIntelligence
        public var engine: StyleRecommendationEngine
        public var closet: [ClosetItem]
        public var profile: PersonalStyleSystem
        /// What the person has set aside just for today.
        public var session: SessionContext
        public var feedback: FeedbackLedger
        public var now: Date

        public init(
            intelligence: any StyleIntelligence,
            engine: StyleRecommendationEngine,
            closet: [ClosetItem],
            profile: PersonalStyleSystem = PersonalStyleSystem(),
            session: SessionContext = SessionContext(),
            feedback: FeedbackLedger = FeedbackLedger(),
            now: Date = Date()
        ) {
            self.intelligence = intelligence
            self.engine = engine
            self.closet = closet
            self.profile = profile
            self.session = session
            self.feedback = feedback
            self.now = now
        }
    }

    // MARK: - Phases

    /// The one question Lumii asks when there are no words to read. It is a
    /// question, never an error banner: nothing has gone wrong.
    public struct Clue: Equatable, Sendable {
        public let headline: String
        public let detail: String

        public static let blank = Clue(
            headline: "give me one tiny clue.",
            detail: "where you're going, or how you want to feel. two words is plenty."
        )

        public static func couldNotRead(_ reason: String) -> Clue {
            Clue(headline: "give me one tiny clue.", detail: reason)
        }
    }

    public enum Phase: Equatable {
        /// The resting home: prompt and composer, nothing else.
        case resting
        /// Reading the request. Only surfaced if it takes long enough to notice.
        case thinking
        /// There were no words to read, so Lumii asks instead of guessing.
        case clue(Clue)
        /// The closet cannot make this look yet, and Lumii says exactly what is missing.
        case gaps([WardrobeGap])
        /// A dressing session, built around `recommendation`.
        case look
    }

    /// A piece being tried on. The look it replaced is held right here, which
    /// is what makes Undo exact rather than approximate.
    public struct Preview: Equatable, Sendable {
        public let layerID: UUID
        public let previous: ClosetItem
        public let incoming: ClosetItem
        public let reason: String
    }

    /// One replacement offered in the swap tray.
    public struct SwapOption: Identifiable, Equatable, Sendable {
        public var id: UUID { item.id }
        public let item: ClosetItem
        /// The one thing it changes, in the engine's words.
        public let reason: String
    }

    /// A garment as it is worn in the current look, with the label for the job
    /// it is doing and the single most useful fact about it tonight.
    public struct WornPiece: Identifiable, Equatable, Sendable {
        public var id: UUID { layerID }
        public let layerID: UUID
        public let slot: OutfitLayerSlot
        public let role: GarmentRole
        /// "the base", "the bottom", "the shoes" — the engine's own wording.
        public let label: String
        public let item: ClosetItem
        /// True while this piece is only being tried on.
        public let isPreviewed: Bool
        /// The fact worth reading first. Nil is honest: sometimes there isn't one.
        public let fact: PieceFact?
        public let canSwap: Bool
    }

    /// A fact about a worn piece, carrying where it came from so the strip can
    /// never state an inference as though the user had confirmed it.
    public struct PieceFact: Equatable, Sendable {
        public enum Ground: Equatable, Sendable {
            case userConfirmed(String)
            case rule(String)
            case derived(String, Confidence)
        }

        public let text: String
        public let ground: Ground

        init(text: String, evidence: FactorEvidence) {
            self.text = text
            switch evidence {
            case .userConfirmed(let detail): ground = .userConfirmed(detail)
            case .rule(let name): ground = .rule(name)
            case .derived(let detail, let confidence): ground = .derived(detail, confidence)
            case .unknown(let detail): ground = .derived(detail, .unknown)
            }
        }

        init(text: String, ground: Ground) {
            self.text = text
            self.ground = ground
        }
    }

    // MARK: - State

    public private(set) var phase: Phase = .resting
    /// The reading behind the current look, with every chip still editable.
    public private(set) var understanding: StyleUnderstanding?

    /// The request the engine was actually given, last time it was asked.
    ///
    /// Not the same thing as `understanding`: the request is built from the
    /// understanding and *then* has today's overrides attached, so the two can
    /// disagree — and the gap between them is exactly where "not today" gets
    /// silently dropped. Recording what was handed over is what makes that
    /// checkable from outside.
    public private(set) var lastRequest: StyleRequest?
    public private(set) var recommendation: StyledRecommendation?
    public private(set) var preview: Preview?
    /// A saved-reference formula being tried on. It remains separate from a
    /// normal piece swap because its Keep/Undo contract preserves the entire
    /// original outfit.
    public private(set) var referencePaste: ReferencePasteSession?
    /// Swaps the user pressed Keep on. Separate from `preview` on purpose.
    public private(set) var committedSwaps: [UUID: ClosetItem] = [:]
    /// The piece whose quick strip is open.
    public private(set) var inspectedLayerID: UUID?
    /// The layer whose swap tray is open.
    public private(set) var swapTrayLayerID: UUID?
    /// Set once a look has been saved, so the screen can confirm it plainly.
    public private(set) var savedConfirmation: String?
    /// The exact request that produced the current look, shown back without a
    /// separate “reading” interpretation layer.
    public var sentPrompt: String? { recommendation?.outfit.request?.originalText }
    /// True while a request is being read.
    public private(set) var isThinking = false
    /// Set only once reading has taken long enough that silence would be worse
    /// than a progress line — the Doherty threshold, honestly applied.
    public private(set) var thinkingLooksSlow = false
    /// Set when the user parks a request that the closet cannot answer yet.
    public private(set) var parkedNote: String?

    private var dependencies: Dependencies?

    public init() {}

    // MARK: - Derived reads

    public var isSessionActive: Bool {
        if case .look = phase { return true }
        return false
    }

    public var isPreviewingReference: Bool { referencePaste?.phase == .previewing }
    public var referenceStatusLine: String? {
        guard let referencePaste else { return nil }
        return referencePaste.statusLine
    }

    /// How Lumii read the request, in its own words. Never claims the on-device
    /// model answered when it did not.
    public var readingExplanation: String? { understanding?.source.explanation }

    /// The interpreted constraints, including the ones the user struck out —
    /// a dismissed chip stays visible so the reading remains auditable.
    public var chips: [ExtractedConstraint] { understanding?.constraints ?? [] }

    /// Words Lumii deliberately refused to resolve, as questions.
    public var openQuestions: [ConstraintAmbiguity] { understanding?.ambiguities ?? [] }

    /// The look as it currently reads, preview included.
    public var wornPieces: [WornPiece] {
        guard let recommendation else { return [] }
        let items = (dependencies?.closet ?? []) + recommendation.items
        let byID = Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let outfit = visibleOutfit

        return outfit.layers.compactMap { layer -> WornPiece? in
            guard let originalID = layer.itemID, let original = byID[originalID] else { return nil }
            let committed = referencePaste == nil ? (committedSwaps[layer.id] ?? original) : original
            let isPreviewed = preview?.layerID == layer.id
            let item = isPreviewed ? (preview?.incoming ?? committed) : committed
            let slotAlternatives = recommendation.alternatives(forLayerID: layer.id)

            return WornPiece(
                layerID: layer.id,
                slot: layer.slot,
                role: layer.role,
                label: slotAlternatives?.label ?? layer.slot.displayName,
                item: item,
                isPreviewed: isPreviewed || (isPreviewingReference && referencePaste?.result?.placements.contains(where: { $0.layerID == layer.id }) == true),
                fact: fact(forLayer: layer, item: item, isSubstituted: item.id != originalID),
                canSwap: !isPreviewingReference && !swapOptions(forLayerID: layer.id).isEmpty
            )
        }
    }

    public func piece(forLayerID layerID: UUID) -> WornPiece? {
        wornPieces.first { $0.layerID == layerID }
    }

    /// The plain-language name of the look: the pieces you actually see.
    public var lookHeadline: String {
        let named = wornPieces
            .filter { $0.slot == .mainGarment || $0.slot == .functionalLayer || $0.slot == .footSystem }
            .map(\.item.name)
        guard !named.isEmpty else { return "" }
        guard named.count > 1 else { return named[0] + "." }
        return named.dropLast().joined(separator: ", ") + " with " + (named.last ?? "") + "."
    }

    /// One consequential line — a caveat if there is one, otherwise the
    /// strongest thing the engine can say about the look as a whole. Never a
    /// paragraph, and never invented: if the engine has nothing, this says so.
    public var lookLine: String {
        guard let recommendation else { return "" }
        if let caveat = recommendation.caveats.first { return caveat.text }
        if let whole = recommendation.reason.clauses.first(where: { $0.itemID == nil }) { return whole.text }
        if let gap = recommendation.gaps.first {
            return "complete as it stands — \(gap.label) is the only thing lumii would still add."
        }
        return "nothing you said rules anything out, so this is the strongest complete look your closet can make."
    }

    // MARK: - Swap options

    /// The ranked replacements for a layer: the engine's own set, minus what is
    /// already on, plus the way back to Lumii's original pick once you have
    /// moved away from it.
    public func swapOptions(forLayerID layerID: UUID) -> [SwapOption] {
        guard let recommendation,
              let layer = recommendation.outfit.layer(id: layerID),
              let originalID = layer.itemID else { return [] }

        guard let original = recommendation.items.first(where: { $0.id == originalID }) else { return [] }

        let ranked = recommendation.alternatives(forLayerID: layerID)?.options ?? []
        // What Undo would return to, and what is on the canvas right now.
        let base = committedSwaps[layerID] ?? original
        let showing = preview?.layerID == layerID ? (preview?.incoming ?? base) : base

        var options = ranked
            .filter { $0.item.id != showing.id && $0.item.id != base.id }
            .map { SwapOption(item: $0.item, reason: $0.reason) }

        // The original is never in the engine's list — it is the thing the list
        // is an alternative to — so offer it back explicitly once it is off.
        if base.id != original.id, showing.id != original.id {
            options.insert(
                SwapOption(item: original, reason: "back to the piece lumii picked first"),
                at: 0
            )
        }
        return options
    }

    /// The layer a "change something" tap should act on: the first filled
    /// layer, in wearing order, that actually has a credible replacement.
    public var mostChangeableLayerID: UUID? {
        recommendation?.alternatives.first { !$0.options.isEmpty }?.layerID
    }

    // MARK: - Submitting a request

    /// Reads a request and turns it into a dressing session.
    ///
    /// A request with no words in it is not an error and never becomes a
    /// recommendation — Lumii asks one small question instead.
    public func submit(_ text: String, using dependencies: Dependencies) async {
        self.dependencies = dependencies
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmed.isEmpty else {
            clearLook()
            phase = .clue(.blank)
            return
        }

        beginThinking()
        defer { endThinking() }

        let reading: StyleUnderstanding
        do {
            reading = try await dependencies.intelligence.understand(
                text,
                in: RequestMoment(now: dependencies.now)
            )
        } catch StyleIntelligenceError.emptyRequest {
            clearLook()
            phase = .clue(.blank)
            return
        } catch {
            clearLook()
            phase = .clue(.couldNotRead("lumii could not read that one. try naming the place or the feeling."))
            return
        }

        understanding = reading
        committedSwaps = [:]
        preview = nil
        inspectedLayerID = nil
        swapTrayLayerID = nil
        savedConfirmation = nil
        parkedNote = nil
        recommend(using: dependencies)
    }

    /// Re-asks the engine with the chips as they now stand.
    private func recommend(using dependencies: Dependencies) {
        guard let understanding else { return }
        var request = understanding.styleRequest(now: dependencies.now)
        // Today's overrides ride in on the request, which is where the engine
        // reads them from. Without this the "not today" a person set in their
        // style settings would be edited into a model nothing consults.
        request.sessionContext = dependencies.session
        lastRequest = request
        let context = RecommendationContext(
            closet: dependencies.closet,
            request: request,
            profile: dependencies.profile,
            ledger: dependencies.feedback,
            now: dependencies.now
        )

        switch dependencies.engine.recommend(context) {
        case .look(let styled):
            recommendation = styled
            phase = .look
        case .needs(let gaps):
            recommendation = nil
            phase = .gaps(gaps)
        }
    }

    private func beginThinking() {
        isThinking = true
        thinkingLooksSlow = false
        phase = .thinking
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard let self, self.isThinking else { return }
            self.thinkingLooksSlow = true
        }
    }

    private func endThinking() {
        isThinking = false
        thinkingLooksSlow = false
    }

    private func clearLook() {
        recommendation = nil
        understanding = nil
        preview = nil
        referencePaste = nil
        committedSwaps = [:]
        inspectedLayerID = nil
        swapTrayLayerID = nil
        savedConfirmation = nil
    }

    // MARK: - Editing the reading

    /// Turning an interpreted constraint off, or back on. The user's sentence
    /// is untouched either way; only what Lumii applies changes.
    public func toggle(_ constraint: ExtractedConstraint) {
        guard let understanding, let dependencies else { return }
        let updated = constraint.isDismissed ? constraint.restored() : constraint.dismissed()
        self.understanding = understanding.replacing(updated)
        // The look was built on the old reading, so any swap made against it is
        // no longer about the same outfit.
        committedSwaps = [:]
        preview = nil
        referencePaste = nil
        inspectedLayerID = nil
        swapTrayLayerID = nil
        savedConfirmation = nil
        recommend(using: dependencies)
    }

    // MARK: - Inspecting a piece

    public func inspect(layerID: UUID) {
        inspectedLayerID = layerID
        swapTrayLayerID = nil
    }

    /// Tapping away from a piece returns to the clean canvas — but never
    /// while a preview is waiting on a decision.
    public func dismissInspector() {
        guard preview == nil else { return }
        inspectedLayerID = nil
        swapTrayLayerID = nil
    }

    // MARK: - Swapping

    public func openSwapTray(forLayerID layerID: UUID) {
        guard !isPreviewingReference else { return }
        inspectedLayerID = layerID
        swapTrayLayerID = layerID
    }

    /// The fast path: Lumii changes the piece it has the most confidence about
    /// changing, shows it immediately, and opens the rest of the ranked set.
    /// Nothing is committed — the previous piece is one tap away.
    @discardableResult
    public func changeAPiece() -> Bool {
        guard let layerID = mostChangeableLayerID,
              let option = swapOptions(forLayerID: layerID).first else { return false }
        openSwapTray(forLayerID: layerID)
        return startPreview(of: option, forLayerID: layerID)
    }

    /// Tries a piece on. The look is not edited: the previous piece is held so
    /// Undo restores exactly what was there.
    @discardableResult
    public func startPreview(of option: SwapOption, forLayerID layerID: UUID) -> Bool {
        guard !isPreviewingReference else { return false }
        guard let recommendation,
              let layer = recommendation.outfit.layer(id: layerID),
              let originalID = layer.itemID,
              let original = recommendation.items.first(where: { $0.id == originalID }) else { return false }

        // A second preview replaces the first, but Undo must still land on the
        // look as it stood before any preview — the committed state.
        let previous = preview?.layerID == layerID
            ? (preview?.previous ?? committedSwaps[layerID] ?? original)
            : (committedSwaps[layerID] ?? original)

        guard previous.id != option.item.id else { return false }

        preview = Preview(
            layerID: layerID,
            previous: previous,
            incoming: option.item,
            reason: option.reason
        )
        inspectedLayerID = layerID
        swapTrayLayerID = layerID
        savedConfirmation = nil
        return true
    }

    /// Puts the previous piece back, exactly as it was.
    public func undoPreview() {
        preview = nil
    }

    /// Confirms the piece being previewed. This is the only thing that changes
    /// the look.
    public func keepPreview() {
        guard let preview else { return }
        guard let recommendation,
              let layer = recommendation.outfit.layer(id: preview.layerID),
              let originalID = layer.itemID else { return }

        if preview.incoming.id == originalID {
            committedSwaps.removeValue(forKey: preview.layerID)
        } else {
            committedSwaps[preview.layerID] = preview.incoming
        }
        self.preview = nil
        savedConfirmation = nil
    }

    // MARK: - Keeping the look

    /// The look as it stands, as a domain outfit: committed swaps applied, an
    /// active preview deliberately not.
    public func currentOutfit() -> Outfit? {
        guard let recommendation else { return nil }
        if let referencePaste, referencePaste.phase != .previewing {
            return referencePaste.committedOutfit
        }
        var outfit = recommendation.outfit
        for (layerID, item) in committedSwaps {
            outfit.setItem(item.id, forLayerID: layerID)
        }
        return outfit
    }

    /// Tries a saved formula on top of Today's current committed look. It is
    /// intentionally a preview; only `keepReferencePreview()` changes the
    /// active outfit.
    @discardableResult
    public func previewReference(_ reference: StyleReference) -> Bool {
        guard preview == nil, let outfit = currentOutfit(), let dependencies else { return false }
        let paste = ReferencePasteSession(activeOutfit: outfit, closet: dependencies.closet)
        _ = paste.preview(reference, now: dependencies.now)
        referencePaste = paste
        inspectedLayerID = nil
        swapTrayLayerID = nil
        savedConfirmation = nil
        return true
    }

    @discardableResult
    public func keepReferencePreview() -> Bool {
        guard referencePaste?.keep() == true else { return false }
        savedConfirmation = nil
        return true
    }

    public func undoReferencePreview() {
        _ = referencePaste?.undo()
    }

    private var visibleOutfit: Outfit {
        if let referencePaste { return referencePaste.visibleOutfit }
        var outfit = recommendation?.outfit ?? Outfit()
        for (layerID, item) in committedSwaps { outfit.setItem(item.id, forLayerID: layerID) }
        return outfit
    }

    /// Saves the look through the caller's writer, and only claims it was saved
    /// when the writer says so.
    @discardableResult
    public func keepLook(save: (SavedOutfit) -> Bool) -> Bool {
        guard let outfit = currentOutfit() else { return false }
        let savedAt = dependencies?.now ?? Date()
        let saved = save(SavedOutfit(
            id: UUID(),
            originalRequest: outfit.request?.originalText ?? "",
            itemIDs: outfit.itemIDs,
            savedAt: savedAt,
            graph: outfit
        ))
        savedConfirmation = saved ? "saved to today" : nil
        return saved
    }

    // MARK: - When the closet cannot answer yet

    /// The one thing Lumii needs next. Never a checklist.
    public var nextNeededPiece: WardrobeGap? {
        guard case .gaps(let gaps) = phase else { return nil }
        return gaps.first { $0.isBlocking } ?? gaps.first
    }

    /// Parks the request rather than sending the user shopping. It stores
    /// nothing and claims nothing: the user's words stay in the composer,
    /// exactly as they typed them, until they ask again.
    public func saveForLater() {
        parkedNote = "kept for now. your words are still in the box - add the piece whenever you like and ask again."
        phase = .resting
    }

    // MARK: - Facts

    private func fact(forLayer layer: OutfitLayer, item: ClosetItem, isSubstituted: Bool) -> PieceFact? {
        guard let recommendation else { return nil }

        if let note = recommendation.caveats.first(where: { $0.layerID == layer.id }) {
            return PieceFact(text: note.text, ground: .derived("Lumii" + "\u{2019}" + "s outfit rules", note.confidence))
        }
        if let dependency = recommendation.outfit.dependencies.first(where: {
            $0.sourceLayerID == layer.id && $0.resolution.isOutstanding
        }) {
            return PieceFact(text: dependency.explanation, ground: .rule("outfit dependency"))
        }
        if isSubstituted {
            return PieceFact(
                text: "you put this in place of lumii's first pick.",
                ground: .userConfirmed("you chose it")
            )
        }
        if let clause = recommendation.reason.clauses.first(where: { $0.itemID == item.id }) {
            return PieceFact(text: clause.text, evidence: clause.evidence)
        }
        if let layerNote = layer.note {
            return PieceFact(text: layerNote, ground: .rule("outfit note"))
        }
        return nil
    }
}
