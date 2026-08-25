import XCTest
@testable import Lumii

final class LumiiSampleClosetTests: XCTestCase {
    func testTheFictionalDemoClosetContainsEditableStyleBriefFormulas() {
        let names = Set(LumiiSampleCloset.items.map(\.name))

        XCTAssertTrue(names.contains("White lace-trim cami"))
        XCTAssertTrue(names.contains("Low-rise dark bootcut jeans"))
        XCTAssertTrue(names.contains("Cream fitted cardigan"))
        XCTAssertTrue(names.contains("Charcoal tailored trousers"))
        XCTAssertTrue(names.contains("Denim mini skort"))
        XCTAssertTrue(names.contains("Gold hoop earrings"))
        XCTAssertTrue(names.contains("Black shoulder bag"))
    }

    func testEveryDemoPieceIsExplicitlyFictionalAndHasNoImageOrFitClaim() {
        XCTAssertTrue(LumiiSampleCloset.items.allSatisfy { item in
            item.images.isEmpty && item.fitNotes.isEmpty && item.originalNote.contains("Fictional sample")
        })
    }
}
