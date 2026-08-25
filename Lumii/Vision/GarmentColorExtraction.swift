import Foundation

// MARK: - Readings

/// One colour Lumii actually found in the garment.
public struct GarmentColorReading: Sendable, Equatable {
    public let lab: LabColor
    /// sRGB hex of the cluster centre, no leading `#`.
    public let hex: String
    public let naming: ColorNameReading
    /// Share of the garment's pixels this colour accounts for, 0...1.
    public let weight: Double
    /// Mean ΔE of its pixels from the centre. A high spread is a colour spread
    /// across shadow and highlight rather than a flat one.
    public let spread: Double

    public init(lab: LabColor, hex: String, naming: ColorNameReading, weight: Double, spread: Double) {
        self.lab = lab
        self.hex = hex
        self.naming = naming
        self.weight = weight
        self.spread = spread
    }

    public var name: String { naming.name }
    public var family: ColorFamily { naming.family }

    /// The Domain value. `Domain` stores a name, an optional hex, and whether
    /// it leads — no Lab, no weights, no confidence.
    public func garmentColor(isDominant: Bool) -> GarmentColor {
        GarmentColor(name: naming.name, hex: hex, isDominant: isDominant)
    }
}

/// The colours of one garment: what leads, and what supports it.
///
/// Never a mean. A navy top with white buttons averages to a muddy slate, and
/// slate matches nothing anyone would style around — so this reports "navy,
/// with white" instead, which is both truer and usable.
public struct GarmentPalette: Sendable, Equatable {
    public let dominant: GarmentColorReading
    /// Meaningful further colours, heaviest first. Often empty, which is the
    /// right answer for a plain garment.
    public let supporting: [GarmentColorReading]
    /// How many pixels the reading is based on.
    public let sampledPixelCount: Int
    /// Share of neighbouring subject pixels that belong to different colours.
    /// Low means large flat areas; high means the colours are interleaved,
    /// which is what a pattern is.
    public let clusterBoundaryDensity: Double

    public init(
        dominant: GarmentColorReading,
        supporting: [GarmentColorReading],
        sampledPixelCount: Int,
        clusterBoundaryDensity: Double
    ) {
        self.dominant = dominant
        self.supporting = supporting
        self.sampledPixelCount = sampledPixelCount
        self.clusterBoundaryDensity = clusterBoundaryDensity
    }

    public var all: [GarmentColorReading] { [dominant] + supporting }
}

// MARK: - Extraction

/// Reads colour from the garment's pixels and nothing else.
public enum GarmentColorExtraction {

    /// Fewer subject pixels than this and the reading is not worth making.
    public static let minimumSubjectPixels = 48

    /// Clustering cost is linear in pixels; past this many the extra ones do
    /// not change the answer, so a regular stride is taken instead.
    public static let maximumClusteredSamples = 6000

    /// A supporting colour has to hold at least this much of the garment
    /// before it is worth a word. Below it, it is a shadow or a seam.
    public static let minimumSupportingWeight = 0.08

    /// The palette of the masked region, or nil when there is not enough of it.
    ///
    /// - Parameters:
    ///   - raster: the analysis-resolution image.
    ///   - mask: coverage at the *same* resolution. Mismatched sizes are
    ///     resampled rather than refused, but matching sizes are the intent.
    public static func palette(
        raster: RasterImage,
        mask: SubjectMask,
        maximumSupportingColors: Int = 3
    ) -> GarmentPalette? {
        guard raster.width > 0, raster.height > 0 else { return nil }

        let alignedMask = (mask.width == raster.width && mask.height == raster.height)
            ? mask
            : mask.resized(toWidth: raster.width, height: raster.height)

        // Only subject pixels. This is the whole point of segmenting first:
        // one bright wall behind a dark coat would otherwise become the
        // "dominant" colour of the coat.
        var labs: [LabColor] = []
        var gridIndex = [Int](repeating: -1, count: raster.pixelCount)
        labs.reserveCapacity(raster.pixelCount / 2)

        for y in 0..<raster.height {
            for x in 0..<raster.width where alignedMask.includes(x: x, y: y) {
                gridIndex[y * raster.width + x] = labs.count
                labs.append(ColorScience.lab(from: raster.color(atX: x, y: y)))
            }
        }

        guard labs.count >= minimumSubjectPixels else { return nil }

        let stride = max(1, labs.count / maximumClusteredSamples)
        let sample = stride == 1 ? labs : Swift.stride(from: 0, to: labs.count, by: stride).map { labs[$0] }

        let clusters = ColorClustering.cluster(sample)
        guard !clusters.isEmpty else { return nil }

        // Weights and spread come from every subject pixel, not just the
        // sample: the sample decides *which* colours exist, the full set
        // decides how much of the garment each one is.
        let centers = clusters.map(\.center)
        var assignment = [Int](repeating: 0, count: labs.count)
        var counts = [Int](repeating: 0, count: centers.count)
        var distanceSums = [Double](repeating: 0, count: centers.count)
        var sums = [(l: Double, a: Double, b: Double)](repeating: (0, 0, 0), count: centers.count)

        for (index, lab) in labs.enumerated() {
            var bestIndex = 0
            var bestDistance = Double.greatestFiniteMagnitude
            for (centerIndex, center) in centers.enumerated() {
                let dL = lab.lightness - center.lightness
                let da = lab.a - center.a
                let db = lab.b - center.b
                let distance = dL * dL + da * da + db * db
                if distance < bestDistance {
                    bestDistance = distance
                    bestIndex = centerIndex
                }
            }
            assignment[index] = bestIndex
            counts[bestIndex] += 1
            distanceSums[bestIndex] += bestDistance.squareRoot()
            sums[bestIndex].l += lab.lightness
            sums[bestIndex].a += lab.a
            sums[bestIndex].b += lab.b
        }

        var readings: [GarmentColorReading] = []
        for index in centers.indices where counts[index] > 0 {
            let count = Double(counts[index])
            // Recentre on the pixels that actually landed here. Averaging
            // inside one perceptually tight cluster is safe — it is averaging
            // *across* colours that produces mud.
            let center = LabColor(
                lightness: sums[index].l / count,
                a: sums[index].a / count,
                b: sums[index].b / count
            )
            readings.append(
                GarmentColorReading(
                    lab: center,
                    hex: ColorScience.rgb(from: center).hex,
                    naming: ColorNaming.name(for: center),
                    weight: count / Double(labs.count),
                    spread: distanceSums[index] / count
                )
            )
        }

        guard !readings.isEmpty else { return nil }
        readings.sort { $0.weight > $1.weight }

        let supporting = Array(
            readings.dropFirst().filter { $0.weight >= minimumSupportingWeight }.prefix(maximumSupportingColors)
        )

        return GarmentPalette(
            dominant: readings[0],
            supporting: supporting,
            sampledPixelCount: labs.count,
            clusterBoundaryDensity: boundaryDensity(
                raster: raster,
                mask: alignedMask,
                gridIndex: gridIndex,
                assignment: assignment
            )
        )
    }

    /// How often two neighbouring subject pixels belong to different colours.
    ///
    /// This is what separates a pattern from a shadow. A navy shirt under a
    /// window has two clusters — lit navy and shaded navy — but they meet along
    /// a single soft boundary, so the density is tiny. A striped shirt has the
    /// same two clusters meeting everywhere, and the density is large.
    private static func boundaryDensity(
        raster: RasterImage,
        mask: SubjectMask,
        gridIndex: [Int],
        assignment: [Int]
    ) -> Double {
        var comparisons = 0
        var differences = 0

        for y in 0..<raster.height {
            for x in 0..<raster.width {
                let index = gridIndex[y * raster.width + x]
                guard index >= 0 else { continue }
                let cluster = assignment[index]

                if x + 1 < raster.width {
                    let right = gridIndex[y * raster.width + x + 1]
                    if right >= 0 {
                        comparisons += 1
                        if assignment[right] != cluster { differences += 1 }
                    }
                }
                if y + 1 < raster.height {
                    let below = gridIndex[(y + 1) * raster.width + x]
                    if below >= 0 {
                        comparisons += 1
                        if assignment[below] != cluster { differences += 1 }
                    }
                }
            }
        }

        guard comparisons > 0 else { return 0 }
        return Double(differences) / Double(comparisons)
    }
}
