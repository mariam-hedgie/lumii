import Foundation

/// The on-device model when it can answer, the rules parser when it cannot —
/// and an honest record of which one actually did.
///
/// This is where the charter's "deterministic fallback everywhere" rule is
/// enforced in one place instead of being remembered at every call site. The
/// composed reading is never silently degraded: `StyleUnderstanding.source`
/// comes back saying which parser ran and, when the model did not, why.
public struct ComposedStyleIntelligence: StyleIntelligence {

    private let preferred: any StyleIntelligence
    private let fallback: any StyleIntelligence

    /// The on-device model in front, the rules parser behind it.
    public init(
        preferred: any StyleIntelligence = FoundationModelStyleIntelligence(),
        fallback: any StyleIntelligence = DeterministicStyleIntelligence()
    ) {
        self.preferred = preferred
        self.fallback = fallback
    }

    public func understand(_ text: String, in moment: RequestMoment) async throws -> StyleUnderstanding {
        do {
            return try await preferred.understand(text, in: moment)
        } catch StyleIntelligenceError.emptyRequest {
            // Not a model failure. There were no words; the rules parser would
            // say exactly the same thing, so say it now.
            throw StyleIntelligenceError.emptyRequest
        } catch {
            return try await fallback.understand(text, in: moment).recordingFallback(after: error)
        }
    }

    public func interpretFollowUp(
        _ text: String,
        to look: LookContext,
        in moment: RequestMoment
    ) async throws -> FollowUpUnderstanding {
        do {
            return try await preferred.interpretFollowUp(text, to: look, in: moment)
        } catch StyleIntelligenceError.emptyRequest {
            throw StyleIntelligenceError.emptyRequest
        } catch {
            return try await fallback
                .interpretFollowUp(text, to: look, in: moment)
                .recordingFallback(after: error)
        }
    }
}

// MARK: - The default Lumii uses

extension ComposedStyleIntelligence {
    /// What the app builds when nobody has a reason to want something else.
    public static func onDevice(timeout: TimeInterval = FoundationModelStyleIntelligence.defaultTimeout) -> ComposedStyleIntelligence {
        ComposedStyleIntelligence(
            preferred: FoundationModelStyleIntelligence(timeout: timeout),
            fallback: DeterministicStyleIntelligence()
        )
    }
}
