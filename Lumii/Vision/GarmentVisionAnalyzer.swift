import CoreGraphics
import Foundation

/// The analysis, the mask it was read through, and the cutout that mask makes.
public struct GarmentVisionResult: Sendable {
    public let analysis: GarmentVisionAnalysis
    public let mask: SubjectMask

    public init(analysis: GarmentVisionAnalysis, mask: SubjectMask) {
        self.analysis = analysis
        self.mask = mask
    }

    /// The garment on its own, for the review card. Nil when there was no
    /// subject to cut out.
    public func cutout(from image: CGImage) -> CGImage? {
        guard !analysis.segmentation.usedWholeFrame else { return nil }
        return GarmentCutout.render(image: image, mask: mask)
    }
}

/// Reads one garment photograph, on this device, and proposes what it can.
///
/// The order is deliberate and is the point of the whole file:
///
/// 1. **Quality first.** A blurred or clipped photo produces confident
///    nonsense; scoring it first gives every later step a ceiling.
/// 2. **Segment.** Cut the garment out, or say honestly that it could not be.
/// 3. **Colour from masked pixels only**, clustered, never averaged.
/// 4. **Propose** — colours, solid-or-patterned, rough lightness, a weak
///    opacity hint — each with confidence scaled by steps 1 and 2.
///
/// Nothing leaves the device. There is no network path in or out of this type,
/// and the only model involved is Apple's own foreground-mask request.
public struct GarmentVisionAnalyzer: Sendable {
    public var segmenter: any GarmentSegmenting
    /// Focus is measured here. Large enough that a real blur is still a blur:
    /// shrink a photo far enough and a five-pixel blur becomes a sharp edge.
    public var qualityEdge: Int
    /// Colour is read here. Small on purpose — colour is a low-frequency
    /// property, and 200-odd pixels a side is plenty to find it.
    public var colorEdge: Int

    public init(
        segmenter: any GarmentSegmenting = VisionSubjectSegmenter(),
        qualityEdge: Int = 1024,
        colorEdge: Int = 192
    ) {
        self.segmenter = segmenter
        self.qualityEdge = qualityEdge
        self.colorEdge = colorEdge
    }

    // MARK: Entry points

    /// Validates file bytes, then analyses. Throws only for a file Lumii will
    /// not open; a photo it can open but cannot read produces an honest
    /// analysis instead of an error.
    public func analyze(
        imageData: Data,
        limits: GarmentImageLimits = .standard
    ) async throws -> GarmentVisionResult {
        let image = try GarmentImageIntake.decode(imageData, limits: limits)
        return await analyze(image)
    }

    /// Analyses a decoded image. Never throws and never returns nothing: a
    /// capture that cannot be read still comes back with the reason and with
    /// guidance the user can act on.
    public func analyze(_ image: CGImage) async -> GarmentVisionResult {
        guard let qualityRaster = RasterImage.make(from: image, maximumEdge: qualityEdge) else {
            return unreadable(reason: "lumii could not open this photo's pixels.")
        }

        // 1. Quality first.
        let quality = CaptureQualityAssessor.assess(qualityRaster.luminance)

        guard let colorRaster = RasterImage.make(from: image, maximumEdge: colorEdge) else {
            return unreadable(reason: "lumii could not open this photo's pixels.")
        }

        guard quality.isUsable else {
            // Refusing to propose is the honest outcome here. Guidance still
            // goes back, because the user can fix this in ten seconds.
            var notes = quality.guidance
            notes.append("lumii did not read a colour from this one — a clearer photo will give a much better answer.")
            return GarmentVisionResult(
                analysis: GarmentVisionAnalysis(
                    quality: quality,
                    segmentation: .wholeFrameFallback(reason: .segmentationNotUsed),
                    palette: nil,
                    surface: SurfaceReading(
                        surface: .undetermined,
                        confidence: .unknown,
                        explanation: "the photo is not clear enough to tell solid from patterned."
                    ),
                    opacitySignal: nil,
                    lightness: nil,
                    notes: notes
                ),
                mask: .wholeFrame(width: colorRaster.width, height: colorRaster.height)
            )
        }

        // 2. Segment.
        var segmentation = await segmenter.segment(
            image,
            analysisWidth: colorRaster.width,
            analysisHeight: colorRaster.height
        )

        // 3. Colour, from masked pixels only.
        var palette = GarmentColorExtraction.palette(raster: colorRaster, mask: segmentation.mask)
        if palette == nil, !segmentation.outcome.usedWholeFrame {
            // The cut-out was too small to read. Falling back to the whole
            // frame keeps the capture alive; the outcome records why the
            // confidence dropped.
            segmentation = SegmentationResult(
                mask: .wholeFrame(width: colorRaster.width, height: colorRaster.height),
                outcome: .wholeFrameFallback(reason: .subjectTooSmall)
            )
            palette = GarmentColorExtraction.palette(raster: colorRaster, mask: segmentation.mask)
        }

        // 4. Propose.
        let surface = surfaceReading(palette: palette, quality: quality, segmentation: segmentation.outcome)
        let opacity = opacitySignal(
            mask: segmentation.mask,
            outcome: segmentation.outcome,
            quality: quality
        )

        var notes: [String] = []
        notes.append(contentsOf: quality.guidance)
        notes.append(segmentation.explanation)
        if palette == nil {
            notes.append("there was not enough of the garment in frame to read a colour.")
        }
        if let opacity { notes.append(opacity.explanation) }
        notes.append("these are lumii's guesses from one photo, not facts about the garment. fabric, stretch and warmth are not visible in a picture, so lumii leaves them for you.")

        return GarmentVisionResult(
            analysis: GarmentVisionAnalysis(
                quality: quality,
                segmentation: segmentation.outcome,
                palette: palette,
                surface: surface,
                opacitySignal: opacity,
                lightness: palette.map { ColorNaming.value(for: $0.dominant.lab) },
                notes: notes
            ),
            mask: segmentation.mask
        )
    }

    // MARK: Readings

    /// Solid or patterned, from how the colours are arranged rather than how
    /// many there are.
    ///
    /// Two clusters alone mean nothing — a single navy jumper photographed near
    /// a window has a lit side and a shaded side. What distinguishes a pattern
    /// is that its colours are *interleaved*: neighbouring pixels keep changing
    /// colour all over the garment instead of at one soft boundary.
    func surfaceReading(
        palette: GarmentPalette?,
        quality: CaptureQualityAssessment,
        segmentation: SubjectOutcome
    ) -> SurfaceReading {
        guard let palette else {
            return SurfaceReading(
                surface: .undetermined,
                confidence: .unknown,
                explanation: "no colours were read, so solid or patterned is unknown."
            )
        }

        let distinct = palette.supporting.filter {
            $0.weight >= 0.12 && ColorScience.deltaE($0.lab, palette.dominant.lab) > 15
        }
        let interleaved = palette.clusterBoundaryDensity >= 0.02

        if !distinct.isEmpty && interleaved {
            return SurfaceReading(
                surface: .patterned,
                confidence: ProposalConfidence.scaled(base: 0.7, quality: quality, segmentation: segmentation),
                explanation: "two or more colours are mixed together across the garment, which usually means a pattern. lumii cannot tell what kind of pattern from a photo."
            )
        }

        if palette.dominant.weight >= 0.85 && !interleaved {
            return SurfaceReading(
                surface: .solid,
                confidence: ProposalConfidence.scaled(base: 0.75, quality: quality, segmentation: segmentation),
                explanation: "nearly all of the garment is one colour."
            )
        }

        return SurfaceReading(
            surface: .undetermined,
            confidence: .unknown,
            explanation: "there is more than one colour here, but not laid out clearly enough to call it a pattern. it could be light and shadow."
        )
    }

    /// The weak opacity hint, or nothing.
    ///
    /// Only attempted on a real cut-out: partial coverage in a whole-frame mask
    /// is meaningless, since the mask is a rectangle of 255s. Capped at low
    /// confidence in every case, because holding fabric up to the light is a
    /// test a photograph cannot perform.
    func opacitySignal(
        mask: SubjectMask,
        outcome: SubjectOutcome,
        quality: CaptureQualityAssessment
    ) -> OpacitySignal? {
        guard !outcome.usedWholeFrame else { return nil }

        let interior = mask.eroded(by: 2)
        var interiorCount = 0
        var partialCount = 0
        for value in interior.coverage where value > 0 {
            interiorCount += 1
            if value < 235 { partialCount += 1 }
        }
        guard interiorCount >= 200 else { return nil }

        let fraction = Double(partialCount) / Double(interiorCount)
        let confidence = min(
            ProposalConfidence.scaled(base: 0.35, quality: quality, segmentation: outcome),
            .low
        )

        if fraction >= 0.15 {
            return OpacitySignal(
                opacity: .semiSheer,
                confidence: confidence,
                partialCoverageFraction: fraction,
                explanation: "light seems to be coming through parts of this, so it may be semi-sheer — worth checking against the light."
            )
        }
        if fraction <= 0.02 {
            return OpacitySignal(
                opacity: .opaque,
                confidence: confidence,
                partialCoverageFraction: fraction,
                explanation: "nothing shows through in this photo, so it is probably opaque."
            )
        }
        return nil
    }

    // MARK: Failure

    private func unreadable(reason: String) -> GarmentVisionResult {
        GarmentVisionResult(
            analysis: GarmentVisionAnalysis(
                quality: CaptureQualityAssessment(
                    laplacianVariance: 0,
                    rmsContrast: 0,
                    edgeAcuity: 0,
                    meanLuminance: 0,
                    clippedShadowFraction: 0,
                    clippedHighlightFraction: 0,
                    sharpness: .undetermined,
                    exposure: .balanced,
                    score: 0,
                    guidance: [reason]
                ),
                segmentation: .wholeFrameFallback(reason: .segmentationFailed),
                palette: nil,
                surface: SurfaceReading(
                    surface: .undetermined,
                    confidence: .unknown,
                    explanation: reason
                ),
                opacitySignal: nil,
                lightness: nil,
                notes: [reason]
            ),
            mask: .wholeFrame(width: 0, height: 0)
        )
    }
}
