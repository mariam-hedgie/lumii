import Foundation

/// What a session override is about.
public enum OverrideSubject: Sendable, Equatable, Codable, Hashable {
    /// Turn one style direction up, down, or off for today.
    case styleDirection(UUID)
    /// Set aside one silhouette or fit rule for today.
    case fitRule(UUID)
    case palette
    case coverage
    case warmthTolerance
    case effortScope
    case bodyState
    /// Anything the user described that does not map to the above.
    case custom(String)
}

/// What the override does to its subject.
public enum OverrideEffect: String, Sendable, CaseIterable, Codable, Hashable {
    /// Ignore this rule today.
    case suspend
    /// Weight this more heavily today.
    case emphasise
    /// Weight this less today.
    case soften
    /// Try the opposite of the usual rule today.
    case experiment

    public var displayName: String {
        switch self {
        case .suspend: "not today"
        case .emphasise: "more of this"
        case .soften: "less of this"
        case .experiment: "let's experiment"
        }
    }
}

/// A preference change scoped to right now, which expires on its own.
///
/// The product rule this type exists to enforce: "not in the mood for oversized
/// today" must never quietly become "never suggest oversized". An override has
/// an expiry, and the only route from here to a lasting preference is
/// `promotion(to:confirmedBy:)`, which requires a `UserConfirmation`.
public struct SessionOverride: Identifiable, Sendable, Equatable, Codable, Hashable {
    public let id: UUID
    public let subject: OverrideSubject
    public let effect: OverrideEffect
    /// The user's own wording for it. Preserved.
    public let statement: UserWording
    public let createdAt: Date
    /// When this stops applying. Always set — an override with no end is a
    /// preference wearing a disguise.
    public let expiresAt: Date

    public init(
        id: UUID = UUID(),
        subject: OverrideSubject,
        effect: OverrideEffect,
        statement: String = "",
        createdAt: Date = Date(),
        expiresAt: Date
    ) {
        self.id = id
        self.subject = subject
        self.effect = effect
        self.statement = UserWording(statement, writtenAt: createdAt)
        self.createdAt = createdAt
        self.expiresAt = expiresAt
    }

    /// An override lasting the rest of the day, the common case for a body
    /// state or a mood.
    public static func forTheRestOfToday(
        subject: OverrideSubject,
        effect: OverrideEffect,
        statement: String = "",
        now: Date = Date(),
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) -> SessionOverride {
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now.addingTimeInterval(86_400)
        return SessionOverride(
            subject: subject,
            effect: effect,
            statement: statement,
            createdAt: now,
            expiresAt: endOfDay
        )
    }

    /// An override lasting a fixed stretch, for a single outing.
    public static func lasting(
        _ duration: TimeInterval,
        subject: OverrideSubject,
        effect: OverrideEffect,
        statement: String = "",
        now: Date = Date()
    ) -> SessionOverride {
        SessionOverride(
            subject: subject,
            effect: effect,
            statement: statement,
            createdAt: now,
            expiresAt: now.addingTimeInterval(duration)
        )
    }

    /// Whether this still applies. Expiry is exclusive: at the expiry instant
    /// the override is already gone.
    public func isActive(at date: Date) -> Bool {
        date >= createdAt && date < expiresAt
    }

    public func hasExpired(at date: Date) -> Bool { date >= expiresAt }

    /// The only route from a temporary override to a lasting preference.
    ///
    /// It takes a `UserConfirmation`, so no code path can promote an override by
    /// accident, by inference, or by repetition.
    public func promotion(
        to scope: PreferenceScope,
        confirmedBy confirmation: UserConfirmation
    ) -> PromotedPreference {
        PromotedPreference(
            subject: subject,
            effect: effect,
            statement: statement,
            scope: scope,
            confirmation: confirmation
        )
    }
}

/// How long a preference is meant to last.
public enum PreferenceScope: String, Sendable, CaseIterable, Codable, Hashable {
    case session
    case occasion
    case bodyState
    case experimental
    case permanent
}

/// A preference the user deliberately decided to keep.
///
/// There is no public initialiser: the only way to make one is
/// `SessionOverride.promotion(to:confirmedBy:)`, which demands a
/// `UserConfirmation`. That is the structural version of "preferences have
/// scope, and the user sets it".
public struct PromotedPreference: Identifiable, Sendable, Equatable, Codable, Hashable {
    public let id: UUID
    public let subject: OverrideSubject
    public let effect: OverrideEffect
    public let statement: UserWording
    public let scope: PreferenceScope
    public let confirmation: UserConfirmation

    fileprivate init(
        id: UUID = UUID(),
        subject: OverrideSubject,
        effect: OverrideEffect,
        statement: UserWording,
        scope: PreferenceScope,
        confirmation: UserConfirmation
    ) {
        self.id = id
        self.subject = subject
        self.effect = effect
        self.statement = statement
        self.scope = scope
        self.confirmation = confirmation
    }
}

/// Everything true only for this session.
///
/// `activeOverrides(at:)` filters by time on every read rather than relying on
/// something to come along and prune. A stale override cannot leak into a
/// recommendation just because no cleanup ran.
public struct SessionContext: Sendable, Equatable, Codable, Hashable {
    public let id: UUID
    public private(set) var overrides: [SessionOverride]
    /// Body state the user described for today, in their words.
    public var bodyStateWording: UserWording?
    public var timeWindow: TimeWindow?
    public let startedAt: Date

    public init(
        id: UUID = UUID(),
        overrides: [SessionOverride] = [],
        bodyStateWording: UserWording? = nil,
        timeWindow: TimeWindow? = nil,
        startedAt: Date = Date()
    ) {
        self.id = id
        self.overrides = overrides
        self.bodyStateWording = bodyStateWording
        self.timeWindow = timeWindow
        self.startedAt = startedAt
    }

    public mutating func add(_ override: SessionOverride) {
        overrides.append(override)
    }

    public mutating func remove(id overrideID: UUID) {
        overrides.removeAll { $0.id == overrideID }
    }

    /// Overrides that apply at this instant. Expired ones are simply not
    /// returned, whether or not anything has pruned them.
    public func activeOverrides(at date: Date) -> [SessionOverride] {
        overrides.filter { $0.isActive(at: date) }
    }

    public func expiredOverrides(at date: Date) -> [SessionOverride] {
        overrides.filter { $0.hasExpired(at: date) }
    }

    /// The active override for a subject, most recent first.
    public func activeOverride(for subject: OverrideSubject, at date: Date) -> SessionOverride? {
        activeOverrides(at: date)
            .filter { $0.subject == subject }
            .max { $0.createdAt < $1.createdAt }
    }

    /// Whether a rule is set aside right now.
    public func isSuspended(_ subject: OverrideSubject, at date: Date) -> Bool {
        activeOverride(for: subject, at: date)?.effect == .suspend
    }

    /// Drops expired overrides. Housekeeping only — correctness never depends
    /// on this having been called.
    public mutating func pruneExpired(at date: Date) {
        overrides.removeAll { $0.hasExpired(at: date) }
    }
}
