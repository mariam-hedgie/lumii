import Foundation

/// The user's own words, plus any derived translation of them.
///
/// `originalText` is a `let`. There is no API on this type that changes it, so
/// no amount of downstream inference can rewrite what the user actually wrote.
/// A translation ("linty, so casual only" -> `formality: casual`, `care: lint`)
/// lives beside it as a derived, editable value with its own provenance.
public struct UserWording: Sendable, Equatable, Codable, Hashable {
    /// Exactly what the user typed or said. Never normalised, never replaced.
    public let originalText: String
    /// When the user wrote it.
    public let writtenAt: Date
    /// A derived, editable restatement. Additive; it never stands in for the
    /// original on a surface that claims to quote the user.
    public private(set) var translation: Attributed<String>?

    public init(_ originalText: String, writtenAt: Date = Date()) {
        self.originalText = originalText
        self.writtenAt = writtenAt
        self.translation = nil
    }

    /// True when the user wrote nothing.
    public var isEmpty: Bool {
        originalText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Offers a derived translation. Refuses to overwrite one the user has
    /// already confirmed, holding the new suggestion for review instead.
    @discardableResult
    public mutating func proposeTranslation(
        _ text: String,
        from source: DerivedProvenance,
        confidence: Confidence,
        at date: Date = Date()
    ) -> Attributed<String>.ProposalOutcome {
        if translation == nil {
            translation = .derived(text, from: source, confidence: confidence)
            return .applied
        }
        return translation!.propose(text, from: source, confidence: confidence, at: date)
    }

    /// The user editing or accepting the translation. The original stays put.
    public mutating func confirmTranslation(_ text: String, at date: Date = Date()) {
        if translation == nil {
            translation = .confirmed(text, at: date)
        } else {
            translation!.confirm(text, at: date)
        }
    }

    public mutating func removeTranslation() {
        translation = nil
    }

    /// What to show when quoting the user. Always the original.
    public var quotable: String { originalText }

    /// What to show when a machine-readable restatement is wanted, and whether
    /// it is safe to state without a caveat.
    public var derivedRestatement: (text: String, needsCaveat: Bool)? {
        guard let translation else { return nil }
        return (translation.value, translation.needsCaveat)
    }
}

/// A comfort or fit observation the user confirmed about one item.
///
/// Only user-authored. Lumii does not manufacture fit history: an inferred fit
/// claim has no route into this type.
public struct FitNote: Identifiable, Sendable, Equatable, Codable, Hashable {
    public let id: UUID
    /// The user's own wording, e.g. "rides up when I walk".
    public let wording: UserWording
    /// The body state it applies to, in the user's words, when they said one.
    public let bodyState: String?
    /// The situation it applies to: sitting, after eating, walking, a long day.
    public let situation: String?
    public let confirmedAt: Date

    public init(
        id: UUID = UUID(),
        wording: UserWording,
        bodyState: String? = nil,
        situation: String? = nil,
        confirmedAt: Date = Date()
    ) {
        self.id = id
        self.wording = wording
        self.bodyState = bodyState
        self.situation = situation
        self.confirmedAt = confirmedAt
    }
}
