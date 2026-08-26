import Foundation

// MARK: - Readings

/// How well focused the frame is, as far as a still image can say.
public enum CaptureSharpness: String, Sendable, Equatable, CaseIterable {
    case sharp
    case acceptable
    case soft
    case blurred
    /// The frame is too flat to judge — there is no detail that could be
    /// sharp or blurred. Saying "undetermined" is honest; guessing is not.
    case undetermined

    /// How much of a proposal's confidence survives this reading.
    ///
    /// `undetermined` is zero, not a middling 0.7. A frame too flat to judge
    /// carries no garment detail, so there is nothing for a proposal's
    /// confidence to survive *on*. It used to score 0.7, which meant an
    /// unusable photo still produced a healthy-looking `score` — gated
    /// correctly by `isUsable`, but a number that quietly disagreed with the
    /// gate is a trap for the next person to read it.
    public var confidenceMultiplier: Double {
        switch self {
        case .sharp: 1.0
        case .acceptable: 0.85
        case .soft: 0.55
        case .blurred: 0.25
        case .undetermined: 0.0
        }
    }
}

/// How the light landed.
public enum CaptureExposure: String, Sendable, Equatable, CaseIterable {
    case balanced
    case dim
    case bright
    /// Shadows crushed to black. Colour there is gone, not merely dark.
    case underexposed
    /// Highlights blown to white. Same story at the other end.
    case overexposed

    public var confidenceMultiplier: Double {
        switch self {
        case .balanced: 1.0
        case .dim, .bright: 0.75
        case .underexposed, .overexposed: 0.4
        }
    }
}

/// What the Laplacian says about a frame.
///
/// Two numbers, because one is not enough. The variance is the textbook blur
/// measure and is reported as such; the high-percentile magnitude is what the
/// classification actually turns on, for the reason described on
/// `CaptureQualityAssessor.laplacianStatistics`.
public struct LaplacianStatistics: Sendable, Equatable {
    /// Variance of the second derivative over the frame.
    public let variance: Double
    /// The 99th-percentile absolute response — how abrupt this frame's
    /// sharpest transitions actually are.
    public let magnitudePercentile99: Double

    public init(variance: Double, magnitudePercentile99: Double) {
        self.variance = variance
        self.magnitudePercentile99 = magnitudePercentile99
    }
}

// MARK: - Assessment

/// What Lumii can tell about a photograph before it tries to read anything from it.
///
/// This runs first, on purpose. A blurred or clipped photo produces confident
/// nonsense: clustering will happily return a precise colour for pixels the
/// exposure destroyed. Scoring the capture first means every downstream
/// proposal inherits a ceiling it cannot argue its way past.
public struct CaptureQualityAssessment: Sendable, Equatable {
    /// Variance of the Laplacian over the luminance plane, on a 0...255 scale.
    public let laplacianVariance: Double
    /// Standard deviation of luminance, 0...255. How much there is to be in
    /// focus in the first place.
    public let rmsContrast: Double
    /// The 99th-percentile Laplacian magnitude divided by the RMS contrast.
    /// Scale-free: it measures how *abruptly* this frame's strongest edges
    /// change, independent of how bright, how contrasty, or how detailed it is.
    public let edgeAcuity: Double
    /// Mean luminance, 0...1.
    public let meanLuminance: Double
    /// Share of pixels crushed to (near) black.
    public let clippedShadowFraction: Double
    /// Share of pixels blown to (near) white.
    public let clippedHighlightFraction: Double
    public let sharpness: CaptureSharpness
    public let exposure: CaptureExposure
    /// 0...1. The product of the two multipliers: a photo has to be both in
    /// focus and sanely exposed to be worth trusting.
    public let score: Double
    /// What to say to the person holding the phone. Kind, specific, actionable.
    public let guidance: [String]

    public init(
        laplacianVariance: Double,
        rmsContrast: Double,
        edgeAcuity: Double,
        meanLuminance: Double,
        clippedShadowFraction: Double,
        clippedHighlightFraction: Double,
        sharpness: CaptureSharpness,
        exposure: CaptureExposure,
        score: Double,
        guidance: [String]
    ) {
        self.laplacianVariance = laplacianVariance
        self.rmsContrast = rmsContrast
        self.edgeAcuity = edgeAcuity
        self.meanLuminance = meanLuminance
        self.clippedShadowFraction = clippedShadowFraction
        self.clippedHighlightFraction = clippedHighlightFraction
        self.sharpness = sharpness
        self.exposure = exposure
        self.score = score
        self.guidance = guidance
    }

    /// The strongest confidence any proposal from this photo may carry.
    /// Never `.certain`: that belongs to the user alone.
    public var confidenceCeiling: Confidence {
        // A nearly uniform frame has no observable garment detail, so it cannot
        // support a colour or name proposal. `undetermined` now zeroes the score
        // too, which reaches the same answer through the arithmetic — this stays
        // as the explicit statement of the rule, so a future change to the
        // multipliers cannot quietly reopen the hole it was written to close.
        if sharpness == .undetermined { return .unknown }
        switch score {
        case 0.8...: return .high
        case 0.55..<0.8: return .medium
        case 0.25..<0.55: return .low
        default: return .unknown
        }
    }

    /// Below this, Lumii declines to propose rather than guessing loudly.
    public var isUsable: Bool {
        sharpness != .undetermined && score >= 0.2
    }

    /// One sentence for a review card.
    public var summary: String {
        guidance.isEmpty ? "this photo looks good." : guidance.joined(separator: " ")
    }
}

// MARK: - Assessor

/// Measures capture quality from luminance alone.
///
/// Pure arithmetic over a plane of numbers: no Vision, no CoreImage, no
/// photograph required to test any of it.
public enum CaptureQualityAssessor {

    /// Thresholds, gathered so they are visible and arguable.
    ///
    /// Honest caveat: these were tuned against synthetic images — checkerboards,
    /// stripes, gradients, box-blurred copies — and **not** against a library of
    /// real garment photographs. The ordering they produce is reliable (a
    /// blurred frame always scores below its sharp original); the exact
    /// cut-offs deserve a pass against real captures before anyone treats them
    /// as settled.
    public struct Thresholds: Sendable, Equatable {
        public var sharpAcuity: Double = 1.2
        public var acceptableAcuity: Double = 0.6
        public var softAcuity: Double = 0.25
        /// Below this contrast there is nothing to measure focus on.
        public var flatContrast: Double = 3.0
        /// A frame with less absolute detail than this cannot be called sharp.
        public var minimumLaplacianVariance: Double = 1.0
        public var clippingFraction: Double = 0.08
        public var darkMean: Double = 0.22
        public var dimMean: Double = 0.34
        public var brightMean: Double = 0.78
        public var blownMean: Double = 0.88

        public init() {}
    }

    public static let defaultThresholds = Thresholds()

    /// The 256-bin luminance histogram.
    public static func histogram(_ plane: LuminancePlane) -> [Int] {
        var bins = [Int](repeating: 0, count: 256)
        for value in plane.values {
            let index = Int(value.rounded())
            bins[min(max(index, 0), 255)] += 1
        }
        return bins
    }

    /// Variance and high-percentile magnitude of the 4-neighbour Laplacian.
    ///
    /// The Laplacian is the second derivative: near zero across smooth areas,
    /// large across edges. Blur is precisely the removal of high spatial
    /// frequencies, so a blurred frame has a Laplacian that barely moves.
    ///
    /// Why both numbers. The variance is the classic measure, and it is
    /// reported — but on its own it confuses *how sharp* the edges are with
    /// *how many* there are. A perfectly focused photo of a plain shirt has few
    /// edges and therefore a low Laplacian variance, and would be called
    /// blurred by a variance threshold alone. The 99th-percentile magnitude
    /// asks the better question: when this frame does change, how abruptly does
    /// it change? That survives a plain garment and still collapses under blur.
    ///
    /// Border pixels are skipped rather than padded: a padded border invents an
    /// edge that is not in the photograph.
    public static func laplacianStatistics(_ plane: LuminancePlane) -> LaplacianStatistics {
        guard plane.width >= 3, plane.height >= 3 else {
            return LaplacianStatistics(variance: 0, magnitudePercentile99: 0)
        }

        var sum = 0.0
        var sumOfSquares = 0.0
        var count = 0
        // |response| lies in 0...1020 for 8-bit luminance. Two units per bin is
        // finer than the measurement deserves and avoids sorting a million
        // doubles to find one percentile.
        var magnitudeBins = [Int](repeating: 0, count: 511)

        for y in 1..<(plane.height - 1) {
            for x in 1..<(plane.width - 1) {
                let index = y * plane.width + x
                let response =
                    plane.values[index - plane.width]
                    + plane.values[index + plane.width]
                    + plane.values[index - 1]
                    + plane.values[index + 1]
                    - 4 * plane.values[index]
                sum += response
                sumOfSquares += response * response
                count += 1
                let bin = min(510, Int(abs(response) / 2))
                magnitudeBins[bin] += 1
            }
        }

        guard count > 0 else { return LaplacianStatistics(variance: 0, magnitudePercentile99: 0) }

        let mean = sum / Double(count)
        let variance = max(0, sumOfSquares / Double(count) - mean * mean)

        let target = Int((Double(count) * 0.99).rounded(.down))
        var running = 0
        var percentileBin = 0
        for (bin, binCount) in magnitudeBins.enumerated() {
            running += binCount
            if running >= target {
                percentileBin = bin
                break
            }
        }

        return LaplacianStatistics(
            variance: variance,
            magnitudePercentile99: Double(percentileBin) * 2
        )
    }

    /// Variance of the Laplacian on its own, for anywhere that wants the
    /// classic number.
    public static func laplacianVariance(_ plane: LuminancePlane) -> Double {
        laplacianStatistics(plane).variance
    }

    /// Standard deviation of luminance, 0...255.
    public static func rmsContrast(_ plane: LuminancePlane) -> Double {
        guard !plane.values.isEmpty else { return 0 }
        let count = Double(plane.values.count)
        let mean = plane.values.reduce(0, +) / count
        let variance = plane.values.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / count
        return variance.squareRoot()
    }

    /// The full reading.
    public static func assess(
        _ plane: LuminancePlane,
        thresholds: Thresholds = defaultThresholds
    ) -> CaptureQualityAssessment {
        let laplacian = laplacianStatistics(plane)
        let contrast = rmsContrast(plane)
        let acuity = contrast > 1e-6 ? laplacian.magnitudePercentile99 / contrast : 0

        let bins = histogram(plane)
        let total = max(plane.pixelCount, 1)
        let shadowClipped = Double(bins[0...4].reduce(0, +)) / Double(total)
        let highlightClipped = Double(bins[251...255].reduce(0, +)) / Double(total)
        let mean = plane.values.isEmpty
            ? 0
            : (plane.values.reduce(0, +) / Double(plane.values.count)) / 255

        let sharpness = classifySharpness(
            laplacian: laplacian,
            contrast: contrast,
            acuity: acuity,
            thresholds: thresholds
        )
        let exposure = classifyExposure(
            mean: mean,
            shadowClipped: shadowClipped,
            highlightClipped: highlightClipped,
            thresholds: thresholds
        )

        return CaptureQualityAssessment(
            laplacianVariance: laplacian.variance,
            rmsContrast: contrast,
            edgeAcuity: acuity,
            meanLuminance: mean,
            clippedShadowFraction: shadowClipped,
            clippedHighlightFraction: highlightClipped,
            sharpness: sharpness,
            exposure: exposure,
            score: sharpness.confidenceMultiplier * exposure.confidenceMultiplier,
            guidance: guidance(
                sharpness: sharpness,
                exposure: exposure,
                highlightClipped: highlightClipped
            )
        )
    }

    // MARK: Classification

    private static func classifySharpness(
        laplacian: LaplacianStatistics,
        contrast: Double,
        acuity: Double,
        thresholds: Thresholds
    ) -> CaptureSharpness {
        guard contrast >= thresholds.flatContrast else { return .undetermined }
        if acuity >= thresholds.sharpAcuity, laplacian.variance >= thresholds.minimumLaplacianVariance {
            return .sharp
        }
        if acuity >= thresholds.acceptableAcuity { return .acceptable }
        if acuity >= thresholds.softAcuity { return .soft }
        return .blurred
    }

    private static func classifyExposure(
        mean: Double,
        shadowClipped: Double,
        highlightClipped: Double,
        thresholds: Thresholds
    ) -> CaptureExposure {
        if highlightClipped >= thresholds.clippingFraction || mean >= thresholds.blownMean {
            return .overexposed
        }
        if shadowClipped >= thresholds.clippingFraction || mean <= thresholds.darkMean {
            return .underexposed
        }
        if mean <= thresholds.dimMean { return .dim }
        if mean >= thresholds.brightMean { return .bright }
        return .balanced
    }

    // MARK: Guidance

    /// Kind, specific, and about the light rather than the photographer.
    private static func guidance(
        sharpness: CaptureSharpness,
        exposure: CaptureExposure,
        highlightClipped: Double
    ) -> [String] {
        var lines: [String] = []

        switch sharpness {
        case .blurred:
            lines.append("this one came out blurry — resting the phone on something steady usually fixes it.")
        case .soft:
            lines.append("a little soft. tapping the garment on screen to focus should sharpen it.")
        case .undetermined:
            lines.append("there is not much detail in this frame, so lumii cannot tell whether it is in focus.")
        case .sharp, .acceptable:
            break
        }

        switch exposure {
        case .underexposed:
            lines.append("a little dark — try near a window. the darkest parts have gone to black, and the colour there cannot be recovered.")
        case .dim:
            lines.append("a little dark — near a window would read truer.")
        case .overexposed:
            if highlightClipped >= 0.08 {
                lines.append("part of it has blown out to pure white, so lumii cannot read the colour there. turning away from the light helps.")
            } else {
                lines.append("quite bright. softer light would read truer.")
            }
        case .bright:
            lines.append("slightly bright, so the colour may read lighter than it really is.")
        case .balanced:
            break
        }

        return lines
    }
}
