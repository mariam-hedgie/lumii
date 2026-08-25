import XCTest
@testable import Lumii

final class TodayProbeTests: XCTestCase {
    private func probe(_ text: String, _ intelligence: any StyleIntelligence) async {
        do {
            let u = try await intelligence.understand(text, in: RequestMoment())
            print("PROBE \"\(text)\" source=\(u.source) isEmpty=\(u.isEmpty) chips=\(u.activeConstraints.map { "\($0.kind.rawValue):\($0.value.displayName)" }) activities=\(u.activities.map(\.name)) ambig=\(u.ambiguities.map(\.phrase))")
            let outcome = StyleRecommendationEngine().recommend(
                RecommendationContext(closet: LumiiSampleCloset.items, request: u.styleRequest())
            )
            if case .look(let look) = outcome {
                print("PROBE   items=\(look.items.map(\.name)) caveats=\(look.caveats.map(\.text)) lookClauses=\(look.reason.clauses.filter { $0.itemID == nil }.map(\.text))")
                print("PROBE   firstAltLayer=\(look.alternatives.first { !$0.options.isEmpty }.map { "\($0.label) -> \($0.options.map(\.item.name))" } ?? "none")")
            } else if case .needs(let gaps) = outcome {
                print("PROBE   needs=\(gaps.map { "\($0.label): \($0.request) blocking=\($0.isBlocking)" })")
            }
        } catch {
            print("PROBE \"\(text)\" threw \(error)")
        }
    }

    func testProbeStrings() async {
        let d = DeterministicStyleIntelligence()
        for text in ["Dinner after class", "Dinner after class, cute but I need to walk", "Coffee date after class", "qwertyuiop", "   "] {
            await probe(text, d)
        }
        print("PROBE composed onDevice ---")
        let c = ComposedStyleIntelligence.onDevice()
        for text in ["Dinner after class", "Coffee date after class"] {
            await probe(text, c)
        }
    }

    func testProbeEmptyCloset() {
        let outcome = StyleRecommendationEngine().recommend(RecommendationContext(closet: []))
        if case .needs(let gaps) = outcome {
            print("PROBE emptyCloset needs=\(gaps.map { "[\($0.label)] \($0.request) blocking=\($0.isBlocking) slot=\($0.slot.rawValue)" })")
        }
    }

    @MainActor
    func testReferenceCanPreviewThenKeepOnTheActiveTodayLook() async throws {
        let session = TodaySession()
        let dependencies = TodaySession.Dependencies(
            intelligence: DeterministicStyleIntelligence(),
            engine: StyleRecommendationEngine(),
            closet: LumiiSampleCloset.items
        )
        await session.submit("Dinner after class", using: dependencies)
        let original = try XCTUnwrap(session.currentOutfit())
        let reference = ReferenceReading().reference(describedAs: "cream cardigan with dark jeans and loafers")

        XCTAssertTrue(session.previewReference(reference), "A reference should be safe to try on before it changes Today.")
        XCTAssertTrue(session.isPreviewingReference)
        XCTAssertEqual(session.currentOutfit(), original, "Preview must not become the saved look.")

        XCTAssertTrue(session.keepReferencePreview())
        XCTAssertFalse(session.isPreviewingReference)
        XCTAssertNotNil(session.currentOutfit())
    }

    @MainActor
    func testKeepingTheSameActiveLookTwiceCallsTheWriterTwice() async {
        let session = TodaySession()
        await session.submit(
            "Dinner after class",
            using: TodaySession.Dependencies(
                intelligence: DeterministicStyleIntelligence(),
                engine: StyleRecommendationEngine(),
                closet: LumiiSampleCloset.items
            )
        )
        var saves = 0

        XCTAssertTrue(session.keepLook { _ in saves += 1; return true })
        XCTAssertTrue(session.keepLook { _ in saves += 1; return true })
        XCTAssertEqual(saves, 2)
    }

    @MainActor
    func testActiveLookKeepsTheExactPromptVisible() async {
        let session = TodaySession()
        let prompt = "Dinner after class, cute but I need to walk"
        await session.submit(
            prompt,
            using: TodaySession.Dependencies(
                intelligence: DeterministicStyleIntelligence(),
                engine: StyleRecommendationEngine(),
                closet: LumiiSampleCloset.items
            )
        )

        XCTAssertEqual(session.sentPrompt, prompt)
    }
}
