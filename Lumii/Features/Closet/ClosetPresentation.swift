import SwiftUI

/// The view boundary between what Lumii *knows* and how it *says* it.
///
/// `Domain` carries `AttributeProvenance` and `Confidence`; `DesignSystem`
/// carries `LumiiConfidence` and `LumiiClaimSource` and deliberately knows
/// nothing about the domain model. Something has to translate, and doing it
/// here — once, in the feature — is what keeps the dependency arrow pointing
/// one way.
///
/// The translation is deliberately lossy in only one direction: it can never
/// turn an inference into a stated claim. `LumiiConfidence.stated` is returned
/// exactly when `Attributed.isUserConfirmed` is true, which is exactly when the
/// user took an explicit confirming action.
enum ClosetPresentation {

    /// How sure to say Lumii is.
    ///
    /// `.stated` is reserved for `isUserConfirmed`. Note that this is *not*
    /// keyed off `Confidence.certain`: a decoded record could in principle
    /// carry a high confidence without a confirmation, and the confirmation
    /// flag is the one that means a person stood behind the value.
    static func confidence(
        _ confidence: Confidence,
        isUserConfirmed: Bool
    ) -> LumiiConfidence {
        guard !isUserConfirmed else { return .stated }
        switch confidence {
        case .certain, .high: return .likely
        case .medium, .low: return .possible
        case .unknown: return .unknown
        }
    }

    /// Where to say a claim came from.
    ///
    /// - Parameter needs: what would resolve an unknown, in the user's terms.
    ///   Required, because "unknown" without "here is what would settle it" is
    ///   a shrug rather than an answer.
    static func source(
        _ provenance: AttributeProvenance,
        needs: String
    ) -> LumiiClaimSource {
        switch provenance {
        case .userConfirmed: .youConfirmed
        case .imageInferred: .photoAnalysis
        case .textInferred: .yourWords
        case .retailerProvided: .rule("from the product listing")
        case .unknown: .nothingYet(needs: needs)
        }
    }
}

extension Attributed {

    /// This attribute's confidence, for an `UncertaintyLabel`.
    var reviewConfidence: LumiiConfidence {
        ClosetPresentation.confidence(confidence, isUserConfirmed: isUserConfirmed)
    }

    /// This attribute's source, for an `UncertaintyLabel`.
    func reviewSource(needs: String) -> LumiiClaimSource {
        ClosetPresentation.source(provenance, needs: needs)
    }
}

// MARK: - Garment colour on screen

extension GarmentColor {

    /// The swatch colour, when the photo actually produced a value.
    ///
    /// This is a *reading*, not a design token: it comes out of the user's own
    /// photograph, so it is data and belongs nowhere in the palette. Nil when
    /// only a name is known, which is a perfectly honest state — the swatch is
    /// then drawn as an empty well rather than as a guessed colour.
    var swatchColor: Color? {
        guard let hex, !hex.isEmpty else { return nil }
        return LumiiRGB(hex: hex).color
    }
}

// MARK: - Plain-language wording

extension Opacity {
    var plainDescription: String {
        switch self {
        case .sheer: "sheer"
        case .semiSheer: "semi-sheer"
        case .semiOpaque: "semi-opaque"
        case .opaque: "opaque"
        }
    }
}

extension WarmthLevel {
    var plainDescription: String {
        switch self {
        case .none: "no warmth of its own"
        case .veryLight: "very light"
        case .light: "light"
        case .moderate: "moderate"
        case .warm: "warm"
        case .veryWarm: "very warm"
        }
    }
}

extension CaptureSharpness {
    var plainDescription: String {
        switch self {
        case .sharp: "sharp"
        case .acceptable: "sharp enough"
        case .soft: "a little soft"
        case .blurred: "blurred"
        case .undetermined: "too flat to judge"
        }
    }
}

extension CaptureExposure {
    var plainDescription: String {
        switch self {
        case .balanced: "well lit"
        case .dim: "dim"
        case .bright: "bright"
        case .underexposed: "too dark in the shadows"
        case .overexposed: "blown out in the highlights"
        }
    }
}


// MARK: - Sentence case

extension String {
    /// Sentence-cases a plain-language fragment from the domain — "in the
    /// laundry" becomes "In the laundry" — without touching the rest of it, so
    /// a proper noun or a lowercase colour name inside the phrase survives.
    var closetSentenceCased: String {
        guard let first else { return self }
        return String(first).uppercased() + dropFirst()
    }
}
