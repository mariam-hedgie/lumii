import XCTest
import CoreGraphics
import SwiftUI
import UIKit
@testable import Lumii

/// Browsing the closet by photograph, and the placeholder that is half the design.
///
/// Wave 6 asked for image-led navigation. Looking at the code first turned up
/// something the request assumed was already true and was not: **no piece in
/// Lumii has ever carried a photograph.** `ClosetItemDraft.images` was never
/// written to, so `ClosetItem.images` was `[]` for every piece a person had
/// ever added, and the capture screen said so out loud — "lumii has no place to
/// file garment images yet, so it is used to read colour and then let go."
///
/// So this suite covers two things that had to arrive together:
///
/// - a **local garment media store**, so a photographed piece keeps its photo;
/// - a **tile** that shows the photograph when there is one and something
///   honest when there is not — which is the common case, because the 26-piece
///   sample closet has no photographs and never will.
final class ClosetBrowsingTests: XCTestCase {

    // MARK: - What a tile shows

    func testAPieceWithNoPhotographFallsBackToItsOwnColours() {
        let piece = ClosetItem(
            name: "Camel wool coat",
            category: .outerwear,
            attributes: GarmentAttributes(colors: [
                inferred(GarmentColor(name: "camel", hex: "C19A6B", isDominant: true)),
                inferred(GarmentColor(name: "cream", hex: "F3EAD9"))
            ])
        )
        XCTAssertEqual(
            ClosetTileArt.art(for: piece),
            .swatches([
                GarmentColor(name: "camel", hex: "C19A6B", isDominant: true),
                GarmentColor(name: "cream", hex: "F3EAD9")
            ])
        )
    }

    func testAPieceWithNeitherPhotographNorColourStillHasSomethingToShow() {
        // Every one of the 26 sample pieces is this case. If it renders as
        // nothing, the gallery is empty on the first run, which is when the
        // most people see it.
        let piece = ClosetItem(name: "Dark jeans", category: .bottom)
        XCTAssertEqual(ClosetTileArt.art(for: piece), .categoryMark(.bottom))
    }

    func testAPieceWithAPhotographShowsThePhotograph() {
        let image = LocalImageReference(relativePath: "a.jpg", kind: .front)
        let piece = ClosetItem(name: "Black boots", category: .shoes, images: [image])
        XCTAssertEqual(ClosetTileArt.art(for: piece), .photograph(image))
    }

    func testTheFrontPhotographWinsOverADetailShot() {
        // A detail shot of a button is a bad thumbnail for a coat.
        let detail = LocalImageReference(relativePath: "button.jpg", kind: .detail)
        let front = LocalImageReference(relativePath: "coat.jpg", kind: .front)
        let piece = ClosetItem(name: "Classic trench", category: .outerwear, images: [detail, front])
        XCTAssertEqual(ClosetTileArt.art(for: piece), .photograph(front))
    }

    func testAColourWithNoHexIsNotDrawnAsAGuessedColour() {
        // A named colour with no measured value is honest data. Painting a
        // swatch for it would be Lumii inventing a colour it does not know.
        let piece = ClosetItem(
            name: "Silk neck scarf",
            category: .accessory,
            attributes: GarmentAttributes(colors: [
                inferred(GarmentColor(name: "some kind of green"), from: .textInferred, confidence: .low)
            ])
        )
        XCTAssertEqual(ClosetTileArt.art(for: piece), .categoryMark(.accessory))
    }

    func testEveryCategoryHasItsOwnMarkSoTheGalleryIsNotOneRepeatedGlyph() {
        let marks = ClosetCategory.allCases.map { ClosetTileArt.symbolName(for: $0) }
        XCTAssertEqual(
            Set(marks).count, marks.count,
            "two categories share a mark, so a closet with no photographs looks like one thing repeated"
        )
        for mark in marks {
            XCTAssertFalse(mark.isEmpty)
        }
    }

    // MARK: - What a tile says out loud

    func testATileSaysEverythingTheRowSaid() {
        // The row this replaces read out the piece, its category, whether it is
        // wearable, and whether it is a sample. Losing any of that to make a
        // prettier grid would be a downgrade for anyone using VoiceOver.
        var piece = ClosetItem(name: "Cream cardigan", category: .layer)
        piece.availability = .laundry
        let sentence = ClosetTileArt.accessibilitySentence(for: piece, isSample: true)

        XCTAssertTrue(sentence.contains("Cream cardigan"))
        XCTAssertTrue(sentence.contains("layer"))
        XCTAssertTrue(sentence.contains("sample"))
        XCTAssertFalse(sentence.contains("ready to wear"), "a piece in the laundry is not ready to wear")
    }

    func testATileAnnouncesWhenItIsShowingAPlaceholderRatherThanAPhotograph() {
        // Otherwise a sighted person sees "no photo yet" and a VoiceOver user
        // hears nothing about it, and the two are looking at different apps.
        let piece = ClosetItem(name: "Dark jeans", category: .bottom)
        XCTAssertTrue(
            ClosetTileArt.accessibilitySentence(for: piece, isSample: false).contains("no photo"),
            "the tile does not say it has no photograph"
        )
    }

    func testTheTileSentenceIsLowercaseExceptForTheUserSOwnWords() {
        var piece = ClosetItem(name: "Camel wool coat", category: .outerwear)
        piece.note = UserWording("Bought in Rome.", writtenAt: Date())
        let sentence = ClosetTileArt.accessibilitySentence(for: piece, isSample: false)
        // Everything Lumii adds is lowercase; the two capitalised runs are the
        // person's own name for the piece and their own note.
        let lumiiWords = sentence
            .replacingOccurrences(of: "Camel wool coat", with: "")
            .replacingOccurrences(of: "Bought in Rome.", with: "")
        XCTAssertEqual(lumiiWords, lumiiWords.lowercased(), "lumii's half of \u{201C}\(sentence)\u{201D} is not lowercase")
    }

    // MARK: - The garment media store

    func testAPhotographWrittenToTheStoreCanBeReadBack() throws {
        let store = LocalMediaStore(directory: temporaryDirectory())
        let bytes = Data("not really a jpeg".utf8)
        let reference = try store.write(bytes, fileExtension: "jpg", kind: .front)

        XCTAssertEqual(store.data(for: reference), bytes)
        XCTAssertEqual(reference.kind, .front)
        XCTAssertFalse(reference.relativePath.contains("/"), "a relative path with a separator can escape the store")
    }

    func testTheStoreAsksForCompleteFileProtection() throws {
        // Not a detail. A garment photograph is a picture of the inside of
        // someone's home; on a locked phone it should be unreadable.
        //
        // **What this proves and what it does not.** It proves the store still
        // asks for `.completeFileProtection`, so an edit that drops the option
        // fails here. It does *not* prove the file ends up in that protection
        // class, and no test on this destination can: the iOS Simulator does
        // not implement data protection. Measured rather than assumed — a
        // write with `.completeFileProtection`, a write without it, and a plain
        // write all report `completeUntilFirstUserAuthentication`, in both the
        // temporary directory and Application Support. Reading the protection
        // key back would be a test that passes for a reason unrelated to the
        // claim. The class itself is verifiable only on a device.
        XCTAssertTrue(LocalMediaStore.writingOptions.contains(.completeFileProtection))
        XCTAssertTrue(LocalMediaStore.writingOptions.contains(.atomic))

        // And the write really does go through it: the bytes land, so the
        // option is on a path that runs rather than on a constant nobody uses.
        let store = LocalMediaStore(directory: temporaryDirectory())
        let reference = try store.write(Data("x".utf8), fileExtension: "jpg", kind: .front)
        XCTAssertEqual(store.data(for: reference), Data("x".utf8))
    }

    func testDeletingAPhotographIsIdempotentBecauseTheGoalIsNotOnThisDevice() throws {
        let store = LocalMediaStore(directory: temporaryDirectory())
        let reference = try store.write(Data("x".utf8), fileExtension: "jpg", kind: .front)
        store.delete(reference)
        store.delete(reference)
        XCTAssertNil(store.data(for: reference))
    }

    func testAMissingFileReadsAsNilRatherThanCrashing() {
        let store = LocalMediaStore(directory: temporaryDirectory())
        XCTAssertNil(store.data(for: LocalImageReference(relativePath: "gone.jpg", kind: .front)))
    }

    func testTheGarmentStoreAndTheReferenceStoreAreSeparateDirectories() {
        // A garment photo and a reference image a person clipped are different
        // things with different lifecycles; deleting a garment must not reach
        // into someone's lookbook.
        XCTAssertNotEqual(LocalMediaStore.garments().directory, LocalMediaStore.references().directory)
        XCTAssertTrue(LocalMediaStore.garments().directory.path.contains("garments"))
    }

    // MARK: - Capture keeps the photograph

    func testAPieceCapturedWithAPhotographKeepsIt() async throws {
        let store = LocalMediaStore(directory: temporaryDirectory())
        let model = await GarmentCaptureModel(media: store)
        await model.read(solidImage())
        await MainActor.run {
            model.name = "Camel wool coat"
            let item = model.addPiece()
            XCTAssertEqual(item?.images.count, 1, "the photograph was read and then thrown away")
            if let reference = item?.images.first {
                XCTAssertNotNil(store.data(for: reference), "the piece points at a file that is not there")
            }
        }
    }

    func testAPieceAddedWithNoPhotographCarriesNoImageReference() async {
        let store = LocalMediaStore(directory: temporaryDirectory())
        let model = await GarmentCaptureModel(media: store)
        await MainActor.run {
            model.name = "Dark jeans"
            XCTAssertEqual(model.addPiece()?.images, [], "a piece with no photo should not point at one")
        }
    }

    func testCaptureWithNoMediaStoreStillAddsThePiece() async {
        // The deterministic-fallback rule: storage is an enhancement of
        // capture, never a precondition for it. A full disk must not stop
        // someone adding a garment by name.
        let model = await GarmentCaptureModel(media: nil)
        await model.read(solidImage())
        await MainActor.run {
            model.name = "White scoop"
            let item = model.addPiece()
            XCTAssertNotNil(item, "capture refused the piece because it could not file the photo")
            XCTAssertEqual(item?.images, [])
        }
    }

    // MARK: - Removing a piece removes its photograph

    @MainActor
    func testRemovingAPieceDeletesItsPhotographFromDisk() throws {
        let store = LocalMediaStore(directory: temporaryDirectory())
        let reference = try store.write(Data("x".utf8), fileExtension: "jpg", kind: .front)
        let model = LumiiAppModel.preview(media: store)
        let piece = ClosetItem(name: "Camel wool coat", category: .outerwear, images: [reference])
        model.add(piece)

        model.remove(itemID: piece.id)

        XCTAssertNil(
            store.data(for: reference),
            "the piece is gone from the closet but its photograph is still on the phone"
        )
    }

    // MARK: - The gallery survives the phone it is on

    @MainActor
    func testTheGalleryFitsThePhoneAndGrowsTallerAtAX5() {
        // The failure this is here for is the one Wave 5 found on the closet
        // screen: a layout whose ideal width is its content asks for more
        // width than the phone has, and lays its first column out at a
        // negative x. A grid with a fixed column count does exactly that when
        // the type grows.
        let pieces = Array(LumiiSampleCloset.items.prefix(6))
        let gallery = ClosetGallery(pieces: pieces, isSample: true, select: { _ in })
            .lumiiTheme(LumiiThemeController.ephemeral())
            .frame(width: 402)

        let standard = size(of: gallery, at: .large)
        let ax5 = size(of: gallery, at: .accessibilityExtraExtraExtraLarge)

        XCTAssertLessThanOrEqual(
            ax5.width, 402.5,
            "the gallery asks for \(ax5.width)pt of width on a 402pt phone at AX5"
        )
        XCTAssertGreaterThan(
            ax5.height, standard.height,
            "the gallery is \(ax5.height)pt at AX5 and \(standard.height)pt at the default size — "
            + "larger type is not making it taller, so something is being dropped or truncated"
        )
    }

    @MainActor
    func testTheGalleryDropsToOneColumnAtAX5SoNamesHaveRoom() {
        // Two columns at AX5 gives each garment ~180pt for a name that wants
        // three times that, so every tile truncates — the swap tray defect
        // from Wave 5, in a new place. Measured as a height ratio: one column
        // of six is far taller than two columns of three.
        let pieces = Array(LumiiSampleCloset.items.prefix(6))
        let gallery = ClosetGallery(pieces: pieces, isSample: false, select: { _ in })
            .lumiiTheme(LumiiThemeController.ephemeral())
            .frame(width: 402)

        let standard = size(of: gallery, at: .large).height
        let ax5 = size(of: gallery, at: .accessibilityExtraExtraExtraLarge).height

        // The threshold is measured, not guessed, and the first attempt at it
        // was wrong. Six sample tiles come to 988pt at the default size. At
        // AX5 they are **4377pt on one column and 2008pt on two** — ratios of
        // 4.43 and 2.03. An earlier version of this asserted "> 2", which the
        // two-column layout cleared by 0.03, so the guard passed with the
        // defect in place. 3 sits in the gap with room on both sides.
        XCTAssertGreaterThan(
            ax5 / standard, 3,
            "six tiles are \(standard)pt at the default size and \(ax5)pt at AX5, a ratio of "
            + "\(ax5 / standard). One column measures about 4.4 and two columns about 2.0, so "
            + "this is still laying out two across and every name will truncate."
        )
    }

    @MainActor
    private func size(of view: some SwiftUI.View, at category: UIContentSizeCategory) -> CGSize {
        let host = UIHostingController(rootView: view)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
        window.rootViewController = host
        window.makeKeyAndVisible()
        host.traitOverrides.preferredContentSizeCategory = category
        host.view.setNeedsLayout()
        host.view.layoutIfNeeded()
        return host.sizeThatFits(in: CGSize(width: 402, height: CGFloat.greatestFiniteMagnitude))
    }

    // MARK: - Helpers

    /// A colour Lumii read off a photograph rather than one the person stated.
    /// `Attributed.propose` is the only inference path by design, so this goes
    /// through it rather than fabricating a confirmed value.
    private func inferred(
        _ colour: GarmentColor,
        from source: DerivedProvenance = .imageInferred,
        confidence: Confidence = .high
    ) -> Attributed<GarmentColor> {
        var attributed = Attributed<GarmentColor>.unknown(colour)
        attributed.propose(colour, from: source, confidence: confidence)
        return attributed
    }

    private func temporaryDirectory() -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("lumii-media-tests", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    private func solidImage(width: Int = 400, height: Int = 400) -> CGImage {
        let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        context.setFillColor(red: 0.76, green: 0.60, blue: 0.42, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()!
    }
}
