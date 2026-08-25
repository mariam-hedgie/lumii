import XCTest
@testable import Lumii

/// Clustering on pixels made of arithmetic — no photograph required.
final class ColorClusteringTests: XCTestCase {

    private func lab(_ hex: String) -> LabColor {
        ColorScience.lab(from: RGBColor(hex: hex)!)
    }

    private func pixels(_ hex: String, count: Int, jitter: Double = 0) -> [LabColor] {
        var generator = ColorClustering.SeededGenerator(seed: 7)
        let base = lab(hex)
        return (0..<count).map { _ in
            guard jitter > 0 else { return base }
            return LabColor(
                lightness: base.lightness + Double.random(in: -jitter...jitter, using: &generator),
                a: base.a + Double.random(in: -jitter...jitter, using: &generator),
                b: base.b + Double.random(in: -jitter...jitter, using: &generator)
            )
        }
    }

    // MARK: - Behaviour

    func testAFlatColourComesBackAsOneColourNotFive() {
        let clusters = ColorClustering.cluster(pixels("1f2a44", count: 500, jitter: 1.5))

        XCTAssertEqual(clusters.count, 1)
        XCTAssertEqual(clusters[0].weight, 1, accuracy: 1e-9)
        XCTAssertLessThan(ColorScience.deltaE(clusters[0].center, lab("1f2a44")), 2)
    }

    func testNavyWithWhiteButtonsReportsBothInsteadOfAveragingToSlate() {
        let sample = pixels("1f2a44", count: 800, jitter: 1) + pixels("ffffff", count: 200, jitter: 1)
        let clusters = ColorClustering.cluster(sample)

        XCTAssertEqual(clusters.count, 2)

        let dominant = clusters[0]
        XCTAssertEqual(dominant.weight, 0.8, accuracy: 0.02)
        XCTAssertLessThan(
            ColorScience.deltaE(dominant.center, lab("1f2a44")), 3,
            "The dominant cluster must be navy itself, not navy pulled towards white"
        )

        let supporting = clusters[1]
        XCTAssertEqual(supporting.weight, 0.2, accuracy: 0.02)
        XCTAssertLessThan(ColorScience.deltaE(supporting.center, lab("ffffff")), 3)

        // The mistake this exists to avoid.
        let mean = LabColor(
            lightness: sample.reduce(0) { $0 + $1.lightness } / Double(sample.count),
            a: sample.reduce(0) { $0 + $1.a } / Double(sample.count),
            b: sample.reduce(0) { $0 + $1.b } / Double(sample.count)
        )
        XCTAssertGreaterThan(ColorScience.deltaE(mean, lab("1f2a44")), 10)
        XCTAssertGreaterThan(
            ColorScience.deltaE(mean, dominant.center), 10,
            "Averaging lands somewhere the clustering never goes"
        )
    }

    func testThreeDistinctColoursComeBackHeaviestFirst() {
        let sample = pixels("c8102e", count: 600)
            + pixels("2a5db0", count: 300)
            + pixels("f5d800", count: 100)
        let clusters = ColorClustering.cluster(sample)

        XCTAssertEqual(clusters.count, 3)
        XCTAssertEqual(clusters.map(\.weight).sorted(by: >), clusters.map(\.weight))
        XCTAssertEqual(clusters[0].weight, 0.6, accuracy: 0.01)
        XCTAssertEqual(clusters[2].weight, 0.1, accuracy: 0.01)
        XCTAssertEqual(clusters.reduce(0) { $0 + $1.weight }, 1, accuracy: 1e-9)
        XCTAssertEqual(clusters.reduce(0) { $0 + $1.pixelCount }, sample.count)
    }

    func testTwoShadesTooCloseToTellApartAreMergedIntoOne() {
        // A lit side and a shaded side of the same navy: two groups in the
        // maths, one colour to a person.
        let sample = pixels("1f2a44", count: 500) + pixels("222d48", count: 500)
        let clusters = ColorClustering.cluster(sample)

        XCTAssertEqual(clusters.count, 1)
        XCTAssertEqual(clusters[0].weight, 1, accuracy: 1e-9)
    }

    func testSpreadSeparatesAFlatColourFromAStretchedOne() {
        let flat = ColorClustering.cluster(pixels("9caf88", count: 400, jitter: 0.5))
        let stretched = ColorClustering.cluster(pixels("9caf88", count: 400, jitter: 6))

        XCTAssertLessThan(flat[0].spread, stretched[0].spread)
    }

    func testASmallDistinctColourIsNotSwallowedByTheDominantOne() {
        let sample = pixels("1f2a44", count: 970) + pixels("ffffff", count: 30)
        let clusters = ColorClustering.cluster(sample)

        XCTAssertEqual(clusters.count, 2, "k-means++ seeding exists precisely to keep this 3% visible")
        XCTAssertEqual(clusters[1].weight, 0.03, accuracy: 0.005)
    }

    // MARK: - Determinism

    func testTheSamePixelsAlwaysGiveTheSameAnswer() {
        let sample = pixels("c19a6b", count: 300) + pixels("1f2a44", count: 300) + pixels("ffffff", count: 100)

        let first = ColorClustering.cluster(sample)
        let second = ColorClustering.cluster(sample)

        XCTAssertEqual(first, second, "A review card must not change its mind between openings")
    }

    // MARK: - Edges

    func testNoPixelsGivesNoClustersRatherThanAGuess() {
        XCTAssertTrue(ColorClustering.cluster([]).isEmpty)
    }

    func testFewerPixelsThanClustersIsHandled() {
        let clusters = ColorClustering.cluster(pixels("c8102e", count: 2), maximumClusters: 5)
        XCTAssertEqual(clusters.count, 1)
    }
}
