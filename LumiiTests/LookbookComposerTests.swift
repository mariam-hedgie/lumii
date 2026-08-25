import XCTest
@testable import Lumii

@MainActor
final class LookbookComposerTests: XCTestCase {
    func testCreatingATextReferencePreservesTheUsersWordsAndFilesItInTheSelectedLookbook() throws {
        let workspace = LookbookWorkspace.preview()
        let composer = LookbookComposer(workspace: workspace)

        composer.newLookbookName = "Internship fits"
        XCTAssertTrue(composer.createLookbook())
        let lookbook = try XCTUnwrap(workspace.lookbooks.first)

        composer.selectedLookbookID = lookbook.id
        composer.referenceText = "Cream cardigan over dark jeans with loafers — polished but easy"

        XCTAssertTrue(composer.saveTextReference())

        let reference = try XCTUnwrap(workspace.references.first)
        XCTAssertEqual(reference.sourceType, .textDescription)
        XCTAssertEqual(reference.note.originalText, "Cream cardigan over dark jeans with loafers — polished but easy")
        XCTAssertFalse(reference.ingredients.isEmpty, "Lumii should keep its reading separate from the user's own note")
        XCTAssertEqual(workspace.lookbooks.first?.referenceIDs, [reference.id])
    }

    func testBlankNamesAndReferencesAreNotSaved() {
        let workspace = LookbookWorkspace.preview()
        let composer = LookbookComposer(workspace: workspace)

        composer.newLookbookName = "  \n"
        composer.referenceText = "  "

        XCTAssertFalse(composer.createLookbook())
        XCTAssertFalse(composer.saveTextReference())
        XCTAssertTrue(workspace.lookbooks.isEmpty)
        XCTAssertTrue(workspace.references.isEmpty)
    }
}
