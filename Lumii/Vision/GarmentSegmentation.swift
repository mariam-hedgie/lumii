import CoreGraphics
import CoreVideo
import Foundation
import Vision

// MARK: - Mask

/// Per-pixel coverage of the subject, 0 (background) to 255 (garment).
///
/// Kept at a small analysis resolution rather than the photo's own: colour
/// extraction runs on a matching small raster, and a mask that agrees with the
/// raster pixel-for-pixel is worth far more than a precise one that does not.
public struct SubjectMask: Sendable, Equatable {
    public let width: Int
    public let height: Int
    /// Row-major, one byte per pixel.
    public let coverage: [UInt8]

    public init(width: Int, height: Int, coverage: [UInt8]) {
        self.width = width
        self.height = height
        self.coverage = coverage
    }

    public var pixelCount: Int { width * height }

    public func value(atX x: Int, y: Int) -> UInt8 { coverage[y * width + x] }

    /// Treat a pixel as garment when it is more subject than not.
    public static let inclusionThreshold: UInt8 = 128

    public func includes(x: Int, y: Int) -> Bool { value(atX: x, y: y) >= Self.inclusionThreshold }

    /// Share of the frame the subject occupies.
    public var coveredFraction: Double {
        guard pixelCount > 0 else { return 0 }
        let included = coverage.reduce(0) { $0 + ($1 >= Self.inclusionThreshold ? 1 : 0) }
        return Double(included) / Double(pixelCount)
    }

    /// Everything, at reduced trust. The honest fallback when Vision finds no
    /// subject: analysing the whole frame is still better than refusing the
    /// capture, as long as the confidence says so.
    public static func wholeFrame(width: Int, height: Int) -> SubjectMask {
        SubjectMask(width: width, height: height, coverage: [UInt8](repeating: 255, count: max(0, width * height)))
    }

    /// Pulls the mask in from its edges.
    ///
    /// Used before reading anything from the mask's interior. A matting model
    /// always produces partial alpha along a boundary — that is what makes the
    /// cutout look right — so any edge pixel would masquerade as translucent
    /// fabric if it were left in.
    public func eroded(by radius: Int) -> SubjectMask {
        guard radius > 0, width > 0, height > 0 else { return self }
        var result = [UInt8](repeating: 0, count: pixelCount)
        for y in 0..<height {
            for x in 0..<width {
                guard includes(x: x, y: y) else { continue }
                var keep = true
                var dy = -radius
                while dy <= radius && keep {
                    var dx = -radius
                    while dx <= radius && keep {
                        let nx = x + dx
                        let ny = y + dy
                        if nx < 0 || ny < 0 || nx >= width || ny >= height || !includes(x: nx, y: ny) {
                            keep = false
                        }
                        dx += 1
                    }
                    dy += 1
                }
                if keep { result[y * width + x] = coverage[y * width + x] }
            }
        }
        return SubjectMask(width: width, height: height, coverage: result)
    }

    /// The tightest rectangle containing the subject, or nil when there is none.
    public var boundingBox: CGRect? {
        var minX = width
        var minY = height
        var maxX = -1
        var maxY = -1
        for y in 0..<height {
            for x in 0..<width where includes(x: x, y: y) {
                minX = min(minX, x)
                minY = min(minY, y)
                maxX = max(maxX, x)
                maxY = max(maxY, y)
            }
        }
        guard maxX >= minX, maxY >= minY else { return nil }
        return CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
    }

    /// Nearest-neighbour resample. Nearest rather than smooth on purpose: a
    /// smoothed mask would invent partial coverage, and partial coverage is a
    /// signal Lumii reads meaning from.
    public func resized(toWidth newWidth: Int, height newHeight: Int) -> SubjectMask {
        guard newWidth > 0, newHeight > 0, width > 0, height > 0 else {
            return SubjectMask(width: 0, height: 0, coverage: [])
        }
        if newWidth == width && newHeight == height { return self }

        var result = [UInt8](repeating: 0, count: newWidth * newHeight)
        for y in 0..<newHeight {
            let sourceY = min(height - 1, Int((Double(y) + 0.5) * Double(height) / Double(newHeight)))
            for x in 0..<newWidth {
                let sourceX = min(width - 1, Int((Double(x) + 0.5) * Double(width) / Double(newWidth)))
                result[y * newWidth + x] = coverage[sourceY * width + sourceX]
            }
        }
        return SubjectMask(width: newWidth, height: newHeight, coverage: result)
    }
}

// MARK: - Outcome

/// What the segmenter actually found, stated plainly.
public enum SubjectOutcome: Sendable, Equatable {
    /// One subject, cleanly cut out.
    case singleSubject
    /// Several. The largest was used; the others were left out. Worth saying,
    /// because "the largest thing in frame" is a guess about intent.
    case multipleSubjects(count: Int)
    /// No usable subject. The whole frame was analysed instead, at lower
    /// confidence, rather than failing the capture.
    case wholeFrameFallback(reason: FallbackReason)

    public enum FallbackReason: String, Sendable, Equatable {
        case noSubjectFound
        case subjectTooSmall
        case segmentationFailed
        case segmentationNotUsed

        public var explanation: String {
            switch self {
            case .noSubjectFound:
                "lumii could not separate the garment from the background, so it read the whole photo."
            case .subjectTooSmall:
                "what lumii found was too small a part of the frame to trust, so it read the whole photo."
            case .segmentationFailed:
                "cutting the garment out did not work on this photo, so lumii read the whole frame."
            case .segmentationNotUsed:
                "lumii read the whole frame."
            }
        }
    }

    /// How much of a proposal's confidence survives.
    public var confidenceMultiplier: Double {
        switch self {
        case .singleSubject: 1.0
        case .multipleSubjects: 0.8
        case .wholeFrameFallback: 0.55
        }
    }

    public var explanation: String {
        switch self {
        case .singleSubject:
            "lumii cut the garment out from its background."
        case .multipleSubjects(let count):
            "there were \(count) separate things in this photo. lumii read the largest one — check that is the garment you meant."
        case .wholeFrameFallback(let reason):
            reason.explanation + " background colours may be mixed in."
        }
    }

    public var usedWholeFrame: Bool {
        if case .wholeFrameFallback = self { return true }
        return false
    }
}

/// A mask plus an honest account of how it was arrived at.
public struct SegmentationResult: Sendable, Equatable {
    public let mask: SubjectMask
    public let outcome: SubjectOutcome

    public init(mask: SubjectMask, outcome: SubjectOutcome) {
        self.mask = mask
        self.outcome = outcome
    }

    public var confidenceMultiplier: Double { outcome.confidenceMultiplier }
    public var explanation: String { outcome.explanation }
}

// MARK: - Segmenter

/// Cuts the garment out of its background.
///
/// A protocol so the pipeline can be tested end to end without depending on a
/// machine-learning model's opinion of a synthetic square.
public protocol GarmentSegmenting: Sendable {
    /// Returns a mask at the requested analysis resolution. Never throws:
    /// a failure is an outcome to report, not a reason to lose the capture.
    func segment(_ image: CGImage, analysisWidth: Int, analysisHeight: Int) async -> SegmentationResult
}

/// The deterministic fallback: everything is subject.
public struct WholeFrameSegmenter: GarmentSegmenting {
    public init() {}

    public func segment(_ image: CGImage, analysisWidth: Int, analysisHeight: Int) async -> SegmentationResult {
        SegmentationResult(
            mask: .wholeFrame(width: analysisWidth, height: analysisHeight),
            outcome: .wholeFrameFallback(reason: .segmentationNotUsed)
        )
    }
}

/// Vision's foreground-instance mask.
///
/// This is the whole of Lumii's use of machine vision: one general-purpose,
/// on-device Apple request that separates foreground objects from background.
/// No trained model of our own, no dataset, and deliberately nothing that looks
/// for a face, a body or a pose — a garment photo is a photo of a garment.
public struct VisionSubjectSegmenter: GarmentSegmenting {
    /// Below this share of the frame, a "subject" is more likely a mistake than
    /// a garment, and the whole frame is the safer read.
    public var minimumCoverage: Double
    /// Instances are ranked by area; beyond this many, the extra ones are not
    /// worth the passes it costs to measure them.
    public var maximumInstancesInspected: Int

    public init(minimumCoverage: Double = 0.02, maximumInstancesInspected: Int = 8) {
        self.minimumCoverage = minimumCoverage
        self.maximumInstancesInspected = maximumInstancesInspected
    }

    public func segment(_ image: CGImage, analysisWidth: Int, analysisHeight: Int) async -> SegmentationResult {
        func fallback(_ reason: SubjectOutcome.FallbackReason) -> SegmentationResult {
            SegmentationResult(
                mask: .wholeFrame(width: analysisWidth, height: analysisHeight),
                outcome: .wholeFrameFallback(reason: reason)
            )
        }

        let handler = ImageRequestHandler(image)
        let request = GenerateForegroundInstanceMaskRequest()

        let observation: InstanceMaskObservation?
        do {
            observation = try await handler.perform(request)
        } catch {
            return fallback(.segmentationFailed)
        }

        guard let observation, !observation.allInstances.isEmpty else {
            return fallback(.noSubjectFound)
        }

        let instances = Array(observation.allInstances.prefix(maximumInstancesInspected))

        // Several instances is a real, common case: a jumper photographed on a
        // chair is two objects to a general-purpose model. Take the largest and
        // say so, rather than silently averaging a garment with a chair.
        var best: (mask: SubjectMask, coverage: Double)?
        for instance in instances {
            var set = IndexSet()
            set.insert(instance)
            guard let buffer = try? observation.generateScaledMask(for: set, scaledToImageFrom: handler),
                  let mask = SubjectMask(pixelBuffer: buffer, width: analysisWidth, height: analysisHeight)
            else { continue }
            let coverage = mask.coveredFraction
            if let current = best {
                if coverage > current.coverage { best = (mask, coverage) }
            } else {
                best = (mask, coverage)
            }
        }

        guard let best else { return fallback(.segmentationFailed) }
        guard best.coverage >= minimumCoverage else { return fallback(.subjectTooSmall) }

        return SegmentationResult(
            mask: best.mask,
            outcome: instances.count > 1 ? .multipleSubjects(count: instances.count) : .singleSubject
        )
    }
}

// MARK: - Pixel buffer bridging

extension SubjectMask {
    /// Reads a Vision mask buffer down to the analysis grid.
    ///
    /// Vision returns the mask either as 8-bit or as 32-bit float depending on
    /// the path taken; both are handled, and anything else is refused rather
    /// than misread. Sampling is nearest-neighbour for the same reason
    /// `resized` is: invented partial coverage would be read as sheer fabric.
    init?(pixelBuffer: CVPixelBuffer, width: Int, height: Int) {
        guard width > 0, height > 0 else { return nil }

        let format = CVPixelBufferGetPixelFormatType(pixelBuffer)
        guard format == kCVPixelFormatType_OneComponent8
            || format == kCVPixelFormatType_OneComponent32Float
        else { return nil }

        guard CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly) == kCVReturnSuccess else { return nil }
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }

        guard let base = CVPixelBufferGetBaseAddress(pixelBuffer) else { return nil }
        let sourceWidth = CVPixelBufferGetWidth(pixelBuffer)
        let sourceHeight = CVPixelBufferGetHeight(pixelBuffer)
        let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
        guard sourceWidth > 0, sourceHeight > 0 else { return nil }

        var coverage = [UInt8](repeating: 0, count: width * height)
        for y in 0..<height {
            let sourceY = min(sourceHeight - 1, Int((Double(y) + 0.5) * Double(sourceHeight) / Double(height)))
            let row = base.advanced(by: sourceY * bytesPerRow)
            for x in 0..<width {
                let sourceX = min(sourceWidth - 1, Int((Double(x) + 0.5) * Double(sourceWidth) / Double(width)))
                let value: UInt8
                if format == kCVPixelFormatType_OneComponent8 {
                    value = row.load(fromByteOffset: sourceX, as: UInt8.self)
                } else {
                    let float = row.loadUnaligned(fromByteOffset: sourceX * 4, as: Float.self)
                    value = UInt8(min(max(float, 0), 1) * 255)
                }
                coverage[y * width + x] = value
            }
        }

        self.init(width: width, height: height, coverage: coverage)
    }
}
