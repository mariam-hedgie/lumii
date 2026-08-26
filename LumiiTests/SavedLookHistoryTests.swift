import XCTest
@testable import Lumii

final class SavedLookHistoryTests: XCTestCase {
    func testHistoryShowsNewestSavedLookFirst() {
        let base = Date(timeIntervalSinceReferenceDate: 780_000_000)
        let older = SavedOutfit(originalRequest: "class", itemIDs: [], savedAt: base)
        let newer = SavedOutfit(originalRequest: "dinner", itemIDs: [], savedAt: base.addingTimeInterval(86_400))

        XCTAssertEqual(SavedLookHistory.ordered([older, newer]).map(\.id), [newer.id, older.id])
    }
}
