import Foundation

// MARK: - Surface

/// Whether the garment reads as one colour or as several arranged across it.
///
/// This is one of the very few things a photograph honestly settles. It says
/// nothing about *what* the pattern is: stripe, check and floral are not
/// distinguishable here, and claiming otherwise would be invention.
public enum GarmentSurface: String, Sendable, Equatable, CaseIterable {
    case solid
    case patterned
    case undetermined

    public var displayName: String {
        switch self {
        case .solid: "solid"
        case .patterned: "patterned"
        case .undetermined: "not clear from the photo"
        }
    }
}

public struct SurfaceReading: Sendable, Equatable {
    public let surface: GarmentSurface
    public let confidence: Confidence
    public let explanation: String

    public init(surface: GarmentSurface, confidence: Confidence, explanation: String) {
        self.surface = surface
        self.confidence = confidence
        self.explanation = explanation
    }
}

// MARK: - Opacity

/// The one hint a mask gives about sheerness.
///
/// A matting model returns partial alpha where it is genuinely unsure whether
/// light came from the subject or through it. Inside a garment — away from its
/// edges, where partial alpha is normal — a lot of partial coverage is weak
/// evidence of a see-through fabric. Weak is the operative word: this never
/// rises above low confidence, and it is a question for the user, not an answer.
public struct OpacitySignal: Sendable, Equatable {
    public let opacity: Opacity
    public let confidence: Confidence
    /// Share of interior mask pixels with partial coverage.
    public let partialCoverageFraction: Double
    public let explanation: String

    public init(
        opacity: Opacity,
        confidence: Confidence,
        partialCoverageFraction: Double,
        explanation: String
    ) {
        self.opacity = opacity
        self.confidence = confidence
        self.partialCoverageFraction = partialCoverageFraction
        self.explanation = explanation
    }
}

// MARK: - Confidence scaling

/// Turns "how good is this evidence" into the Domain's confidence ladder.
///
/// Two things scale every proposal down: how well the photo was taken, and how
/// well the garment was separated from its background. Both are multiplicative
/// because they compound — a blurry photo of an object Lumii could not isolate
/// is not a little worse than a good one, it is worth almost nothing.
public enum ProposalConfidence {

    /// Never returns `.certain`. That level means "the user said so", and no
    /// amount of image evidence is allowed to reach it.
    public static func level(for score: Double) -> Confidence {
        switch score {
        case 0.75...: .high
        case 0.45..<0.75: .medium
        case 0.18..<0.45: .low
        default: .unknown
        }
    }

    public static func scaled(
        base: Double,
        quality: CaptureQualityAssessment,
        segmentation: SubjectOutcome
    ) -> Confidence {
        let score = max(0, min(1, base)) * quality.score * segmentation.confidenceMultiplier
        // The ceiling is applied as well as the multiplier, so the guarantee
        // "a bad photo cannot produce a high-confidence claim" holds by
        // construction rather than by arithmetic luck.
        return min(level(for: score), quality.confidenceCeiling)
    }
}

// MARK: - Analysis

/// Everything Lumii is willing to say about one garment photograph.
///
/// Every field here is a proposal. Nothing in it is a fact about the garment;
/// it is a set of readings from one photograph, waiting for the person who owns
/// the garment to accept or correct it.
public struct GarmentVisionAnalysis: Sendable, Equatable {
    public let quality: CaptureQualityAssessment
    public let segmentation: SubjectOutcome
    /// Nil when the photo was too poor, or too little of it was garment, to
    /// read colour honestly.
    public let palette: GarmentPalette?
    public let surface: SurfaceReading
    public let opacitySignal: OpacitySignal?
    /// Rough lightness of the leading colour. Nil with no palette.
    public let lightness: ColorValue?
    /// Plain-language account of what happened, for a review card.
    public let notes: [String]

    public init(
        quality: CaptureQualityAssessment,
        segmentation: SubjectOutcome,
        palette: GarmentPalette?,
        surface: SurfaceReading,
        opacitySignal: OpacitySignal?,
        lightness: ColorValue?,
        notes: [String]
    ) {
        self.quality = quality
        self.segmentation = segmentation
        self.palette = palette
        self.surface = surface
        self.opacitySignal = opacitySignal
        self.lightness = lightness
        self.notes = notes
    }

    /// True when the photo yielded nothing worth proposing.
    public var isEmpty: Bool { palette == nil && opacitySignal == nil }

    /// Confidence of the leading colour, or `.unknown`.
    public var dominantColorConfidence: Confidence {
        colorConfidences.first ?? .unknown
    }

    /// Per-colour confidence, dominant first, in the same order as
    /// `palette?.all`.
    public var colorConfidences: [Confidence] {
        guard let palette else { return [] }
        return palette.all.enumerated().map { index, reading in
            ProposalConfidence.scaled(
                base: colorBase(for: reading, isDominant: index == 0),
                quality: quality,
                segmentation: segmentation
            )
        }
    }

    /// How much a colour reading deserves before the photo is taken into
    /// account: how much of the garment it covers, and how near it landed to
    /// the reference colour that gave it its name.
    private func colorBase(for reading: GarmentColorReading, isDominant: Bool) -> Double {
        let coverage = min(1, reading.weight / 0.6)
        let namingFit = reading.naming.isCloseMatch ? 1.0 : 0.7
        let role = isDominant ? 0.95 : 0.7
        return role * (0.6 + 0.4 * coverage) * namingFit
    }

    // MARK: Domain mapping

    /// The proposals as Domain attributes.
    ///
    /// Everything here is written through `propose`, from `.imageInferred`.
    /// Nothing is confirmed: `Attributed` makes "an inference the user
    /// confirmed" unreachable from this side, and this code does not try to
    /// find a way round it.
    ///
    /// Note what is *absent*. Fabric, stretch, warmth, weight and formality are
    /// not proposed at all, because none of them is visible in a photograph. A
    /// linen shirt and a viscose shirt of the same colour are the same pixels.
    /// `unknown` is the correct answer, and asking the user is the correct
    /// behaviour.
    public var proposedAttributes: GarmentAttributes {
        var attributes = GarmentAttributes()

        if let palette {
            let confidences = colorConfidences
            attributes.colors = palette.all.enumerated().map { index, reading in
                inferred(
                    reading.garmentColor(isDominant: index == 0),
                    confidence: confidences.indices.contains(index) ? confidences[index] : .low
                )
            }
        }

        if let opacitySignal {
            attributes.opacity = inferred(opacitySignal.opacity, confidence: opacitySignal.confidence)
        }

        return attributes
    }

    /// Offers these proposals to attributes the user may already have answered.
    ///
    /// A user-confirmed value is never overwritten — `Attributed.propose` parks
    /// the inference in `pendingProposal` instead, so a later photo can suggest
    /// "this looks more like charcoal than black" without erasing the answer
    /// the person gave.
    public func merged(into existing: GarmentAttributes) -> GarmentAttributes {
        var merged = existing

        if palette != nil {
            let hasConfirmedColor = existing.colors.contains(where: \.isUserConfirmed)
            if hasConfirmedColor {
                // Colours are a list, so there is no one attribute to park a
                // proposal on. The honest move is to leave the user's list
                // exactly as it is and let the review card offer the reading
                // separately.
                merged.colors = existing.colors
            } else {
                merged.colors = proposedAttributes.colors
            }
        }

        if let opacitySignal {
            var attribute = existing.opacity ?? .unknown(opacitySignal.opacity)
            attribute.propose(opacitySignal.opacity, from: .imageInferred, confidence: opacitySignal.confidence)
            merged.opacity = attribute
        }

        return merged
    }

    /// One derived attribute, written the only way an inference may be written.
    private func inferred<Value: Sendable & Equatable>(
        _ value: Value,
        confidence: Confidence
    ) -> Attributed<Value> {
        var attribute = Attributed<Value>.unknown(value)
        attribute.propose(value, from: .imageInferred, confidence: confidence)
        return attribute
    }

    // MARK: Explanation

    /// What Lumii would say out loud about this photo.
    public var summary: String {
        guard let palette else {
            return "Lumii could not read a colour from this photo."
        }
        let leading = palette.dominant
        var sentence = "Looks like \(leading.naming.qualifiedFamilyPhrase) — \(leading.name)"
        if let supporting = palette.supporting.first {
            sentence += ", with \(supporting.name)"
        }
        sentence += "."
        if surface.surface == .patterned {
            sentence += " It reads as patterned rather than solid."
        }
        return sentence
    }
}
