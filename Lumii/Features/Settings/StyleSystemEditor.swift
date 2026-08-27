import Foundation
import Observation

/// The one writer for the person's style system, and for today's overrides.
///
/// `PersonalStyleSystem` has existed since Wave 1 and the engine has read it
/// the whole time — but nobody could change any of it and nothing was written
/// down, so every launch started from an empty one. This is the missing half.
///
/// Two rules shape the whole type.
///
/// **The person's wording is theirs.** Every edit that takes a sentence stores
/// it in a `UserWording`, verbatim, including their capitals and their
/// punctuation. Nothing here trims a phrase into a tag or rewrites "old money
/// but NOT boring" into "old money". That rule is not politeness — a derived
/// tag that overwrites what somebody said makes their own system stop sounding
/// like them, and they stop trusting it.
///
/// **An override for today expires by itself.** "Not in the mood for anything
/// tight" must never quietly become "never suggest anything fitted". Every
/// override carries an expiry, `SessionOverride` has no initialiser without
/// one, and the only route from an override to a lasting preference is
/// `promotion(to:confirmedBy:)`, which requires a `UserConfirmation`. Nothing
/// here calls it, and nothing here should learn to.
@MainActor
@Observable
public final class StyleSystemEditor {

    /// The person's system, as it stands.
    public private(set) var system: PersonalStyleSystem

    /// What is set aside just for today.
    public private(set) var session: SessionContext

    /// The last storage problem in plain language, or nil. Never used to hide
    /// a failure — a system that cannot be saved has to say so.
    public private(set) var storageProblem: String?

    private let store: (any StyleSystemStoring)?
    private let clock: @Sendable () -> Date

    public init(
        store: (any StyleSystemStoring)? = nil,
        clock: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.store = store
        self.clock = clock
        self.session = SessionContext(startedAt: clock())

        do {
            system = try store?.load() ?? PersonalStyleSystem()
        } catch {
            system = PersonalStyleSystem()
            storageProblem = "lumii could not read your style settings. nothing has been lost — this session starts empty until it can."
        }
    }

    // MARK: - Directions

    /// Adds a direction. Returns nil, and changes nothing, if it has no name.
    ///
    /// A nameless direction is not a small problem to tidy up later: it is a
    /// row in the person's own list of who they are with nothing in it.
    @discardableResult
    public func addDirection(
        named name: String,
        describedAs description: String = "",
        priority: StyleDirectionPriority = .available
    ) -> UUID? {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return nil }

        // The *name* is trimmed of surrounding whitespace, which is a typing
        // artefact. The *description* is not touched at all — that is a
        // sentence somebody wrote.
        let direction = StyleDirection(name: trimmedName, description: description, priority: priority)
        system.directions.append(direction)
        persist()
        return direction.id
    }

    public func describe(directionID: UUID?, as description: String) {
        mutateDirection(directionID) { $0.description = UserWording(description) }
    }

    public func rename(directionID: UUID?, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        mutateDirection(directionID) { $0.name = trimmed }
    }

    public func setPriority(_ priority: StyleDirectionPriority, forDirectionID id: UUID?) {
        mutateDirection(id) { $0.priority = priority }
    }

    /// Sets a direction aside without losing it.
    ///
    /// "Not right now" and "this was never me" are different statements. A
    /// system that only offers delete makes people throw away a part of
    /// themselves to quieten it for a month.
    public func setPaused(_ isPaused: Bool, forDirectionID id: UUID?) {
        mutateDirection(id) { $0.isPaused = isPaused }
    }

    public func setExperimental(_ isExperimental: Bool, forDirectionID id: UUID?) {
        mutateDirection(id) { $0.isExperimental = isExperimental }
    }

    public func removeDirection(id: UUID) {
        system.directions.removeAll { $0.id == id }
        liftOverride(for: .styleDirection(id))
        persist()
    }

    // MARK: - Fit rules

    @discardableResult
    public func addFitRule(
        about subject: FitSubject,
        saying wording: String,
        stance: FitRuleStance,
        appliesTo categories: Set<ClosetCategory> = []
    ) -> UUID? {
        guard !wording.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        let rule = FitRule(subject: subject, wording: wording, stance: stance, appliesTo: categories)
        system.fitRules.append(rule)
        persist()
        return rule.id
    }

    public func setPaused(_ isPaused: Bool, forFitRuleID id: UUID?) {
        mutateFitRule(id) { $0.isPaused = isPaused }
    }

    public func removeFitRule(id: UUID) {
        system.fitRules.removeAll { $0.id == id }
        liftOverride(for: .fitRule(id))
        persist()
    }

    // MARK: - Today only

    /// Sets a direction aside for the rest of today, and no longer.
    public func suspendForToday(directionID: UUID, saying reason: String = "", at now: Date? = nil) {
        suspendForToday(subject: .styleDirection(directionID), saying: reason, at: now)
    }

    /// Sets a fit rule aside for the rest of today, and no longer.
    ///
    /// A rule marked `isHardConstraint` is deliberately unaffected. Those are
    /// not moods — they are the ones somebody set because the alternative does
    /// not work for them, and a bad afternoon should not be able to switch one
    /// off.
    public func suspendForToday(fitRuleID: UUID, saying reason: String = "", at now: Date? = nil) {
        suspendForToday(subject: .fitRule(fitRuleID), saying: reason, at: now)
    }

    private func suspendForToday(subject: OverrideSubject, saying reason: String, at now: Date?) {
        let date = now ?? clock()
        session.add(
            SessionOverride.forTheRestOfToday(subject: subject, effect: .suspend, statement: reason, now: date)
        )
    }

    /// Puts something back before the day is out.
    public func liftOverride(for subject: OverrideSubject) {
        for override in session.overrides where override.subject == subject {
            session.remove(id: override.id)
        }
    }

    /// Drops overrides that have run out, so they do not pile up unseen.
    public func pruneExpiredOverrides(at now: Date? = nil) {
        session.pruneExpired(at: now ?? clock())
    }

    /// Whether something is set aside right now.
    public func isSetAsideToday(_ subject: OverrideSubject, at now: Date? = nil) -> Bool {
        session.isSuspended(subject, at: now ?? clock())
    }

    /// The person's own reason for setting something aside, if they gave one.
    public func reasonForSettingAside(_ subject: OverrideSubject, at now: Date? = nil) -> String? {
        let statement = session.activeOverride(for: subject, at: now ?? clock())?.statement.originalText
        guard let statement, !statement.isEmpty else { return nil }
        return statement
    }

    // MARK: - Writing

    private func mutateDirection(_ id: UUID?, _ change: (inout StyleDirection) -> Void) {
        guard let id, let index = system.directions.firstIndex(where: { $0.id == id }) else { return }
        change(&system.directions[index])
        persist()
    }

    private func mutateFitRule(_ id: UUID?, _ change: (inout FitRule) -> Void) {
        guard let id, let index = system.fitRules.firstIndex(where: { $0.id == id }) else { return }
        change(&system.fitRules[index])
        persist()
    }

    private func persist() {
        guard let store else { return }
        do {
            try store.save(system)
            storageProblem = nil
        } catch {
            storageProblem = "lumii could not save that change. it is still here in this session."
        }
    }
}
