import Foundation

// MARK: - The day

/// How long somebody will be sitting.
public enum SittingDuration: Sendable, Equatable, Codable, Hashable, Comparable {
    case unknown
    case minutes(Int)

    public static func hours(_ hours: Int) -> SittingDuration { .minutes(hours * 60) }

    public var minutes: Int? {
        switch self {
        case .unknown: nil
        case .minutes(let value): max(0, value)
        }
    }

    public static func < (lhs: SittingDuration, rhs: SittingDuration) -> Bool {
        (lhs.minutes ?? -1) < (rhs.minutes ?? -1)
    }
}

/// How much walking the day involves.
public enum WalkingDistance: String, Sendable, CaseIterable, Codable, Hashable {
    case unknown
    /// Door to car, car to door.
    case little
    /// A normal amount of city walking.
    case some
    /// Enough that shoes are a decision.
    case far
}

/// What the day is doing outside.
///
/// Deliberately coarse and deliberately optional. Lumii has no live weather —
/// WeatherKit needs a paid entitlement, which is Mariam's decision — so this is
/// something a person says or a fixture provides, and `nil` has to stay a real
/// answer that produces `unknown` rather than a quiet "warm enough".
public enum DayTemperature: String, Sendable, CaseIterable, Codable, Hashable {
    case cold
    case cool
    case mild
    case warm
    case hot
}

/// What Lumii knows about the day, for the pre-mortem to reason against.
///
/// Every field defaults to not-known. A pre-mortem run against an empty plan
/// must produce unknowns rather than reassurance, which is why there is no
/// "typical day" default hiding in here.
public struct DayPlan: Sendable, Equatable, Codable, Hashable {
    public var sittingFor: SittingDuration
    public var walking: WalkingDistance
    public var weather: DayTemperature?
    /// How long the person is out, when they have said.
    public var outForMinutes: Int?

    public init(
        sittingFor: SittingDuration = .unknown,
        walking: WalkingDistance = .unknown,
        weather: DayTemperature? = nil,
        outForMinutes: Int? = nil
    ) {
        self.sittingFor = sittingFor
        self.walking = walking
        self.weather = weather
        self.outForMinutes = outForMinutes
    }
}

// MARK: - The findings

/// The six ways a day in an outfit goes wrong.
public enum PreMortemConcern: String, Sendable, CaseIterable, Codable, Hashable {
    /// Hours in a chair in something with no give.
    case sitting
    /// Walking, stairs, carrying, reaching.
    case movement
    /// What shows, and what shows through.
    case coverage
    /// Warm enough, dry enough.
    case weather
    /// Straps, bands, and what a neckline needs underneath.
    case support
    /// Whether it lasts the length of the day.
    case duration

    public var displayName: String {
        switch self {
        case .sitting: "sitting"
        case .movement: "moving around"
        case .coverage: "coverage"
        case .weather: "the weather"
        case .support: "support"
        case .duration: "the length of the day"
        }
    }
}

/// What the check concluded.
public enum PreMortemVerdict: String, Sendable, CaseIterable, Codable, Hashable {
    /// Worth a sentence before leaving.
    case worthKnowing
    /// Lumii does not have the facts. A first-class answer, not a failure.
    case unknown
    /// Nothing to say about this one.
    case fine

    public var displayName: String {
        switch self {
        case .worthKnowing: "worth knowing"
        case .unknown: "lumii can't tell"
        case .fine: "fine"
        }
    }

    /// Miller's Law applied to a list somebody reads while late. What matters
    /// is first; what Lumii cannot answer is last, because an unknown is
    /// context rather than an instruction.
    public var readingOrder: Int {
        switch self {
        case .worthKnowing: 0
        case .unknown: 1
        case .fine: 2
        }
    }
}

/// How firmly a finding can be stated.
///
/// Taken from the provenance of the attribute it rests on, never chosen by the
/// phrasing. An inference cannot be promoted to a certainty by wording it
/// confidently, which is the whole reason this is derived rather than set.
public enum PreMortemConfidence: String, Sendable, CaseIterable, Codable, Hashable {
    /// The person told Lumii this.
    case stated
    /// Lumii worked it out and could be wrong.
    case likely
    /// There is nothing to go on.
    case noBasis
}

/// One answer, in a sentence somebody can act on.
public struct PreMortemFinding: Sendable, Equatable, Codable, Hashable {
    public let concern: PreMortemConcern
    public let verdict: PreMortemVerdict
    public let confidence: PreMortemConfidence
    /// What Lumii has to say, in plain language. Lowercase, except for the
    /// person's own names for their garments.
    public let sentence: String
    /// What would turn an unknown into an answer, in the person's terms.
    /// Always filled for an unknown: "lumii doesn't know" without "and here is
    /// what would settle it" is a shrug.
    public let whatWouldSettleIt: String

    public init(
        concern: PreMortemConcern,
        verdict: PreMortemVerdict,
        confidence: PreMortemConfidence,
        sentence: String,
        whatWouldSettleIt: String = ""
    ) {
        self.concern = concern
        self.verdict = verdict
        self.confidence = confidence
        self.sentence = sentence
        self.whatWouldSettleIt = whatWouldSettleIt
    }
}

// MARK: - The check

/// "If today goes wrong in this outfit, how?"
///
/// Deliberately a pre-mortem rather than a score. A number out of ten tells
/// somebody nothing they can act on at 7am; "you are sitting for six hours and
/// those trousers have no give" is a decision. Nothing here ranks an outfit,
/// and nothing here judges a body.
///
/// **Every concern is answered every time**, including with `unknown`. A check
/// that quietly disappears when it has nothing to say is indistinguishable from
/// one that passed, and the difference between "these are fine to sit in" and
/// "lumii has no idea whether these are fine to sit in" is the entire value of
/// the feature.
///
/// Pure, deterministic, and `Domain`-only. It runs on every recommendation, so
/// it must give the same answer twice, and it imports nothing but Foundation.
public enum OutfitPreMortem {

    /// Runs every check against one outfit and one day.
    public static func check(outfit: Outfit, closet: [ClosetItem], plan: DayPlan) -> [PreMortemFinding] {
        let worn = wornItems(in: outfit, from: closet)
        let findings = [
            sitting(worn, plan),
            movement(worn, plan),
            coverage(worn),
            weather(worn, plan),
            support(worn),
            duration(worn, plan)
        ]
        // Stable within a verdict: the concern order is declaration order, so
        // two runs of the same input read identically.
        return findings.sorted { left, right in
            if left.verdict.readingOrder != right.verdict.readingOrder {
                return left.verdict.readingOrder < right.verdict.readingOrder
            }
            return concernOrder(left.concern) < concernOrder(right.concern)
        }
    }

    /// The single line worth putting on screen, or nothing.
    ///
    /// Returns nil when there is nothing worth knowing. Saying nothing is a
    /// valid output — a pre-mortem that always produces a warning trains people
    /// to skip it, and then it is not there when it matters.
    public static func headline(_ findings: [PreMortemFinding]) -> String? {
        findings.first { $0.verdict == .worthKnowing }?.sentence
    }

    // MARK: Checks

    private static func sitting(_ worn: [ClosetItem], _ plan: DayPlan) -> PreMortemFinding {
        guard let minutes = plan.sittingFor.minutes, minutes >= 90 else {
            return PreMortemFinding(
                concern: .sitting,
                verdict: .fine,
                confidence: .noBasis,
                sentence: "not a long enough sit for this to matter."
            )
        }

        let candidates = worn.filter { $0.category == .bottom || $0.category == .dress }
        guard let rigid = candidates.first(where: { ($0.attributes.stretch?.value ?? .high) <= .slight }),
              let stretch = rigid.attributes.stretch
        else {
            let unknowns = candidates.filter { $0.attributes.stretch == nil }
            guard let unknown = unknowns.first else {
                return PreMortemFinding(
                    concern: .sitting,
                    verdict: .fine,
                    confidence: .stated,
                    sentence: "enough give to sit in."
                )
            }
            return PreMortemFinding(
                concern: .sitting,
                verdict: .unknown,
                confidence: .noBasis,
                sentence: "lumii does not know how much \(unknown.name) gives.",
                whatWouldSettleIt: "you would know from having sat in it. add a fit note and lumii will remember."
            )
        }

        let hours = minutes / 60
        let stated = stretch.isUserConfirmed
        return PreMortemFinding(
            concern: .sitting,
            verdict: .worthKnowing,
            confidence: stated ? .stated : .likely,
            sentence: stated
                ? "\(rigid.name) has no real give, and you are sitting for about \(hours) hours."
                : "\(rigid.name) looks like it has little give, and you are sitting for about \(hours) hours.",
            whatWouldSettleIt: stated ? "" : "lumii read this rather than being told it."
        )
    }

    private static func movement(_ worn: [ClosetItem], _ plan: DayPlan) -> PreMortemFinding {
        guard plan.walking == .far else {
            return PreMortemFinding(
                concern: .movement,
                verdict: .fine,
                confidence: .noBasis,
                sentence: "not enough walking for shoes to be the decision."
            )
        }
        guard let shoes = worn.first(where: { $0.category == .shoes }) else {
            return PreMortemFinding(
                concern: .movement,
                verdict: .unknown,
                confidence: .noBasis,
                sentence: "there are no shoes in this look, so lumii cannot say how far it walks.",
                whatWouldSettleIt: "add the shoes you are actually wearing."
            )
        }
        guard let construction = shoes.attributes.footConstruction else {
            return PreMortemFinding(
                concern: .movement,
                verdict: .unknown,
                confidence: .noBasis,
                sentence: "lumii does not know how \(shoes.name) is built.",
                whatWouldSettleIt: "say whether they are flat, heeled, or trainers."
            )
        }

        let hard: Set<FootConstruction> = [.heeled, .openSandal]
        guard hard.contains(construction.value) else {
            return PreMortemFinding(
                concern: .movement,
                verdict: .fine,
                confidence: construction.isUserConfirmed ? .stated : .likely,
                sentence: "\(shoes.name) will take the walking."
            )
        }
        let stated = construction.isUserConfirmed
        return PreMortemFinding(
            concern: .movement,
            verdict: .worthKnowing,
            confidence: stated ? .stated : .likely,
            sentence: stated
                ? "you are walking a long way in \(shoes.name)."
                : "\(shoes.name) looks like a \(construction.value.displayName), and you are walking a long way.",
            whatWouldSettleIt: stated ? "" : "lumii read this off the photo rather than being told it."
        )
    }

    private static func coverage(_ worn: [ClosetItem]) -> PreMortemFinding {
        let outerLayers = worn.filter { $0.category == .top || $0.category == .dress }
        guard let sheer = outerLayers.first(where: { ($0.attributes.opacity?.value.showsWhatIsUnderneath ?? false) }),
              let opacity = sheer.attributes.opacity
        else {
            let unknown = outerLayers.first { $0.attributes.opacity == nil }
            guard let unknown else {
                return PreMortemFinding(
                    concern: .coverage,
                    verdict: .fine,
                    confidence: .stated,
                    sentence: "nothing here reads through."
                )
            }
            return PreMortemFinding(
                concern: .coverage,
                verdict: .unknown,
                confidence: .noBasis,
                sentence: "lumii does not know how sheer \(unknown.name) is.",
                whatWouldSettleIt: "a photograph cannot show this reliably. say whether you can see through it."
            )
        }

        let hasBaseLayer = worn.contains { item in
            item.id != sheer.id
                && (item.roles.contains(.baseLayer) || item.roles.contains(.cami) || item.roles.contains(.slip))
                && !(item.attributes.opacity?.value.showsWhatIsUnderneath ?? true)
        }
        guard !hasBaseLayer else {
            return PreMortemFinding(
                concern: .coverage,
                verdict: .fine,
                confidence: .stated,
                sentence: "there is something opaque underneath \(sheer.name)."
            )
        }

        let stated = opacity.isUserConfirmed
        return PreMortemFinding(
            concern: .coverage,
            verdict: .worthKnowing,
            confidence: stated ? .stated : .likely,
            sentence: stated
                ? "\(sheer.name) is sheer, and there is nothing underneath it in this look."
                : "\(sheer.name) looks sheer, and there is nothing underneath it in this look.",
            whatWouldSettleIt: stated ? "" : "lumii read this off the photo rather than being told it."
        )
    }

    private static func weather(_ worn: [ClosetItem], _ plan: DayPlan) -> PreMortemFinding {
        // No live weather anywhere in Lumii, and no guessing from a date. An
        // absent forecast is an unknown, never a pass.
        guard let temperature = plan.weather else {
            return PreMortemFinding(
                concern: .weather,
                verdict: .unknown,
                confidence: .noBasis,
                sentence: "lumii does not know what the weather is doing.",
                whatWouldSettleIt: "tell lumii whether it is cold out and it will factor that in."
            )
        }
        guard temperature == .cold || temperature == .cool else {
            return PreMortemFinding(
                concern: .weather,
                verdict: .fine,
                confidence: .stated,
                sentence: "not cold enough for warmth to be the problem."
            )
        }

        let known = worn.compactMap(\.warmthAttribute)
        guard !known.isEmpty else {
            return PreMortemFinding(
                concern: .weather,
                verdict: .unknown,
                confidence: .noBasis,
                sentence: "lumii does not know how warm any of this is.",
                whatWouldSettleIt: "set the warmth on a piece or two and lumii can answer this."
            )
        }

        let total = known.reduce(0) { $0 + $1.value.rawValue }
        let needed = temperature == .cold ? 6 : 4
        guard total < needed else {
            return PreMortemFinding(
                concern: .weather,
                verdict: .fine,
                confidence: known.allSatisfy(\.isUserConfirmed) ? .stated : .likely,
                sentence: "warm enough for a \(temperature.rawValue) day."
            )
        }
        let stated = known.allSatisfy(\.isUserConfirmed)
        return PreMortemFinding(
            concern: .weather,
            verdict: .worthKnowing,
            confidence: stated ? .stated : .likely,
            sentence: stated
                ? "this comes up short for a \(temperature.rawValue) day."
                : "this looks light for a \(temperature.rawValue) day.",
            whatWouldSettleIt: stated ? "" : "some of the warmth here is lumii's reading rather than yours."
        )
    }

    private static func support(_ worn: [ClosetItem]) -> PreMortemFinding {
        let needsSomethingSpecial: Set<Neckline> = [.strapless, .halter, .oneShoulder, .offShoulder, .racerback, .deepV]
        let candidates = worn.filter { $0.category == .top || $0.category == .dress }

        guard let awkward = candidates.first(where: {
            guard let neckline = $0.attributes.neckline?.value else { return false }
            return needsSomethingSpecial.contains(neckline)
        }), let neckline = awkward.attributes.neckline else {
            let unknown = candidates.first { $0.attributes.neckline == nil }
            guard let unknown else {
                return PreMortemFinding(
                    concern: .support,
                    verdict: .fine,
                    confidence: .stated,
                    sentence: "nothing here needs a different bra."
                )
            }
            return PreMortemFinding(
                concern: .support,
                verdict: .unknown,
                confidence: .noBasis,
                sentence: "lumii does not know how \(unknown.name) is cut at the neck.",
                whatWouldSettleIt: "say whether it is strapless, halter, or ordinary."
            )
        }

        // Only the *construction* of what is worn is considered. Lumii holds no
        // body data, no measurements, and no size, and this check must never
        // become a reason to start.
        let solved = worn.contains { item in
            item.roles.contains(.convertibleBra)
                || item.roles.contains(.stickOnBra)
                || item.roles.contains(.bralette) && neckline.value == .deepV
        }
        guard !solved else {
            return PreMortemFinding(
                concern: .support,
                verdict: .fine,
                confidence: .stated,
                sentence: "the foundation in this look works with \(awkward.name)."
            )
        }
        guard worn.contains(where: { $0.roles.contains(.bra) }) else {
            return PreMortemFinding(
                concern: .support,
                verdict: .unknown,
                confidence: .noBasis,
                sentence: "\(awkward.name) is \(neckline.value.displayName), and there is no foundation in this look.",
                whatWouldSettleIt: "add what you are wearing underneath and lumii can check the straps."
            )
        }

        let stated = neckline.isUserConfirmed
        return PreMortemFinding(
            concern: .support,
            verdict: .worthKnowing,
            confidence: stated ? .stated : .likely,
            sentence: stated
                ? "\(awkward.name) is \(neckline.value.displayName), so an ordinary bra's straps will show."
                : "\(awkward.name) looks \(neckline.value.displayName), so an ordinary bra's straps may show.",
            whatWouldSettleIt: stated ? "" : "lumii read the neckline rather than being told it."
        )
    }

    private static func duration(_ worn: [ClosetItem], _ plan: DayPlan) -> PreMortemFinding {
        guard let minutes = plan.outForMinutes else {
            return PreMortemFinding(
                concern: .duration,
                verdict: .unknown,
                confidence: .noBasis,
                sentence: "lumii does not know how long you are out for.",
                whatWouldSettleIt: "say how long the day is and lumii will think about the end of it, not just the start."
            )
        }
        guard minutes >= 600 else {
            return PreMortemFinding(
                concern: .duration,
                verdict: .fine,
                confidence: .stated,
                sentence: "a normal-length day."
            )
        }
        guard let heavy = worn.first(where: { ($0.attributes.weight?.value ?? .light) >= .heavy }),
              let weight = heavy.attributes.weight
        else {
            return PreMortemFinding(
                concern: .duration,
                verdict: .fine,
                confidence: .likely,
                sentence: "nothing here gets heavy over a long day."
            )
        }
        let stated = weight.isUserConfirmed
        return PreMortemFinding(
            concern: .duration,
            verdict: .worthKnowing,
            confidence: stated ? .stated : .likely,
            sentence: "you are out for over ten hours, and \(heavy.name) is heavy to carry all of it.",
            whatWouldSettleIt: stated ? "" : "lumii read the weight rather than being told it."
        )
    }

    // MARK: Reading the outfit

    private static func wornItems(in outfit: Outfit, from closet: [ClosetItem]) -> [ClosetItem] {
        let byID = Dictionary(closet.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return outfit.layers.compactMap { layer in
            layer.itemID.flatMap { byID[$0] }
        }
    }

    private static func concernOrder(_ concern: PreMortemConcern) -> Int {
        PreMortemConcern.allCases.firstIndex(of: concern) ?? 0
    }
}
