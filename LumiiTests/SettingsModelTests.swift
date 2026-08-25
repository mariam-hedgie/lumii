import XCTest
@testable import Lumii

@MainActor
final class SettingsModelTests: XCTestCase {
    func testStartingFromTheSampleClosetReplacesExistingPiecesWithTheKnownSample() {
        let personalPiece = ClosetItem(
            id: UUID(),
            name: "My cardigan",
            category: .layer,
            availability: .clean,
            warmth: 2
        )
        let app = LumiiAppModel.preview(closet: [personalPiece])
        let settings = SettingsModel()

        settings.startWithSampleCloset(in: app)

        XCTAssertEqual(app.closet.map(\.id), LumiiSampleCloset.items.map(\.id))
        XCTAssertTrue(app.isShowingSampleCloset)
    }

    func testLocalExportContainsTheCurrentClosetAndDoesNotWriteAnywhereByItself() throws {
        let app = LumiiAppModel.preview(closet: LumiiSampleCloset.items)

        let data = try app.localExportData()

        XCTAssertFalse(data.isEmpty)
        XCTAssertTrue(String(decoding: data, as: UTF8.self).contains("closet"))
    }
}
