import Foundation

/// One group of similar pixels found in a garment.
public struct ColorCluster: Sendable, Equatable, Hashable {
    /// The representative colour, in CIELAB.
    public let center: LabColor
    /// Share of the analysed pixels that belong here, 0...1.
    public let weight: Double
    public let pixelCount: Int
    /// Mean ΔE of members from the centre. A tight cluster is a flat colour; a
    /// loose one is a colour spread across shadow and highlight.
    public let spread: Double

    public init(center: LabColor, weight: Double, pixelCount: Int, spread: Double) {
        self.center = center
        self.weight = weight
        self.pixelCount = pixelCount
        self.spread = spread
    }
}

/// Finds the colours actually present in a set of pixels.
///
/// The reason this exists rather than a mean: averaging is the single most
/// common mistake in colour extraction. A navy top with white buttons averages
/// to a muddy slate, and slate matches nothing anybody would style around. So
/// Lumii clusters instead and reports the dominant group plus what supports it,
/// which is both truer and far more useful — "navy, with white" is an outfit
/// fact; "slate" is an arithmetic artefact.
///
/// Clustering happens in CIELAB so that the distance the algorithm minimises is
/// approximately the difference a person sees.
public enum ColorClustering {

    /// Deterministic PRNG. Colour extraction must give the same answer for the
    /// same photo every time it runs, or a review card would change its mind
    /// between openings.
    struct SeededGenerator: RandomNumberGenerator {
        private var state: UInt64

        init(seed: UInt64) { state = seed == 0 ? 0x9E3779B97F4A7C15 : seed }

        mutating func next() -> UInt64 {
            state &+= 0x9E3779B97F4A7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
            z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            return z ^ (z >> 31)
        }
    }

    /// Groups pixels into perceptually distinct colours, heaviest first.
    ///
    /// - Parameters:
    ///   - pixels: the pixels to analyse. For a garment these must already be
    ///     restricted to the subject; background pixels drag every centre.
    ///   - maximumClusters: an upper bound, not a target. Clusters that end up
    ///     closer than `mergeThreshold` are merged, so a flat garment honestly
    ///     returns one colour rather than being split into five shades of navy.
    ///   - mergeThreshold: ΔE below which two centres are the same colour to a
    ///     person. The default sits well above the just-noticeable difference.
    public static func cluster(
        _ pixels: [LabColor],
        maximumClusters: Int = 5,
        mergeThreshold: Double = 9,
        iterations: Int = 24,
        seed: UInt64 = 0x4C554D49_5643
    ) -> [ColorCluster] {
        guard !pixels.isEmpty else { return [] }

        let k = max(1, min(maximumClusters, pixels.count))
        var centers = seedCenters(pixels, k: k, seed: seed)
        var assignments = [Int](repeating: 0, count: pixels.count)

        for _ in 0..<iterations {
            var changed = false
            for (index, pixel) in pixels.enumerated() {
                let nearest = nearestCenterIndex(to: pixel, in: centers)
                if assignments[index] != nearest {
                    assignments[index] = nearest
                    changed = true
                }
            }

            var sums = [(l: Double, a: Double, b: Double, count: Int)](
                repeating: (0, 0, 0, 0), count: centers.count
            )
            for (index, pixel) in pixels.enumerated() {
                let cluster = assignments[index]
                sums[cluster].l += pixel.lightness
                sums[cluster].a += pixel.a
                sums[cluster].b += pixel.b
                sums[cluster].count += 1
            }

            for index in centers.indices where sums[index].count > 0 {
                let count = Double(sums[index].count)
                centers[index] = LabColor(
                    lightness: sums[index].l / count,
                    a: sums[index].a / count,
                    b: sums[index].b / count
                )
            }

            if !changed { break }
        }

        var groups = collect(pixels: pixels, assignments: assignments, centers: centers)
        groups = merge(groups, threshold: mergeThreshold, totalPixels: pixels.count)
        return groups.sorted { lhs, rhs in
            lhs.weight == rhs.weight ? lhs.center.lightness < rhs.center.lightness : lhs.weight > rhs.weight
        }
    }

    // MARK: Seeding

    /// k-means++ seeding: the first centre is chosen at random, and each
    /// further centre is drawn with probability proportional to its squared
    /// distance from the nearest existing centre. That keeps a small but
    /// distinct colour — the white buttons on a navy shirt — from being
    /// swallowed by a run of near-identical random starts.
    private static func seedCenters(_ pixels: [LabColor], k: Int, seed: UInt64) -> [LabColor] {
        var generator = SeededGenerator(seed: seed)
        var centers: [LabColor] = [pixels[Int.random(in: 0..<pixels.count, using: &generator)]]

        var squaredDistances = pixels.map { pixel in
            pow(ColorScience.deltaE(pixel, centers[0]), 2)
        }

        while centers.count < k {
            let total = squaredDistances.reduce(0, +)
            guard total > 1e-9 else { break } // Every pixel is already covered.

            let target = Double.random(in: 0..<total, using: &generator)
            var running = 0.0
            var chosen = pixels.count - 1
            for (index, distance) in squaredDistances.enumerated() {
                running += distance
                if running >= target {
                    chosen = index
                    break
                }
            }

            let newCenter = pixels[chosen]
            centers.append(newCenter)
            for index in pixels.indices {
                squaredDistances[index] = min(
                    squaredDistances[index],
                    pow(ColorScience.deltaE(pixels[index], newCenter), 2)
                )
            }
        }

        return centers
    }

    private static func nearestCenterIndex(to pixel: LabColor, in centers: [LabColor]) -> Int {
        var bestIndex = 0
        var bestDistance = Double.greatestFiniteMagnitude
        for (index, center) in centers.enumerated() {
            let dL = pixel.lightness - center.lightness
            let da = pixel.a - center.a
            let db = pixel.b - center.b
            let distance = dL * dL + da * da + db * db
            if distance < bestDistance {
                bestDistance = distance
                bestIndex = index
            }
        }
        return bestIndex
    }

    // MARK: Assembly

    private static func collect(
        pixels: [LabColor],
        assignments: [Int],
        centers: [LabColor]
    ) -> [ColorCluster] {
        var members = [[LabColor]](repeating: [], count: centers.count)
        for (index, pixel) in pixels.enumerated() {
            members[assignments[index]].append(pixel)
        }

        let total = Double(pixels.count)
        return centers.indices.compactMap { index in
            let group = members[index]
            guard !group.isEmpty else { return nil }
            let center = centers[index]
            let spread = group.reduce(0.0) { $0 + ColorScience.deltaE($1, center) } / Double(group.count)
            return ColorCluster(
                center: center,
                weight: Double(group.count) / total,
                pixelCount: group.count,
                spread: spread
            )
        }
    }

    /// Repeatedly folds together any two clusters a person could not tell
    /// apart, so the palette reports distinct colours rather than an arbitrary
    /// `k` of them.
    private static func merge(
        _ clusters: [ColorCluster],
        threshold: Double,
        totalPixels: Int
    ) -> [ColorCluster] {
        var working = clusters

        var didMerge = true
        while didMerge && working.count > 1 {
            didMerge = false
            outer: for first in 0..<working.count {
                for second in (first + 1)..<working.count
                where ColorScience.deltaE(working[first].center, working[second].center) <= threshold {
                    let a = working[first]
                    let b = working[second]
                    let count = a.pixelCount + b.pixelCount
                    let weightA = Double(a.pixelCount) / Double(count)
                    let weightB = Double(b.pixelCount) / Double(count)
                    let center = LabColor(
                        lightness: a.center.lightness * weightA + b.center.lightness * weightB,
                        a: a.center.a * weightA + b.center.a * weightB,
                        b: a.center.b * weightA + b.center.b * weightB
                    )
                    let merged = ColorCluster(
                        center: center,
                        weight: Double(count) / Double(max(totalPixels, 1)),
                        pixelCount: count,
                        spread: a.spread * weightA + b.spread * weightB
                            + ColorScience.deltaE(a.center, b.center) / 2
                    )
                    working.remove(at: second)
                    working[first] = merged
                    didMerge = true
                    break outer
                }
            }
        }

        return working
    }
}
