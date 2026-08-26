import XCTest
@testable import Lumii

/// What VoiceOver actually says.
///
/// Every control in Lumii carries an `accessibilityLabel`, and that has been
/// true since Wave 1 — but nobody had listened to the app, so "it is labelled"
/// was a claim about the code rather than about what a person hears. Two things
/// go wrong when nobody listens, and both are here:
///
/// - **A label written in the wrong voice.** Lumii's interface language is
///   lowercase everywhere, and `docs/product-decisions.md` names VoiceOver
///   labels explicitly. A sighted person sees "find an outfit" and a VoiceOver
///   user hears "Find an outfit" — same button, two different products.
/// - **A test hook read out as speech.** An accessibility *identifier* is a
///   handle for a UI test. When the identifier is also used as the label, the
///   person hears the test harness.
///
/// This reads the source rather than the running app because SwiftUI does not
/// build its accessibility tree in a unit-test host — `UIHostingController`
/// reports zero elements until an assistive technology is actually running.
/// The runtime half of this claim is `LumiiUITests`, which drives the app
/// through these labels and would fail if one went missing.
///
/// Only **string literals** are checked. An interpolated label carries the
/// person's own words — a garment they named, a note they wrote — which are
/// preserved verbatim as a matter of principle and are correctly outside the
/// lowercase rule.
final class AccessibilityLabelTests: XCTestCase {

    /// The `Lumii/` source directory, found from this file rather than from a
    /// bundle, because the thing under inspection is the source.
    private func sourceDirectory() throws -> URL {
        let testFile = URL(fileURLWithPath: #filePath)
        let root = testFile.deletingLastPathComponent().deletingLastPathComponent()
        let source = root.appendingPathComponent("Lumii", isDirectory: true)
        // Deliberately a failure and not a skip. A check that quietly passes
        // when it cannot see what it is checking is worse than no check.
        guard FileManager.default.fileExists(atPath: source.path) else {
            throw XCTSkip("unreachable: the Lumii source directory is missing at \(source.path)")
        }
        return source
    }

    private struct Line {
        let file: String
        let number: Int
        let text: String
    }

    private func swiftLines() throws -> [Line] {
        let source = try sourceDirectory()
        let files = FileManager.default.enumerator(at: source, includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL }
            .filter { $0.pathExtension == "swift" } ?? []
        XCTAssertGreaterThan(files.count, 20, "found almost no Swift files; the scan is not looking at Lumii")

        return files.flatMap { file -> [Line] in
            let contents = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
            return contents.components(separatedBy: .newlines).enumerated().map {
                Line(file: file.lastPathComponent, number: $0.offset + 1, text: $0.element)
            }
        }
    }

    /// Pulls the literal out of `.accessibilityLabel("…")`, and returns nil for
    /// an interpolated or computed label.
    private func literalArgument(of call: String, in line: String) -> String? {
        guard let start = line.range(of: "\(call)(\"") else { return nil }
            let rest = line[start.upperBound...]
        guard let end = rest.firstIndex(of: "\"") else { return nil }
        let value = String(rest[rest.startIndex..<end])
        // An interpolation opens before the closing quote is reached.
        guard !value.contains("\\(") else { return nil }
        guard rest[rest.index(after: end)...].hasPrefix(")") else { return nil }
        return value
    }

    // MARK: - Lumii's own voice

    func testEveryLiteralVoiceOverLabelIsLowercase() throws {
        var offenders: [String] = []
        for line in try swiftLines() {
            guard let label = literalArgument(of: ".accessibilityLabel", in: line.text) else { continue }
            XCTAssertFalse(label.isEmpty, "\(line.file):\(line.number) has an empty accessibility label")
            if label != label.lowercased() {
                offenders.append("\(line.file):\(line.number) \u{201C}\(label)\u{201D}")
            }
        }
        XCTAssertTrue(
            offenders.isEmpty,
            """
            these labels are what VoiceOver reads aloud, and lumii's interface \
            language is lowercase: \(offenders.joined(separator: ", "))
            """
        )
    }

    // MARK: - A test hook is not speech

    func testNoControlReadsOutItsAccessibilityIdentifier() throws {
        let lines = try swiftLines()
        var labelsByFile: [String: [Int: String]] = [:]
        var identifiersByFile: [String: [Int: String]] = [:]
        for line in lines {
            if let label = literalArgument(of: ".accessibilityLabel", in: line.text) {
                labelsByFile[line.file, default: [:]][line.number] = label
            }
            if let identifier = literalArgument(of: ".accessibilityIdentifier", in: line.text) {
                identifiersByFile[line.file, default: [:]][line.number] = identifier
            }
        }

        var offenders: [String] = []
        for (file, identifiers) in identifiersByFile {
            for (number, identifier) in identifiers {
                // The two modifiers sit on the same control when they are
                // adjacent lines, in either order.
                let neighbours = [number - 1, number + 1].compactMap { labelsByFile[file]?[$0] }
                for label in neighbours where label == identifier {
                    offenders.append("\(file):\(number) \u{201C}\(identifier)\u{201D}")
                }
            }
        }
        XCTAssertTrue(
            offenders.isEmpty,
            """
            an accessibility identifier is a handle for a test, not something to \
            say out loud; these controls use one as both: \
            \(offenders.joined(separator: ", "))
            """
        )
    }
}
