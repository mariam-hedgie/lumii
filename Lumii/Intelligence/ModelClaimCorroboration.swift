import Foundation

/// The gate between what the on-device model said and what Lumii will repeat
/// back to the user as their own constraint.
///
/// ## Why this exists
///
/// Constrained decoding constrains the *shape* of an answer, not its
/// truthfulness, and a `@Guide` description is guidance rather than
/// enforcement. Observed on this machine, with the model available and
/// answering in about two seconds:
///
/// - "Just going to the library." produced `bodyState: tired`,
///   `comfort: breathable` and `intent: workAppropriate`. The sentence says
///   none of those things.
/// - "Work all day then drinks, I want to be warm later." produced
///   `warmth: hot` — the opposite end of the axis from the word the user
///   actually wrote — and an `occasion` of the literal string `"notMentioned"`,
///   a schema placeholder leaking out of a sibling enum into a free-text field.
/// - "Dinner after class, cute but I need to walk, and it might rain later."
///   produced `warmth: hot` and `coverage: lessCovered`, and missed the rain.
///
/// Every one of those is a claim about the user's body or the weather that the
/// user never made, which `CLAUDE.md` forbids outright, and each arrived at
/// medium or high confidence where it would have been shown as an editable
/// chip reading as though Lumii had understood something.
///
/// ## The rule
///
/// **The model may interpret a subject the user raised. It may not raise one
/// the user did not.**
///
/// Lumii already owns a substantial lexicon of the words that signal each kind
/// of constraint. That lexicon is the corroborator: if nothing in the request
/// so much as mentions warmth, then a warmth claim did not come from the
/// request, and it is dropped rather than shown. Where the user's own word is
/// matched directly, that reading also *outranks* a contradicting model value
/// on a single-valued axis — an anchored quote beats an unanchored inference.
///
/// This is the same discipline `Vision/` already applies to photographs:
/// propose, never assert, and never claim what the source cannot support.
enum ModelClaimCorroboration {

    // MARK: Subjects

    /// The lexical rules that can produce a constraint of this kind. Built from
    /// the same lexicon the deterministic parser reads, so the two can never
    /// drift apart into disagreeing about what a word means.
    private static func rules(raising kind: ConstraintKind) -> [LexicalRule] {
        StyleLexicon.all.filter { rule in
            switch rule.outcome {
            case .constraints(let values):
                return values.contains { $0.kind == kind }
            case .leaning(let value, let alternatives):
                return value.kind == kind || alternatives.contains { $0.kind == kind }
            case .ambiguity(_, let candidates):
                return candidates.contains { $0.kind == kind }
            case .activity(let profile):
                // A named activity legitimately raises what it asks of clothes:
                // "dinner" really does mean sitting after eating. That is a rule
                // Lumii owns, not something the model invented.
                switch kind {
                case .movement: return !profile.movement.isEmpty
                case .comfort: return !profile.comfort.isEmpty
                default: return false
                }
            case .timeSpan:
                return kind == .timeWindow
            }
        }
    }

    /// Did the request mention this subject at all?
    static func subjectRaised(_ kind: ConstraintKind, in text: String) -> Bool {
        let scanner = RequestTextScanner(text)
        guard !scanner.isEmpty else { return false }
        return rules(raising: kind).contains { !scanner.matches(of: $0.phrase).isEmpty }
    }

    /// The reading the lexicon takes directly from the user's own words for
    /// this kind, if it takes one. Only unnegated, unambiguous matches count —
    /// a word Lumii itself considers ambiguous cannot be used to overrule
    /// anything.
    static func directReading(of kind: ConstraintKind, in text: String) -> ConstraintValue? {
        var scanner = RequestTextScanner(text)
        guard !scanner.isEmpty else { return nil }

        var best: (value: ConstraintValue, confidence: Confidence)?

        for rule in rules(raising: kind) {
            guard let range = scanner.matches(of: rule.phrase).first else { continue }
            guard !(rule.negation == .excludes && scanner.isNegated(range, cues: StyleCues.negation)) else { continue }

            let candidate: ConstraintValue?
            switch rule.outcome {
            case .constraints(let values):
                candidate = values.first { $0.kind == kind }
            case .leaning(let value, _):
                candidate = value.kind == kind ? value : nil
            case .ambiguity, .activity, .timeSpan:
                candidate = nil
            }

            guard let candidate else { continue }
            var confidence = rule.confidence
            if scanner.hedgeWord(before: range, cues: StyleCues.hedge) != nil {
                confidence = confidence.downgraded
            }
            if best == nil || confidence > best!.confidence {
                best = (candidate, confidence)
            }
            scanner.claim(range)
        }

        return best?.value
    }

    // MARK: The gate

    /// Kinds where a claim asserts something about the person or the weather.
    /// These are the ones Lumii must not let the model invent, because a wrong
    /// one is not a worse outfit — it is Lumii telling the user something about
    /// their own body or their own day that they never said.
    private static let assertive: Set<ConstraintKind> = [
        .bodyState, .comfort, .coverage, .warmth, .effortScope, .intent, .movement
    ]

    /// What a kind is *about*, said the way the drop reason needs it. Distinct
    /// from `groupTitle`, which is a chip heading rather than a subject.
    private static func subject(_ kind: ConstraintKind) -> String {
        switch kind {
        case .occasion: "an occasion"
        case .activity: "what you're doing"
        case .movement: "how you'll be moving"
        case .bodyState: "how your body feels"
        case .comfort: "what the clothes have to do"
        case .coverage: "coverage"
        case .warmth: "the weather or how warm to be"
        case .effortScope: "how much getting ready you want"
        case .intent: "how you want to come across"
        case .timeWindow: "how long the day is"
        }
    }

    /// Filters and corrects a model's constraints against what the request
    /// actually says.
    ///
    /// - Parameters:
    ///   - constraints: everything the model proposed, already mapped.
    ///   - text: the user's words, exactly as typed.
    ///   - activities: activities read out of the request. One with a known
    ///     profile legitimately raises the demands that profile carries —
    ///     "dinner" really does mean sitting after eating. One Lumii knows
    ///     nothing about ("going") licenses nothing.
    /// - Returns: the surviving constraints, and a plain-language note for each
    ///   claim that was dropped so the drop is auditable rather than silent.
    static func corroborate(
        _ constraints: [ExtractedConstraint],
        against text: String,
        namedActivities activities: [ExtractedActivity]
    ) -> (kept: [ExtractedConstraint], dropped: [DroppedClaim]) {
        var kept: [ExtractedConstraint] = []
        var dropped: [DroppedClaim] = []

        // Cache per kind — scanning the lexicon is not free and a reading has
        // up to ten constraints of the same handful of kinds.
        var raised: [ConstraintKind: Bool] = [:]
        var direct: [ConstraintKind: ConstraintValue?] = [:]

        func isRaised(_ kind: ConstraintKind) -> Bool {
            if let cached = raised[kind] { return cached }
            let answer = subjectRaised(kind, in: text)
            raised[kind] = answer
            return answer
        }

        func directValue(_ kind: ConstraintKind) -> ConstraintValue? {
            if let cached = direct[kind] { return cached }
            let answer = directReading(of: kind, in: text)
            direct[kind] = answer
            return answer
        }

        let activityRaisesMovement = activities.contains { !$0.movementDemands.isEmpty }
        let activityRaisesComfort = activities.contains { !$0.comfortPriorities.isEmpty }

        for constraint in constraints {
            let kind = constraint.kind

            guard assertive.contains(kind) else {
                kept.append(constraint)
                continue
            }

            // Movement and comfort follow honestly from an activity Lumii has
            // a profile for. An activity it does not recognise is just a word.
            let activityCovers = switch kind {
            case .movement: activityRaisesMovement
            case .comfort: activityRaisesComfort
            default: false
            }

            guard isRaised(kind) || activityCovers else {
                dropped.append(
                    DroppedClaim(
                        value: constraint.value,
                        reason: "nothing in the request mentions \(subject(kind))"
                    )
                )
                continue
            }

            // An anchored quote outranks an unanchored inference on a
            // single-valued axis.
            if !kind.holdsMultipleValues,
               let anchored = directValue(kind),
               anchored != constraint.value {
                dropped.append(
                    DroppedClaim(
                        value: constraint.value,
                        reason: "the request says \(anchored.displayName) in the user's own words"
                    )
                )
                continue
            }

            kept.append(constraint)
        }

        return (kept, dropped)
    }

    /// A claim the model made that the request does not support.
    struct DroppedClaim: Sendable, Equatable, Hashable {
        let value: ConstraintValue
        let reason: String
    }

    // MARK: Placeholder leakage

    /// Values the schema uses to mean "the user did not say", which the model
    /// sometimes writes into a free-text field as though it were the answer.
    private static let placeholders: Set<String> = [
        "", "none", "notmentioned", "not mentioned", "notapplicable", "not applicable",
        "n/a", "na", "unknown", "unspecified", "nothing", "no occasion", "null", "nil"
    ]

    /// True when a free-text field holds a schema placeholder rather than
    /// something the user said.
    static func isPlaceholder(_ text: String) -> Bool {
        placeholders.contains(
            text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        )
    }
}
