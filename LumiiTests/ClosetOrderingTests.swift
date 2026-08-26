import XCTest
@testable import Lumii

/// The closet's browse order is a statement about the person's own clothes, so
/// it has to be both truthful and stable.
final class ClosetOrderingTests: XCTestCase {
    private let base = Date(timeIntervalSinceReferenceDate: 780_000_000)

    private func piece(
        _ name: String,
        addedAfter offset: TimeInterval,
        wearCount: Int = 0,
        lastWornAt: Date? = nil,
        isFavourite: Bool = false
    ) -> ClosetItem {
        ClosetItem(
            name: name,
            category: .top,
            addedAt: base.addingTimeInterval(offset),
            isFavourite: isFavourite,
            wearCount: wearCount,
            lastWornAt: lastWornAt
        )
    }

    func testEveryOrderIsTotalSoTheClosetNeverReshufflesBetweenRenders() {
        // Three pieces that are identical on every sort key but `addedAt`.
        let pieces = [
            piece("c", addedAfter: 300),
            piece("a", addedAfter: 100),
            piece("b", addedAfter: 200),
        ]

        for sort in ClosetSort.allCases {
            let once = sort.apply(to: pieces).map(\.name)
            let twice = sort.apply(to: pieces.reversed()).map(\.name)
            XCTAssertEqual(
                once, twice,
                "\(sort.rawValue) left pieces equal, so their order depends on input order"
            )
        }
    }

    func testNeverWornIsNotTreatedAsWornLongAgo() {
        let worn = piece("worn last week", addedAfter: 0, wearCount: 1, lastWornAt: base)
        let neverWorn = piece("never worn", addedAfter: 100)

        XCTAssertEqual(
            ClosetSort.recentlyWorn.apply(to: [neverWorn, worn]).map(\.name),
            ["worn last week", "never worn"],
            "a piece with no recorded wear cannot outrank one that has a real date"
        )
        XCTAssertEqual(
            ClosetSort.notWornInAWhile.apply(to: [worn, neverWorn]).map(\.name),
            ["never worn", "worn last week"]
        )
    }

    func testMostWornAndFavouritesRankOnRecordedMemoryOnly() {
        let plain = piece("plain", addedAfter: 0)
        let often = piece("often", addedAfter: 100, wearCount: 4)
        let loved = piece("loved", addedAfter: 200, isFavourite: true)

        XCTAssertEqual(ClosetSort.mostWorn.apply(to: [plain, loved, often]).first?.name, "often")
        XCTAssertEqual(ClosetSort.favourites.apply(to: [plain, often, loved]).first?.name, "loved")
    }

    func testTheDefaultOrderIsTheOrderPiecesWereAdded() {
        let pieces = [piece("second", addedAfter: 200), piece("first", addedAfter: 100)]

        XCTAssertEqual(ClosetSort.default, .added)
        XCTAssertEqual(ClosetSort.default.apply(to: pieces).map(\.name), ["first", "second"])
    }
}
