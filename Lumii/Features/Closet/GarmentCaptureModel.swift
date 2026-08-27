import CoreGraphics
import Foundation
import Observation

// MARK: - Mission

/// Why this capture is happening.
///
/// `first-screen-flow.md` is explicit: when the closet is thin, Lumii asks for
/// *the one piece it needs next*, tied to what the user actually asked for. It
/// never opens an inventory checklist. A mission is that contract, in a type:
/// one category, one sentence of reason, and the user's own request quoted back
/// to them verbatim.
public struct CaptureMission: Sendable, Equatable {
    /// The piece Lumii needs to finish the look, when there is one.
    public let neededCategory: ClosetCategory?
    /// What the user asked for, exactly as they wrote it. Never rephrased.
    public let requestWording: String

    public init(neededCategory: ClosetCategory? = nil, requestWording: String = "") {
        self.neededCategory = neededCategory
        self.requestWording = requestWording
    }

    /// Adding a piece with no live request behind it. Still contained: one
    /// piece, one card, and no checklist.
    public static let openEnded = CaptureMission()

    /// The headline on the capture card.
    public var headline: String {
        guard let neededCategory else { return "one piece at a time." }
        return "add a \(neededCategory.displayName) and lumii can finish this."
    }

    /// Why this particular piece, in plain language. Nil when there is no
    /// request to trace it back to — Lumii does not invent a reason.
    public var reason: String? {
        let quoted = requestWording.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !quoted.isEmpty else { return nil }
        guard let neededCategory else {
            return "you asked for: “\(quoted)”."
        }
        return "you asked for: “\(quoted)”. a \(neededCategory.displayName) is the piece lumii is missing."
    }

    /// The one line that keeps this from becoming an inventory task.
    public var scopeNote: String {
        "just this one piece. lumii does not need your whole wardrobe to be useful."
    }
}

// MARK: - Photo state

/// What has happened to the photograph, if there is one.
public enum CapturePhotoState: Equatable, Sendable {
    /// No photo yet. A piece can still be added by name alone.
    case awaiting
    /// Reading the photo, on this device.
    case analysing
    /// A photo Lumii read something from.
    case read
    /// A photo Lumii would not open, with the reason in the user's terms.
    case refused(String)

    public var isBusy: Bool { self == .analysing }
}

// MARK: - Model

/// The capture and review card's logic, with no SwiftUI in it.
///
/// Everything the review card promises is enforced here rather than in the
/// view, so it can be tested without a simulator:
///
/// - A proposal is written through `Attributed.propose`, from `.imageInferred`,
///   and becomes user-confirmed only through an explicit `accept…` call.
/// - `note` is the user's verbatim wording and no accept, edit, or inference
///   path writes to it.
/// - The capture-quality score caps every proposal's confidence before the user
///   sees it, and the cap is readable as `proposalCeiling`.
/// - An unnamed piece is refused with a message that says what to do.
@MainActor
@Observable
public final class GarmentCaptureModel {

    // MARK: What the user is filling in

    /// The user's name for the piece. The one required field.
    public var name: String = ""
    public var category: ClosetCategory
    public var availability: Availability = .clean
    /// The user's note, exactly as typed. Never normalised, never replaced by a
    /// tidier derived tag.
    public var note: String = ""

    /// Warmth the user set, or nil because they have not said.
    ///
    /// Deliberately optional. A photograph cannot show warmth, and defaulting
    /// it to a number would store a fabricated value as something the user
    /// confirmed. Nil stays nil all the way into the closet item.
    public private(set) var statedWarmth: Int?

    // MARK: What Lumii read

    public let mission: CaptureMission
    public private(set) var photoState: CapturePhotoState = .awaiting
    /// The analysis of the current photo, or nil when there is none.
    public private(set) var analysis: GarmentVisionAnalysis?
    /// The photo itself, for the review card.
    ///
    /// Until Wave 6 this was the *only* place a garment photograph ever lived:
    /// it was read for colour and then let go when the sheet closed, so no
    /// piece in anybody's closet had ever carried a picture. It is now filed
    /// into the local garment store when the piece is added, which is what
    /// makes browsing the closet by photograph possible at all.
    public private(set) var photo: CGImage?

    /// The bytes to file, if the piece is added.
    ///
    /// The library path already has encoded bytes and the original is better
    /// than anything re-encoded from a decoded bitmap, so it is kept as-is.
    /// The camera path hands back a `CGImage` and has to be encoded.
    private var photoBytes: (data: Data, fileExtension: String)?

    /// Proposals and confirmations for this piece, in the domain's own types.
    /// Every value in here knows where it came from.
    public private(set) var attributes = GarmentAttributes()

    // MARK: Validation

    /// The reason the last add attempt was refused, in the user's terms.
    public private(set) var validationMessage: String?
    /// Drives the alert. Set true only by a refused add.
    public var isShowingValidation = false

    // MARK: Seams

    private let analyser: GarmentVisionAnalyzer
    private let imageLimits: GarmentImageLimits
    private let clock: @Sendable () -> Date

    /// Where a kept photograph is filed. Optional on purpose: capture works
    /// without it, and a store that cannot be written to must not be able to
    /// stop somebody adding a garment by name.
    private let media: (any GarmentMediaStoring)?

    public init(
        mission: CaptureMission = .openEnded,
        analyser: GarmentVisionAnalyzer = GarmentVisionAnalyzer(),
        limits: GarmentImageLimits = .standard,
        media: (any GarmentMediaStoring)? = LocalMediaStore.garments(),
        clock: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.mission = mission
        self.category = mission.neededCategory ?? .top
        self.analyser = analyser
        self.imageLimits = limits
        self.media = media
        self.clock = clock
    }

    // MARK: - Reading a photo

    /// Validates and reads one garment photograph, on this device.
    ///
    /// Never throws out to the caller: a file Lumii will not open becomes a
    /// `refused` state carrying the sentence to show, because a capture that
    /// fails silently is worse than one that fails loudly.
    public func readPhoto(data: Data) async {
        photoState = .analysing
        let decoded: CGImage
        do {
            decoded = try GarmentImageIntake.decode(data, limits: imageLimits)
        } catch let error as GarmentImageError {
            photo = nil
            analysis = nil
            photoState = .refused(error.userFacingMessage)
            return
        } catch {
            photo = nil
            analysis = nil
            photoState = .refused("lumii could not open that photo.")
            return
        }
        await read(decoded)

        // Keep the *original* bytes rather than what `read` re-encoded. A
        // photo out of the library is already a good file; round-tripping it
        // through a decoded bitmap would cost a generation of quality for
        // nothing.
        guard case .read = photoState else { return }
        photoBytes = (data, GarmentImageIntake.fileExtension(for: data))
    }

    /// Reads an already-decoded image. Used by the camera path, which hands
    /// back a `CGImage` rather than file bytes.
    public func read(_ image: CGImage) async {
        photoState = .analysing
        guard image.width * image.height <= imageLimits.maximumPixels else {
            rejectPhoto(reason: GarmentImageError.tooManyPixels(
                pixels: image.width * image.height,
                limit: imageLimits.maximumPixels
            ).userFacingMessage)
            return
        }
        guard min(image.width, image.height) >= imageLimits.minimumEdge else {
            rejectPhoto(reason: GarmentImageError.tooSmall(
                width: image.width,
                height: image.height,
                minimumEdge: imageLimits.minimumEdge
            ).userFacingMessage)
            return
        }
        let result = await analyser.analyze(image)
        photo = image
        photoBytes = GarmentImageIntake.encode(image).map { ($0, "jpg") }
        analysis = result.analysis
        // Proposals are merged, never assigned: anything the user already
        // confirmed on this card survives a second photo.
        attributes = result.analysis.merged(into: attributes)
        photoState = .read
    }

    /// Records that a photo could not be used, in the user's terms. The camera
    /// path has no file bytes to fail on, so it needs a way in here too.
    public func rejectPhoto(reason: String) {
        photo = nil
        analysis = nil
        photoState = .refused(reason)
    }

    /// Drops the photo and everything read from it, leaving what the user typed
    /// untouched. Colours and opacity the user confirmed are kept, because they
    /// are the user's answers, not the photo's.
    public func discardPhoto() {
        photo = nil
        analysis = nil
        photoState = .awaiting
        attributes.colors = attributes.colors.filter(\.isUserConfirmed)
        if let opacity = attributes.opacity, !opacity.isUserConfirmed {
            attributes.opacity = nil
        }
    }

    // MARK: - What the photo is worth

    /// The strongest confidence anything from this photo may carry.
    /// `.unknown` when there is no photo — there is nothing to be sure about.
    public var proposalCeiling: Confidence {
        analysis?.quality.confidenceCeiling ?? .unknown
    }

    /// True when the photo was good enough for Lumii to propose anything at all.
    public var isPhotoUsable: Bool {
        analysis?.quality.isUsable ?? false
    }

    /// What to say about the photo itself, before any claim about the garment.
    /// Empty when there is nothing worth saying.
    public var captureGuidance: [String] {
        analysis?.quality.guidance ?? []
    }

    /// One honest line about how much this photo can be trusted, shown above
    /// the proposals so a weak reading is never presented as a strong one.
    public var qualitySentence: String? {
        guard let quality = analysis?.quality else { return nil }
        let observed = "this photo is \(quality.sharpness.plainDescription) and \(quality.exposure.plainDescription)."
        switch quality.confidenceCeiling {
        case .high: return observed + " lumii can read it well."
        case .medium: return observed + " lumii will keep what it reads to a fair guess."
        case .low: return observed + " lumii will keep what it reads to a rough guess."
        case .unknown, .certain: return observed + " lumii will not guess from it."
        }
    }

    /// Whether the garment was actually separated from its background, and what
    /// that costs. Nil when there is no photo.
    public var segmentationNote: String? {
        analysis?.segmentation.explanation
    }

    /// The name Lumii would suggest, offered but never typed in for the user.
    /// Their words stay theirs; this is a shortcut they can decline.
    public var suggestedName: String? {
        guard let palette = analysis?.palette, isPhotoUsable else { return nil }
        let colour = palette.dominant.name
        let noun = category.captureNoun
        let suggestion = "\(colour) \(noun)"
        guard suggestion.caseInsensitiveCompare(name) != .orderedSame else { return nil }
        return suggestion
    }

    /// Accepting a suggested name is the user choosing it, so it becomes theirs.
    public func useSuggestedName() {
        guard let suggestedName else { return }
        name = suggestedName
    }

    // MARK: - Acting on proposals

    /// The colours read from the photo, dominant first.
    public var proposedColors: [Attributed<GarmentColor>] { attributes.colors }

    /// The user accepting a read colour as their own answer.
    public func acceptColor(at index: Int) {
        guard attributes.colors.indices.contains(index) else { return }
        attributes.colors[index].confirmCurrentValue(at: clock())
    }

    /// The user correcting a read colour. The corrected name is theirs, and the
    /// hex from the photo is kept as the measured value behind it.
    public func confirmColorName(_ newName: String, at index: Int) {
        guard attributes.colors.indices.contains(index) else { return }
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let existing = attributes.colors[index].value
        attributes.colors[index].confirm(
            GarmentColor(name: trimmed, hex: existing.hex, isDominant: existing.isDominant),
            at: clock()
        )
    }

    /// The user saying a read colour is not on this garment at all.
    public func rejectColor(at index: Int) {
        guard attributes.colors.indices.contains(index) else { return }
        attributes.colors.remove(at: index)
    }

    /// The weak sheerness hint, when the photo produced one.
    public var proposedOpacity: Attributed<Opacity>? { attributes.opacity }

    public func acceptOpacity() {
        guard attributes.opacity != nil else { return }
        attributes.opacity?.confirmCurrentValue(at: clock())
    }

    public func confirmOpacity(_ value: Opacity) {
        var attribute = attributes.opacity ?? .unknown(value)
        attribute.confirm(value, at: clock())
        attributes.opacity = attribute
    }

    public func rejectOpacity() {
        guard let opacity = attributes.opacity, !opacity.isUserConfirmed else { return }
        attributes.opacity = nil
    }

    /// Warmth is something only the user can say. Setting it is a statement,
    /// so it is stored as confirmed; clearing it returns it to unknown.
    public func stateWarmth(_ value: Int) {
        statedWarmth = max(0, min(5, value))
    }

    public func clearWarmth() {
        statedWarmth = nil
    }

    /// Every proposal on this card that the user has not answered yet.
    public var unconfirmedProposalCount: Int {
        attributes.colors.filter { !$0.isUserConfirmed }.count
            + ((attributes.opacity.map { !$0.isUserConfirmed } ?? false) ? 1 : 0)
    }

    /// The things a photograph cannot settle, named so the card can say so
    /// rather than leaving a blank the user reads as a bug.
    public var notVisibleInAPhoto: [String] {
        ["fabric", "stretch", "warmth", "weight", "how it fits"]
    }

    // MARK: - Finishing

    /// Builds the piece, or refuses and says why.
    ///
    /// Returns nil after setting `validationMessage` and raising
    /// `isShowingValidation`, so the view has one branch and no duplicated copy.
    public func addPiece() -> ClosetItem? {
        do {
            let item = try validatedItem()
            validationMessage = nil
            return item
        } catch ClosetItemDraftError.missingName {
            fail(with: "give this piece a name first — something you would actually call it, like “black silk cami”.")
            return nil
        } catch {
            fail(with: "lumii could not add that piece. nothing has been lost — try again.")
            return nil
        }
    }

    /// The domain gate, plus the one thing the draft cannot express.
    ///
    /// `ClosetItemDraft.warmth` is not optional, and `ClosetItem` treats a
    /// warmth passed at capture as user-confirmed. That is right when the user
    /// set one and wrong when they did not, so an unstated warmth is stripped
    /// back out rather than stored as a confirmation the user never made.
    func validatedItem(id: UUID = UUID()) throws -> ClosetItem {
        let addedAt = clock()
        let draft = ClosetItemDraft(
            name: name,
            category: category,
            availability: availability,
            warmth: statedWarmth ?? 0,
            originalNote: note,
            proposedAttributes: attributes,
            images: fileThePhotograph()
        )
        let item = try draft.validatedItem(id: id, addedAt: addedAt)
        guard statedWarmth == nil else { return item }

        var attributesWithoutWarmth = item.attributes
        attributesWithoutWarmth.warmth = nil
        return ClosetItem(
            id: item.id,
            name: item.name,
            category: item.category,
            roles: item.roles,
            availability: item.availability,
            warmth: nil,
            originalNote: item.originalNote,
            attributes: attributesWithoutWarmth,
            condition: item.condition,
            location: item.location,
            images: item.images,
            addedAt: addedAt
        )
    }

    /// Files the photograph, if there is one and somewhere to put it.
    ///
    /// Returns an empty array on every failure. That is the whole contract:
    /// a photograph is something a piece may have, so nothing here is allowed
    /// to turn a full disk or a revoked container into a refusal to add a
    /// garment. The person keeps the piece; they lose only the picture.
    private func fileThePhotograph() -> [LocalImageReference] {
        guard let media, let photoBytes else { return [] }
        guard let reference = try? media.write(
            photoBytes.data,
            fileExtension: photoBytes.fileExtension,
            kind: .front,
            capturedAt: clock()
        ) else { return [] }
        return [reference]
    }

    private func fail(with message: String) {
        validationMessage = message
        isShowingValidation = true
    }
}

// MARK: - Wording

extension ClosetCategory {
    /// The word a person would use for this shelf inside a garment name, so a
    /// suggestion reads as "navy top", not "navy Top".
    var captureNoun: String {
        switch self {
        case .foundation: "foundation piece"
        case .top: "top"
        case .bottom: "bottom"
        case .dress: "dress"
        case .layer: "layer"
        case .outerwear: "coat"
        case .shoes: "shoes"
        case .accessory: "accessory"
        case .practical: "extra"
        }
    }
}
