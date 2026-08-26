import Foundation
import Observation

/// Trying a reference on, safely.
///
/// The rule from `first-screen-flow.md`: *the original active outfit is
/// preserved until Keep, so a reference is safe to try rather than a
/// destructive edit.* That is a state machine, so it lives here as one rather
/// than as a pile of `@State` in a view — which is also what makes it testable
/// without a simulator.
///
/// The machine has one invariant worth stating plainly: **`committedOutfit`
/// changes in exactly one place, `keep()`.** Previewing a second reference
/// pastes onto the committed look again rather than onto the last preview, so
/// two references in a row never silently stack.
@MainActor
@Observable
public final class ReferencePasteSession {

    /// Where the user is in try-this-on.
    public enum Phase: Sendable, Equatable {
        /// Nothing pasted. The committed look is what is on screen.
        case idle
        /// A paste is on screen, not yet committed. Keep and Undo both live.
        case previewing
        /// The user kept the last paste.
        case kept
        /// The user undid the last paste; the look is exactly as it was.
        case undone
    }

    public private(set) var phase: Phase = .idle
    /// The paste currently on screen, or the last one acted on.
    public private(set) var result: ReferencePasteResult?
    /// The look the user is actually committed to. Only `keep()` moves it.
    public private(set) var committedOutfit: Outfit
    /// The closet the paste is mapped against.
    public var closet: [ClosetItem]

    private let engine: ReferencePasteEngine
    private let onKeep: ((Outfit, ReferencePasteResult) -> Void)?

    public init(
        activeOutfit: Outfit,
        closet: [ClosetItem],
        engine: ReferencePasteEngine = ReferencePasteEngine(),
        onKeep: ((Outfit, ReferencePasteResult) -> Void)? = nil
    ) {
        self.committedOutfit = activeOutfit
        self.closet = closet
        self.engine = engine
        self.onKeep = onKeep
    }

    // MARK: Reading

    /// What the user is looking at: the preview while previewing, otherwise the
    /// look they are committed to.
    public var visibleOutfit: Outfit {
        phase == .previewing ? (result?.previewOutfit ?? committedOutfit) : committedOutfit
    }

    /// Keep is offered only when there is something to keep. A paste that
    /// changed nothing gets no Keep button, because pressing it would be a lie.
    public var canKeep: Bool {
        phase == .previewing && (result?.changesTheLook ?? false)
    }

    public var canUndo: Bool { phase == .previewing }

    /// The gaps the user could still resolve by accepting a substitute.
    public var openGaps: [ReferenceGap] {
        phase == .previewing ? (result?.gaps ?? []) : []
    }

    /// One honest line about the state of the paste, for the preview header.
    public var statusLine: String {
        switch phase {
        case .idle: "nothing copied yet."
        case .previewing: result?.summary ?? "nothing copied yet."
        case .kept: "kept. this is your look now."
        case .undone: "undone. your look is exactly as it was."
        }
    }

    // MARK: Transitions

    /// Copies a reference onto the committed look and shows it as a preview.
    /// Nothing is committed by this call.
    @discardableResult
    public func preview(
        _ reference: StyleReference,
        scope: ReferencePasteScope = .wholeOutfit,
        now: Date = Date()
    ) -> ReferencePasteResult {
        let pasted = engine.paste(
            reference,
            scope: scope,
            into: committedOutfit,
            from: closet,
            now: now
        )
        result = pasted
        phase = .previewing
        return pasted
    }

    /// The user taking the paste. This is the only call that changes the look
    /// they are committed to.
    @discardableResult
    public func keep() -> Bool {
        guard phase == .previewing, let result else { return false }
        committedOutfit = result.previewOutfit
        phase = .kept
        onKeep?(result.previewOutfit, result)
        return true
    }

    /// The user backing out. The look returns to exactly what it was — not a
    /// recomputation of it, the preserved value itself.
    @discardableResult
    public func undo() -> Bool {
        guard phase == .previewing, let result else { return false }
        committedOutfit = result.originalOutfit
        phase = .undone
        return true
    }

    /// The user accepting the substitute a gap offered. Still a preview:
    /// accepting a substitute is not keeping the look.
    @discardableResult
    public func acceptSubstitute(for gap: ReferenceGap) -> Bool {
        guard phase == .previewing, let current = result else { return false }
        let updated = engine.accepting(gap, in: current, from: closet)
        guard updated.gaps.count < current.gaps.count else { return false }
        result = updated
        return true
    }

    /// Clears the preview without touching the committed look — for dismissing
    /// the sheet, which is neither Keep nor a stated Undo.
    public func dismissPreview() {
        guard phase == .previewing else { return }
        result = nil
        phase = .idle
    }

    /// Replaces the look the session is working from, e.g. when Today's session
    /// changed underneath it. Only legal while nothing is being previewed, so a
    /// preview can never be silently rebased.
    @discardableResult
    public func adopt(_ outfit: Outfit) -> Bool {
        guard phase != .previewing else { return false }
        committedOutfit = outfit
        result = nil
        phase = .idle
        return true
    }
}
