import SwiftUI

/// How sure Lumii is about a claim.
///
/// Presentation-layer only. Domain types carry their own provenance and
/// confidence; a feature maps those onto these cases at the view boundary so
/// the design system stays independent of the domain model.
public enum LumiiConfidence: String, Sendable, Hashable, CaseIterable, Identifiable {
    /// The user said or confirmed it. Not an inference at all.
    case stated
    /// Inferred, and Lumii would act on it without asking.
    case likely
    /// Inferred, worth a glance before trusting.
    case possible
    /// Lumii does not know. A valid, expected answer — never an error.
    case unknown

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .stated: "from you"
        case .likely: "likely"
        case .possible: "possible"
        case .unknown: "unknown"
        }
    }

    public var symbolName: String {
        switch self {
        case .stated: "checkmark.seal"
        case .likely: "wand.and.sparkles"
        case .possible: "questionmark.circle"
        case .unknown: "circle.dotted"
        }
    }

    /// Inferred claims are marked as inferred — visually and to VoiceOver.
    public var isInference: Bool { self != .stated }
}

/// Where a claim came from. Always shown; never implied.
public enum LumiiClaimSource: Sendable, Hashable {
    /// The user typed or said it, in their own words.
    case youTold
    /// The user reviewed an inference and approved it.
    case youConfirmed
    /// On-device image analysis of a garment photo.
    case photoAnalysis
    /// On-device reading of something the user wrote.
    case yourWords
    /// A deterministic rule, named in plain language.
    case rule(String)
    /// Nothing to go on yet, plus what would resolve it.
    case nothingYet(needs: String)

    public var phrase: String {
        switch self {
        case .youTold: "you told lumii"
        case .youConfirmed: "you confirmed this"
        case .photoAnalysis: "read from your photo"
        case .yourWords: "read from what you wrote"
        case .rule(let name): name
        case .nothingYet(let needs): "nothing to go on yet — \(needs)"
        }
    }
}

/// Renders a claim together with how sure Lumii is and where it came from.
///
/// The product rule this component exists to enforce: **an inference is never
/// written as user-confirmed fact.** A stated claim is set in plain ink; an
/// inferred one is marked with a dotted underline and always carries its
/// confidence and source on the line beneath. An unknown renders as a real,
/// composed answer rather than an empty field or a dash.
public struct UncertaintyLabel: View {
    @Environment(\.lumiiTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    public enum Layout: Sendable, Hashable {
        /// Claim above, provenance beneath. The default.
        case stacked
        /// One line, for dense contexts like the quick strip.
        case inline
    }

    private let label: String?
    private let claim: String
    private let confidence: LumiiConfidence
    private let source: LumiiClaimSource
    private let layout: Layout

    /// - Parameters:
    ///   - label: Optional field name, e.g. "Fabric".
    ///   - claim: What Lumii believes, in plain language. For `.unknown`,
    ///            write the honest sentence — "Not known yet" — not an em dash.
    ///   - confidence: How sure Lumii is.
    ///   - source: Where it came from.
    public init(
        label: String? = nil,
        claim: String,
        confidence: LumiiConfidence,
        source: LumiiClaimSource,
        layout: Layout = .stacked
    ) {
        self.label = label
        self.claim = claim
        self.confidence = confidence
        self.source = source
        self.layout = layout
    }

    private var accentTint: Color {
        switch confidence {
        case .stated: theme.success
        case .likely: theme.textSecondary
        case .possible: theme.caution
        case .unknown: theme.unknown
        }
    }

    private var claimColour: Color {
        confidence == .unknown ? theme.unknown : theme.textPrimary
    }

    private var provenanceText: String {
        switch confidence {
        case .stated: "in your words — \(source.phrase)."
        case .likely: "lumii's read, \(source.phrase). likely, not confirmed."
        case .possible: "lumii's guess, \(source.phrase). worth a check."
        case .unknown: "lumii doesn't know: \(source.phrase)."
        }
    }

    private var claimText: some View {
        Text(claim)
            .underline(confidence.isInference, pattern: .dot, color: accentTint.opacity(0.7))
    }

    private var marker: some View {
        Image(systemName: confidence.symbolName)
            .lumiiSymbol(.caption, weight: .semibold)
            .foregroundStyle(accentTint)
            .accessibilityHidden(true)
    }

    private var accessibilitySentence: String {
        [label.map { "\($0):" }, claim, provenanceText]
            .compactMap { $0 }
            .joined(separator: " ")
    }

    public var body: some View {
        Group {
            switch layout {
            case .stacked: stacked
            case .inline: inline
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilitySentence)
    }

    private var stacked: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.xxs) {
            if let label {
                Text(label.uppercased())
                    .lumiiFont(.eyebrow)
                    .foregroundStyle(theme.textTertiary)
            }
            HStack(alignment: .firstTextBaseline, spacing: LumiiSpace.xs) {
                marker
                claimText
                    .lumiiFont(.body)
                    .foregroundStyle(claimColour)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(provenanceText)
                .lumiiFont(.caption)
                .foregroundStyle(theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var inline: some View {
        HStack(alignment: .firstTextBaseline, spacing: LumiiSpace.xs) {
            marker
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: LumiiSpace.xxs) {
                    if let label {
                        Text("\(label):")
                            .lumiiFont(.callout)
                            .foregroundStyle(theme.textTertiary)
                    }
                    claimText
                        .lumiiFont(.callout)
                        .foregroundStyle(claimColour)
                        .fixedSize(horizontal: false, vertical: true)
                }
                // One line normally: inline uncertainty is a footnote and should
                // stay a footnote. At accessibility sizes one line becomes
                // "likely · White…", which turns the provenance — the whole
                // point of the label — into an ellipsis. Where Lumii says how
                // sure it is and why, it has to finish the sentence.
                Text(confidence.displayName + " · " + source.phrase)
                    .lumiiFont(.caption)
                    .foregroundStyle(theme.textTertiary)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                    .fixedSize(horizontal: false, vertical: dynamicTypeSize.isAccessibilitySize)
            }
        }
    }
}
