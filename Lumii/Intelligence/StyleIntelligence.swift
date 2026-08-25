import Foundation

// MARK: - The seam

/// The language layer's only public entry point.
///
/// Everything downstream — Today, Search, the composer — depends on this
/// protocol and never on a concrete parser. That is what lets the on-device
/// model be an enhancement rather than a dependency: swapping
/// `FoundationModelStyleIntelligence` for `DeterministicStyleIntelligence`
/// changes the quality of the reading, never whether the feature works.
public protocol StyleIntelligence: Sendable {

    /// Reads a fresh request — a blank session — into editable constraints.
    ///
    /// - Parameters:
    ///   - text: exactly what the user typed. It is never normalised, edited or
    ///     replaced; it comes back verbatim on `StyleUnderstanding.originalText`.
    ///   - moment: lightweight ambient context (now, time of day, calendar).
    func understand(
        _ text: String,
        in moment: RequestMoment
    ) async throws -> StyleUnderstanding

    /// Reads an edit request *against a look that already exists*.
    ///
    /// "make it warmer" and "keep the pants but" are not requests for an outfit;
    /// they are requests to change one. Routing them through `understand` would
    /// throw away the thing they refer to.
    func interpretFollowUp(
        _ text: String,
        to look: LookContext,
        in moment: RequestMoment
    ) async throws -> FollowUpUnderstanding
}

// MARK: - Ambient context

public enum TimeOfDay: String, Sendable, CaseIterable, Codable, Hashable {
    case earlyMorning
    case morning
    case midday
    case afternoon
    case evening
    case night

    public var displayName: String {
        switch self {
        case .earlyMorning: "early morning"
        case .morning: "morning"
        case .midday: "midday"
        case .afternoon: "afternoon"
        case .evening: "evening"
        case .night: "night"
        }
    }

    /// The hour a window starting "now-ish" would sensibly begin at.
    var defaultStartHour: Int {
        switch self {
        case .earlyMorning: 6
        case .morning: 9
        case .midday: 12
        case .afternoon: 15
        case .evening: 18
        case .night: 21
        }
    }

    public static func at(_ date: Date, calendar: Calendar) -> TimeOfDay {
        switch calendar.component(.hour, from: date) {
        case 0..<6: .night
        case 6..<9: .earlyMorning
        case 9..<11: .morning
        case 11..<14: .midday
        case 14..<17: .afternoon
        case 17..<21: .evening
        default: .night
        }
    }
}

/// Ambient context a request is read against. Deliberately tiny: no location,
/// no calendar events, no forecast. Everything here is already on the device
/// and needs no permission.
public struct RequestMoment: Sendable, Equatable, Hashable {
    public let now: Date
    public let calendar: Calendar

    public init(now: Date = Date(), calendar: Calendar = Calendar(identifier: .gregorian)) {
        self.now = now
        self.calendar = calendar
    }

    public var timeOfDay: TimeOfDay { .at(now, calendar: calendar) }

    /// A date today at the given hour, used when the user names a part of the
    /// day rather than a clock time.
    public func today(atHour hour: Int, minute: Int = 0) -> Date {
        let start = calendar.startOfDay(for: now)
        return calendar.date(byAdding: .init(hour: hour, minute: minute), to: start)
            ?? now.addingTimeInterval(TimeInterval(hour * 3600))
    }
}

// MARK: - Which path produced the answer

/// Why the on-device model could not be used.
///
/// Mirrors `SystemLanguageModel.Availability.UnavailableReason` without
/// importing `FoundationModels`, so the protocol, the deterministic parser and
/// the tests never depend on the framework being present or the model being
/// downloaded.
public enum ModelUnavailability: String, Sendable, Equatable, Hashable, Codable, CaseIterable {
    case deviceNotEligible
    case appleIntelligenceNotEnabled
    case modelNotReady
    case unsupportedLanguage

    /// Plain language for a surface that has to tell the user why the reading
    /// is simpler than usual.
    public var explanation: String {
        switch self {
        case .deviceNotEligible: "this device can't run Apple Intelligence"
        case .appleIntelligenceNotEnabled: "Apple Intelligence is turned off"
        case .modelNotReady: "the on-device model is still downloading"
        case .unsupportedLanguage: "the on-device model doesn't support this language yet"
        }
    }
}

/// Which parser actually produced a reading — recorded, not guessed at, so the
/// UI can be honest instead of implying every reading is equally good.
public enum IntelligenceSource: Sendable, Equatable, Hashable, Codable {
    /// Apple's on-device model produced this, with constrained decoding.
    case onDeviceModel
    /// The lexicon-and-rules parser produced this, and was asked to directly.
    case deterministicRules
    /// The model was not usable, so the rules parser answered.
    case deterministicAfterModelUnavailable(ModelUnavailability)
    /// The model took too long, so the rules parser answered.
    case deterministicAfterModelTimeout(seconds: Double)
    /// The model failed or returned something unusable, so the rules parser answered.
    case deterministicAfterModelError(String)

    public var isModelBacked: Bool { self == .onDeviceModel }

    public var usedFallback: Bool {
        switch self {
        case .onDeviceModel, .deterministicRules: false
        default: true
        }
    }

    /// What to put under a "how Lumii read this" disclosure. Never claims the
    /// model was used when it was not.
    public var explanation: String {
        switch self {
        case .onDeviceModel:
            "Read on your device by Apple Intelligence."
        case .deterministicRules:
            "Read by Lumii's own rules, on your device."
        case .deterministicAfterModelUnavailable(let reason):
            "Read by Lumii's own rules — \(reason.explanation)."
        case .deterministicAfterModelTimeout(let seconds):
            "Read by Lumii's own rules — the on-device model took longer than \(Self.format(seconds))s."
        case .deterministicAfterModelError:
            "Read by Lumii's own rules — the on-device model couldn't answer."
        }
    }

    private static func format(_ seconds: Double) -> String {
        seconds == seconds.rounded() ? String(Int(seconds)) : String(format: "%.1f", seconds)
    }

    /// The fallback source that corresponds to a failure. Used by the composed
    /// intelligence so the record of *why* survives into the result.
    public static func fallback(after error: any Error) -> IntelligenceSource {
        switch error {
        case let styleError as StyleIntelligenceError:
            switch styleError {
            case .modelUnavailable(let reason): .deterministicAfterModelUnavailable(reason)
            case .timedOut(let seconds): .deterministicAfterModelTimeout(seconds: seconds)
            case .emptyRequest: .deterministicAfterModelError("empty request")
            case .unusableReading(let detail): .deterministicAfterModelError(detail)
            case .failed(let detail): .deterministicAfterModelError(detail)
            }
        case is CancellationError:
            .deterministicAfterModelError("cancelled")
        default:
            .deterministicAfterModelError(String(describing: type(of: error)))
        }
    }
}

// MARK: - Errors

public enum StyleIntelligenceError: Error, Sendable, Equatable, Hashable {
    /// There were no words to read.
    case emptyRequest
    case modelUnavailable(ModelUnavailability)
    case timedOut(seconds: Double)
    /// The model answered, but the answer mapped to nothing Lumii can use.
    case unusableReading(String)
    case failed(String)
}

extension StyleIntelligenceError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .emptyRequest: "Tell Lumii what today looks like."
        case .modelUnavailable(let reason): "The on-device model isn't available — \(reason.explanation)."
        case .timedOut: "The on-device model took too long."
        case .unusableReading: "Lumii couldn't make sense of that reading."
        case .failed(let detail): "Lumii couldn't read that: \(detail)."
        }
    }
}

// MARK: - Language-inference provenance

/// The provenance every constraint read out of a sentence carries.
///
/// `DerivedProvenance` currently offers `retailerProvided`, `imageInferred` and
/// `unknown`. None of them describes "Lumii's reading of a sentence the user
/// typed", and Domain is not this agent's to change — so this layer picks the
/// one that cannot *misstate* where a value came from (`.unknown`, which claims
/// nothing) and supplies its own plain-language explanation on every
/// `ExtractedConstraint` instead of relying on `AttributeProvenance.explanation`.
///
/// Integration debt, raised deliberately: Domain should gain
/// `DerivedProvenance.textInferred` ("Lumii read this from what you wrote").
/// When it does, this single constant is the only line that changes.
public enum LanguageInference {
    public static let provenance: DerivedProvenance = .unknown

    /// What a surface should say about where a read constraint came from.
    public static let sourceExplanation = "Lumii read this from what you wrote"
}
