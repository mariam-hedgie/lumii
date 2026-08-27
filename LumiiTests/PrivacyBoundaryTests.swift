import XCTest
@testable import Lumii

/// Lumii's privacy non-negotiables, as a test rather than as a ritual.
///
/// Wave 5 ran this sweep by hand, as a list of greps typed into a terminal and
/// pasted into a handoff. That worked once. It has two problems as a practice:
/// a sweep somebody has to remember to run is a sweep that eventually is not
/// run, and a sweep whose result lives in a handoff cannot fail a build.
///
/// So Wave 6 turned it into this. The greps are the same ones, and now they run
/// on every gate.
///
/// **What this proves.** That the shipping sources contain no network client,
/// no analytics SDK, no credential, no person detection, no body measurement,
/// and that `Domain/` imports only Foundation. That is a real boundary and this
/// really holds it — every claim below was watched failing against a
/// deliberately planted violation.
///
/// **What it does not prove.** That Lumii makes no network call. A grep cannot
/// see a call made through a dependency, a URL assembled at runtime from
/// fragments, or an Apple framework that phones home on Lumii's behalf. There
/// are no third-party dependencies today, which is what makes the grep close to
/// sufficient; the day one is added, this stops being enough and a proxy
/// recording of a real session becomes the honest check.
final class PrivacyBoundaryTests: XCTestCase {

    // MARK: - No network

    func testNothingInLumiiCanMakeANetworkCall() throws {
        try assertAbsent(
            ["URLSession", "URLRequest", "NWConnection", "WKWebView", "CFNetwork",
             "dataTask", "URLProtocol", "NSURLConnection", "Network.framework"],
            because: "Lumii has no network. Not a policy — there is nowhere for a request to go."
        )
    }

    func testThereIsNoRemoteURLInTheSources() throws {
        let offenders = try lines(in: shippingSources).filter { line in
            guard line.text.contains("http://") || line.text.contains("https://") else { return false }
            // Doc comments cite specs and licences; those are prose, not calls.
            let trimmed = line.text.trimmingCharacters(in: .whitespaces)
            return !trimmed.hasPrefix("//") && !trimmed.hasPrefix("*") && !trimmed.hasPrefix("/*")
        }
        XCTAssertEqual(offenders.map(\.description), [], "a remote URL outside a comment")
    }

    // MARK: - No accounts, no backend, no payments

    func testThereIsNoAccountOrBackendOrPaymentCode() throws {
        // The social direction is confirmed and none of it is built. This is
        // the guard that keeps "not yet" from drifting into "somebody started".
        // Changing it is Mariam's decision, and it should be a visible one.
        try assertAbsent(
            ["Supabase", "Firebase", "CloudKit", "NSUbiquitous", "StoreKit",
             "SKProduct", "AuthenticationServices", "ASAuthorization", "Keychain", "SecItemAdd"],
            because: "no accounts, no backend, no sync, no payments — see docs/product-direction-social.md"
        )
    }

    // MARK: - No analytics, no telemetry, no secrets

    func testThereIsNoAnalyticsOrTelemetry() throws {
        try assertAbsent(
            ["Sentry", "Crashlytics", "Amplitude", "Mixpanel", "AppsFlyer",
             "os_log", "OSLog", "MetricKit", "NSUserActivity"],
            because: "no analytics, no telemetry, nothing reported anywhere"
        )
    }

    func testThereIsNoCredentialAnywhere() throws {
        try assertAbsent(
            ["apiKey", "api_key", "secretKey", "accessToken", "bearerToken",
             "clientSecret", "OAuth", "oauth"],
            because: "no API keys anywhere. There is no service to hold one for."
        )
    }

    func testNothingPrintsToTheConsoleInShippingCode() throws {
        let offenders = try lines(in: shippingSources).filter { line in
            let trimmed = line.text.trimmingCharacters(in: .whitespaces)
            guard !trimmed.hasPrefix("//") else { return false }
            return trimmed.hasPrefix("print(") || trimmed.contains(" print(") || trimmed.contains("\tprint(")
        }
        XCTAssertEqual(
            offenders.map(\.description), [],
            "a print() in shipping code writes somebody's wardrobe into the device log"
        )
    }

    // MARK: - No person, body, face, or pose

    func testVisionIsUsedForGarmentsAndNeverForPeople() throws {
        try assertAbsent(
            ["VNDetectFace", "VNDetectHuman", "DetectHumanBodyPose", "DetectFaceLandmarks",
             "VNDetectHumanRectangles", "DetectHumanBodyPoseRequest", "DetectFaceRectangles",
             "VNRecognizeAnimals", "PersonSegmentation", "VNGeneratePersonSegmentation"],
            because: "no face, body, pose, or person detection. Not even incidentally."
        )
    }

    func testVisionIsImportedInExactlyOnePlace() throws {
        let importers = try lines(in: shippingSources)
            .filter { $0.text.trimmingCharacters(in: .whitespaces) == "import Vision" }
            .map(\.file)
        XCTAssertEqual(
            importers, ["GarmentSegmentation.swift"],
            "Vision reached a second file. Every new use is a new chance to detect a person by accident."
        )
    }

    func testNoBodyMeasurementOrIntimateFitFieldExistsInTheDomain() throws {
        // The vocabulary here is deliberately narrow, and getting it narrow
        // took two passes. "waist" alone fires on `waistLayer` and
        // "high-waisted"; `inseam` fires on `FitSubject.inseam`; "bmi" fires
        // inside "submit". All three are facts about **clothes**, or not words
        // at all — a trouser inseam is a garment measurement a person can hold
        // an opinion about, which is exactly what the fit-rule vocabulary is
        // for. What is banned is measurements of a **body**.
        try assertAbsent(
            ["bodyWeight", "weightInKg", "bustSize", "braSize", "cupSize", "hipMeasurement",
             "waistMeasurement", "bodyMeasurement", "underbust", "bodyFat", "bodyMassIndex"],
            in: domainSources,
            because: "no measurements, no weight, no intimate-fit data — and none in the type system to tempt anyone"
        )
    }

    // MARK: - Nothing leaves the device

    func testNoCalendarOrLocationOrContactsAccess() throws {
        try assertAbsent(
            ["EventKit", "EKEventStore", "CoreLocation", "CLLocationManager",
             "CLGeocoder", "Contacts", "CNContactStore", "WeatherKit", "WKWeather"],
            because: "calendar, location and live weather are parked pending Mariam's decision"
        )
    }

    func testEveryFileWriteIsFileProtected() throws {
        let writes = try lines(in: shippingSources).filter {
            $0.text.contains(".write(to:") || $0.text.contains("data.write(")
        }
        XCTAssertFalse(writes.isEmpty, "the sweep found no writes at all, so it is not looking where it thinks")
        for write in writes {
            XCTAssertTrue(
                write.text.contains("completeFileProtection") || write.text.contains("writingOptions"),
                "\(write.description) writes without file protection"
            )
        }
    }

    // MARK: - Domain stays portable

    func testDomainImportsOnlyFoundation() throws {
        // Android is still a required platform, and it stays possible only as
        // long as the reasoning layer has no Apple UI in it.
        let allowed: Set<String> = ["Foundation"]
        var offenders: [String] = []
        for line in try lines(in: domainSources) {
            let trimmed = line.text.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix("import ") else { continue }
            let module = String(trimmed.dropFirst("import ".count))
                .trimmingCharacters(in: .whitespaces)
            if !allowed.contains(module) { offenders.append("\(line.description) — \(module)") }
        }
        XCTAssertEqual(offenders, [], "Domain/ must import only Foundation, so it stays portable")
    }

    // MARK: - The sweep is looking at something

    func testTheSweepActuallyReadsTheSources() throws {
        // Every assertion above is a negative. A sweep pointed at an empty set
        // of files passes all of them and proves nothing, which is the one way
        // this suite could be quietly worthless.
        XCTAssertGreaterThan(try shippingSources.count, 60, "too few source files; the walk is wrong")
        XCTAssertGreaterThan(try domainSources.count, 20, "too few Domain files; the walk is wrong")
        XCTAssertTrue(
            try lines(in: shippingSources).contains { $0.text.contains("CTFontManagerRegisterGraphicsFont") },
            "the sweep cannot see a string it is standing on, so its negatives mean nothing"
        )
    }

    // MARK: - Harness

    private struct SourceLine {
        let file: String
        let number: Int
        let text: String
        var description: String { "\(file):\(number)" }
    }

    private var repositoryRoot: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    }

    /// Everything that ships inside the app.
    private var shippingSources: [URL] {
        get throws { try swiftFiles(under: "Lumii") }
    }

    /// The portable reasoning layer.
    private var domainSources: [URL] {
        get throws { try swiftFiles(under: "Lumii/Domain") }
    }

    private func swiftFiles(under path: String) throws -> [URL] {
        let directory = repositoryRoot.appendingPathComponent(path)
        guard FileManager.default.fileExists(atPath: directory.path) else {
            struct MissingSources: Error, CustomStringConvertible {
                let path: String
                var description: String {
                    "no Lumii sources at \(path). #filePath records where this file was at compile "
                    + "time, so this only happens if the checkout moved after building."
                }
            }
            throw MissingSources(path: directory.path)
        }
        return FileManager.default.enumerator(at: directory, includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL }
            .filter { $0.pathExtension == "swift" } ?? []
    }

    private func lines(in files: [URL]) throws -> [SourceLine] {
        try files.flatMap { file -> [SourceLine] in
            let source = try String(contentsOf: file, encoding: .utf8)
            return source.split(separator: "\n", omittingEmptySubsequences: false)
                .enumerated()
                .map { SourceLine(file: file.lastPathComponent, number: $0.offset + 1, text: String($0.element)) }
        }
    }

    private func assertAbsent(
        _ needles: [String],
        in files: [URL]? = nil,
        because reason: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws {
        let searched = try files ?? shippingSources
        var offenders: [String] = []
        for source in try lines(in: searched) {
            // This file names every forbidden symbol, by necessity.
            guard source.file != "PrivacyBoundaryTests.swift" else { continue }
            // A comment is prose. This file's own doc comments have to be able
            // to name WeatherKit and say why it is parked, and
            // `GarmentSegmentation`'s explain what they segment — neither is a
            // call, and a sweep that cannot tell the difference gets switched
            // off within a wave.
            let trimmed = source.text.trimmingCharacters(in: .whitespaces)
            guard !trimmed.hasPrefix("//"), !trimmed.hasPrefix("*"), !trimmed.hasPrefix("/*") else { continue }

            for needle in needles where source.text.contains(needle) {
                offenders.append("\(source.description) — \(needle)")
            }
        }
        XCTAssertEqual(offenders.sorted(), [], "\(reason)\n\(offenders.sorted().joined(separator: "\n"))",
                       file: file, line: line)
    }
}
