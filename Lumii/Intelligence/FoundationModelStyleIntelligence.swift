import Foundation
import FoundationModels

// MARK: - Availability

/// The gate in front of the on-device model.
///
/// Kept as a pure mapping so it can be exercised without the model actually
/// being installed: the tests hand it an `Availability` value and check what
/// Lumii would do, which is the part that has to be right on a device where
/// Apple Intelligence is switched off.
enum ModelAvailabilityGate {

    /// Why the model cannot be used, or nil when it can.
    static func unavailability(
        for availability: SystemLanguageModel.Availability,
        supportsLocale: Bool
    ) -> ModelUnavailability? {
        switch availability {
        case .available:
            return supportsLocale ? nil : .unsupportedLanguage
        case .unavailable(let reason):
            switch reason {
            case .deviceNotEligible: return .deviceNotEligible
            case .appleIntelligenceNotEnabled: return .appleIntelligenceNotEnabled
            case .modelNotReady: return .modelNotReady
            @unknown default: return .modelNotReady
            }
        @unknown default:
            return .modelNotReady
        }
    }

    /// The live answer for this device, right now.
    static func current(locale: Locale = .current) -> ModelUnavailability? {
        let model = SystemLanguageModel.default
        return unavailability(for: model.availability, supportsLocale: model.supportsLocale(locale))
    }
}

// MARK: - Timeout

/// A stylist that hangs is worse than a fast plain answer, so every model call
/// races a clock and loses ties to the deterministic parser.
enum StyleIntelligenceTimeout {
    static func run<Value: Sendable>(
        seconds: Double,
        operation: @escaping @Sendable () async throws -> Value
    ) async throws -> Value {
        guard seconds > 0 else { throw StyleIntelligenceError.timedOut(seconds: seconds) }
        return try await withThrowingTaskGroup(of: Value.self) { group in
            group.addTask { try await operation() }
            group.addTask {
                try await Task.sleep(for: .seconds(seconds))
                throw StyleIntelligenceError.timedOut(seconds: seconds)
            }
            defer { group.cancelAll() }
            guard let first = try await group.next() else {
                throw StyleIntelligenceError.timedOut(seconds: seconds)
            }
            return first
        }
    }
}

// MARK: - The shape the model is allowed to answer in

/// The model's answer is constrained to these types *while it decodes*, so
/// there is no JSON, no string parsing, and no "the model returned something
/// unparseable" failure mode for the shape itself.

@Generable
enum ModelWarmth: String, Sendable {
    case notMentioned
    case cold
    case cool
    case mild
    case warm
    case hot
    case changesThroughTheDay
}

@Generable
enum ModelCoverage: String, Sendable {
    case notMentioned
    case moreCovered
    case lessCovered
    case stomachCovered
    case armsCovered
    case legsCovered
    case backCovered
}

@Generable
enum ModelEffort: String, Sendable {
    case notMentioned
    case fastClothesAndShoes
    case outfitWithLayers
    case theFullLook
}

@Generable
enum ModelMovement: String, Sendable {
    case sitting
    case sittingAfterEating
    case walking
    case standingForALongTime
    case stairs
    case reaching
    case bending
    case dancing
    case driving
    case cycling
    case sports
    case carryingThings
}

@Generable
enum ModelBodyState: String, Sendable {
    case bloated
    case tender
    case tired
    case sensorySensitive
    case runningHot
    case runningCold
    case swollen
    case wantingToFeelHeldIn
    case avoidingAnythingTight
    case soreFeet
}

@Generable
enum ModelComfort: String, Sendable {
    case looseWaistband
    case noTightBand
    case softFabricOnly
    case nothingItchy
    case breathable
    case supportive
    case easyBathroomAccess
    case noAdhesives
    case shoesForDistance
}

@Generable
enum ModelIntent: String, Sendable {
    case effortless
    case softFeminine
    case preppyPolished
    case aLittleHot
    case workAppropriate
    case authoritative
    case blendIn
    case playful
    case lowEffort
    case experimental
    case photoReady
    case freeToMove
}

/// One reading of a fresh request.
@Generable
struct ModelRequestReading: Sendable {

    @Guide(description: "Each thing the person said they will be doing, in the order they said it, in their own words. Two or three words each. Empty if they named none.", .maximumCount(4))
    var activities: [String]

    @Guide(description: "A named event, in their own words, such as a wedding, an interview, or work. Empty string if they named none.")
    var occasion: String

    @Guide(description: "Physical demands the day makes on the clothes. Only what the words support.", .maximumCount(6))
    var movement: [ModelMovement]

    @Guide(description: "How the person said their own body feels today. Only include what they actually said about themselves.", .maximumCount(3))
    var bodyState: [ModelBodyState]

    @Guide(description: "Practical requirements for the clothes to work.", .maximumCount(5))
    var comfort: [ModelComfort]

    @Guide(description: "What they asked to have covered or shown. Use notMentioned unless they said so.")
    var coverage: ModelCoverage

    @Guide(description: "How warm the clothes must be for the weather. Use notMentioned unless the weather itself was mentioned.")
    var warmth: ModelWarmth

    @Guide(description: "How much getting ready they want to do. Use notMentioned unless they said.")
    var effort: ModelEffort

    @Guide(description: "How they want to look or come across.", .maximumCount(3))
    var intent: [ModelIntent]

    @Guide(description: "Words from the request that genuinely have more than one meaning here and that you could not settle, quoted exactly as written. Usually empty.", .maximumCount(2))
    var ambiguousWords: [String]
}

@Generable
enum ModelFollowUpKind: String, Sendable {
    case adjustTheWholeLook
    case replaceOnePiece
    case keepOnePiece
    case removeOnePiece
    case askAQuestion
    case seeItDifferently
    case unclear
}

@Generable
enum ModelAxis: String, Sendable {
    case notApplicable
    case warmth
    case formality
    case coverage
    case comfort
    case support
    case boldness
    case effort
    case freedomToMove
}

@Generable
enum ModelDirection: String, Sendable {
    case notApplicable
    case more
    case less
}

@Generable
enum ModelSlot: String, Sendable {
    case notApplicable
    case foundation
    case mainGarment
    case functionalLayer
    case shoesAndSocks
    case accessory
    case practicalExtra
}

@Generable
enum ModelQuestion: String, Sendable {
    case notApplicable
    case whatMightNotWork
    case whyThisWasChosen
    case whatItNeedsUnderneath
    case whetherItSuitsTheWeather
}

/// One reading of an edit to a look that is already on screen.
@Generable
struct ModelFollowUpReading: Sendable {

    @Guide(description: "What the person is asking for.")
    var kind: ModelFollowUpKind

    @Guide(description: "Which way the whole look should move. notApplicable unless they asked for a change of degree.")
    var axis: ModelAxis

    @Guide(description: "Whether they want more or less of that. notApplicable unless an axis was named.")
    var direction: ModelDirection

    @Guide(description: "The part of the outfit they named. notApplicable if they named none.")
    var slot: ModelSlot

    @Guide(description: "Parts of the outfit they said to keep exactly as they are.", .maximumCount(3))
    var keep: [ModelSlot]

    @Guide(description: "What they are asking about. notApplicable unless they asked a question.")
    var question: ModelQuestion
}

// MARK: - The implementation

/// Apple's on-device model, used as an enhancement over the rules parser and
/// never as a dependency.
///
/// Everything about it is defensive: availability is checked before a session
/// is opened, the answer is constrained to a Swift type during decoding rather
/// than parsed out of prose, the call races a timeout, and every failure is a
/// typed `StyleIntelligenceError` the composed intelligence can turn into an
/// honest `IntelligenceSource`.
public struct FoundationModelStyleIntelligence: StyleIntelligence {

    /// Long enough for a short request on a warm model, short enough that a
    /// user waiting on it never wonders whether the app has stopped.
    public static let defaultTimeout: TimeInterval = 8

    private let timeout: TimeInterval
    private let locale: Locale
    /// Injected so the unavailable path can be exercised on any machine,
    /// including one where the model *is* installed.
    private let unavailability: @Sendable () -> ModelUnavailability?

    public init(timeout: TimeInterval = defaultTimeout, locale: Locale = .current) {
        self.timeout = timeout
        self.locale = locale
        self.unavailability = { ModelAvailabilityGate.current(locale: locale) }
    }

    init(
        timeout: TimeInterval,
        locale: Locale = .current,
        unavailability: @escaping @Sendable () -> ModelUnavailability?
    ) {
        self.timeout = timeout
        self.locale = locale
        self.unavailability = unavailability
    }

    // MARK: StyleIntelligence

    public func understand(_ text: String, in moment: RequestMoment) async throws -> StyleUnderstanding {
        guard !RequestTextScanner(text).isEmpty else { throw StyleIntelligenceError.emptyRequest }
        try gate()

        let timeout = timeout
        let prompt = Self.requestPrompt(for: text, in: moment)
        let reading = try await StyleIntelligenceTimeout.run(seconds: timeout) {
            let session = LanguageModelSession(instructions: Self.requestInstructions)
            do {
                return try await session.respond(
                    to: prompt,
                    generating: ModelRequestReading.self,
                    options: GenerationOptions(sampling: .greedy, maximumResponseTokens: 512)
                ).content
            } catch let error as StyleIntelligenceError {
                throw error
            } catch {
                throw StyleIntelligenceError.failed(String(describing: error))
            }
        }

        return ModelReadingMapper.understanding(from: reading, of: text, in: moment)
    }

    public func interpretFollowUp(
        _ text: String,
        to look: LookContext,
        in moment: RequestMoment
    ) async throws -> FollowUpUnderstanding {
        guard !RequestTextScanner(text).isEmpty else { throw StyleIntelligenceError.emptyRequest }
        try gate()

        let timeout = timeout
        let prompt = Self.followUpPrompt(for: text, to: look)
        let reading = try await StyleIntelligenceTimeout.run(seconds: timeout) {
            let session = LanguageModelSession(instructions: Self.followUpInstructions)
            do {
                return try await session.respond(
                    to: prompt,
                    generating: ModelFollowUpReading.self,
                    options: GenerationOptions(sampling: .greedy, maximumResponseTokens: 256)
                ).content
            } catch let error as StyleIntelligenceError {
                throw error
            } catch {
                throw StyleIntelligenceError.failed(String(describing: error))
            }
        }

        return ModelReadingMapper.followUp(from: reading, of: text, to: look, in: moment)
    }

    // MARK: Prompts

    private func gate() throws {
        if let reason = unavailability() {
            throw StyleIntelligenceError.modelUnavailable(reason)
        }
    }

    /// Short on purpose. The on-device context window is small, and every token
    /// spent restating the schema is a token not spent on the user's sentence.
    static let requestInstructions = """
        You label short, messy sentences about getting dressed.
        Only record what the words support. If something was not mentioned, \
        use the notMentioned option or an empty list. Guessing is worse than \
        leaving a field empty.
        The word "hot" can mean the weather, how the person's body feels, or \
        how they want to look. If the sentence does not settle it, put it in \
        ambiguousWords instead of choosing.
        Never repeat the person's sentence back.
        """

    static let followUpInstructions = """
        The person is looking at an outfit and asking for a change to it.
        Decide what kind of change, and which part of the outfit it touches.
        A question about the outfit is never a change to it.
        If you cannot tell, answer unclear rather than guessing.
        """

    static func requestPrompt(for text: String, in moment: RequestMoment) -> String {
        "It is \(moment.timeOfDay.displayName). They wrote: \(text)"
    }

    static func followUpPrompt(for text: String, to look: LookContext) -> String {
        let worn = look.worn
            .sorted { $0.slot < $1.slot }
            .map { "\($0.slot.rawValue): \($0.displayName)" }
            .joined(separator: "; ")
        return "They are wearing — \(worn). They said: \(text)"
    }
}
