import SwiftUI

/// What Lumii read from one garment photograph, presented as proposals.
///
/// The order on screen is the order of trust, and it is deliberate:
///
/// 1. **How good the photo is**, first, so a weak reading is framed as weak
///    before the user has seen a single claim.
/// 2. **What was read**, each item marked with its confidence and its source
///    through `UncertaintyLabel`, each one editable, each one requiring an
///    explicit tap to become the user's own answer.
/// 3. **What a photograph cannot show**, named out loud, so an empty field
///    reads as honesty rather than as a bug.
struct CaptureReviewCard: View {
    @Environment(\.lumiiTheme) private var theme

    @Bindable var model: GarmentCaptureModel

    var body: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.lg) {
            qualityPanel

            if model.isPhotoUsable {
                colorSection
                opacitySection
                surfaceSection
            } else {
                unusableNotice
            }

            notVisiblePanel
        }
    }

    // MARK: Quality first

    @ViewBuilder
    private var qualityPanel: some View {
        if let sentence = model.qualitySentence {
            PaperSurface(elevation: .flat, fill: .sunken) {
                VStack(alignment: .leading, spacing: LumiiSpace.xs) {
                    Text("THE PHOTO")
                        .lumiiFont(.eyebrow)
                        .foregroundStyle(theme.textTertiary)

                    Text(sentence)
                        .lumiiFont(.callout)
                        .foregroundStyle(theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)

                    if !model.captureGuidance.isEmpty {
                        VStack(alignment: .leading, spacing: LumiiSpace.xxs) {
                            ForEach(model.captureGuidance, id: \.self) { line in
                                Label {
                                    Text(line)
                                        .lumiiFont(.caption)
                                        .foregroundStyle(theme.textSecondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                } icon: {
                                    Image(systemName: "arrow.turn.down.right")
                                        .font(.caption2)
                                        .foregroundStyle(theme.caution)
                                }
                            }
                        }
                        .padding(.top, LumiiSpace.hair)
                    }

                    if let segmentationNote = model.segmentationNote {
                        Text(segmentationNote)
                            .lumiiFont(.caption)
                            .foregroundStyle(theme.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    private var unusableNotice: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.xs) {
            Text("Lumii did not read a colour from this one.")
                .lumiiFont(.headline)
                .foregroundStyle(theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text("Rather than guess, it is leaving this blank. Another photo in better light will give a much better answer — or just name the piece yourself and carry on.")
                .lumiiFont(.callout)
                .foregroundStyle(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Colour

    @ViewBuilder
    private var colorSection: some View {
        if model.proposedColors.isEmpty {
            UncertaintyLabel(
                label: "Colour",
                claim: "Not read from this photo",
                confidence: .unknown,
                source: .nothingYet(needs: "a photo with more of the garment in frame")
            )
        } else {
            VStack(alignment: .leading, spacing: LumiiSpace.sm) {
                sectionHeading("COLOUR", detail: "Tap to accept, or correct it in your own words.")
                ForEach(Array(model.proposedColors.enumerated()), id: \.offset) { index, attribute in
                    ProposedColorRow(
                        attribute: attribute,
                        isDominant: index == 0,
                        onAccept: { model.acceptColor(at: index) },
                        onRename: { model.confirmColorName($0, at: index) },
                        onReject: { model.rejectColor(at: index) }
                    )
                }
            }
        }
    }

    // MARK: Opacity

    @ViewBuilder
    private var opacitySection: some View {
        if let opacity = model.proposedOpacity {
            VStack(alignment: .leading, spacing: LumiiSpace.sm) {
                sectionHeading("SEE-THROUGH", detail: "A weak hint from the cut-out. Hold it up to the light to be sure.")
                PaperSurface(elevation: .resting) {
                    VStack(alignment: .leading, spacing: LumiiSpace.sm) {
                        UncertaintyLabel(
                            claim: "Looks \(opacity.value.plainDescription)",
                            confidence: opacity.reviewConfidence,
                            source: opacity.reviewSource(needs: "holding it up to the light")
                        )
                        if !opacity.isUserConfirmed {
                            HStack(spacing: LumiiSpace.xs) {
                                LumiiChip("That's right", symbolName: "checkmark", tone: .accent) {
                                    model.acceptOpacity()
                                }
                                LumiiChip("Not really", symbolName: "xmark", tone: .neutral) {
                                    model.rejectOpacity()
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: Surface

    @ViewBuilder
    private var surfaceSection: some View {
        if let analysis = model.analysis {
            let reading = analysis.surface
            VStack(alignment: .leading, spacing: LumiiSpace.xs) {
                sectionHeading("SURFACE", detail: nil)
                UncertaintyLabel(
                    claim: reading.surface == .undetermined
                        ? "Solid or patterned is not clear from this photo"
                        : "Reads as \(reading.surface.displayName)",
                    confidence: ClosetPresentation.confidence(reading.confidence, isUserConfirmed: false),
                    source: reading.confidence == .unknown
                        ? .nothingYet(needs: "a flatter, more even photo of the whole piece")
                        : .photoAnalysis
                )
                Text(reading.explanation)
                    .lumiiFont(.caption)
                    .foregroundStyle(theme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: What a photo cannot show

    private var notVisiblePanel: some View {
        PaperSurface(elevation: .flat, fill: .sunken) {
            VStack(alignment: .leading, spacing: LumiiSpace.xs) {
                Text("NOT VISIBLE IN A PHOTO")
                    .lumiiFont(.eyebrow)
                    .foregroundStyle(theme.textTertiary)
                Text("Lumii will not guess at these from a picture — a linen shirt and a viscose shirt of the same colour are the same pixels. Tell it when you want to; leaving them unknown is fine.")
                    .lumiiFont(.caption)
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                LumiiFlowLayout {
                    ForEach(model.notVisibleInAPhoto, id: \.self) { field in
                        LumiiChip(field, tone: .unknown)
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Bits

    private func sectionHeading(_ title: String, detail: String?) -> some View {
        VStack(alignment: .leading, spacing: LumiiSpace.hair) {
            Text(title)
                .lumiiFont(.eyebrow)
                .foregroundStyle(theme.textTertiary)
            if let detail {
                Text(detail)
                    .lumiiFont(.caption)
                    .foregroundStyle(theme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - One proposed colour

/// A colour Lumii read, with the three answers a person can give: yes, no, or
/// "it is actually called this".
///
/// Accepting is a tap on a control the user has to find and press. Nothing here
/// confirms on appearance, on scroll, or on dismissal.
private struct ProposedColorRow: View {
    @Environment(\.lumiiTheme) private var theme

    let attribute: Attributed<GarmentColor>
    let isDominant: Bool
    let onAccept: () -> Void
    let onRename: (String) -> Void
    let onReject: () -> Void

    @State private var isRenaming = false
    @State private var draftName = ""
    @FocusState private var isNameFocused: Bool

    private var colour: GarmentColor { attribute.value }

    var body: some View {
        PaperSurface(elevation: .resting) {
            VStack(alignment: .leading, spacing: LumiiSpace.sm) {
                HStack(alignment: .top, spacing: LumiiSpace.sm) {
                    swatch
                    UncertaintyLabel(
                        label: isDominant ? "Reads first" : "Also here",
                        claim: colour.name,
                        confidence: attribute.reviewConfidence,
                        source: attribute.reviewSource(needs: "a clearer photo of the whole piece")
                    )
                }

                if isRenaming {
                    renameField
                } else if attribute.isUserConfirmed {
                    Label("Yours now", systemImage: "checkmark.seal.fill")
                        .lumiiFont(.caption)
                        .foregroundStyle(theme.success)
                } else {
                    actions
                }
            }
        }
    }

    private var swatch: some View {
        Group {
            if let swatch = colour.swatchColor {
                RoundedRectangle(cornerRadius: LumiiRadius.xs, style: .continuous)
                    .fill(swatch)
            } else {
                RoundedRectangle(cornerRadius: LumiiRadius.xs, style: .continuous)
                    .fill(theme.sunken)
                    .overlay {
                        Image(systemName: "questionmark")
                            .font(.caption2)
                            .foregroundStyle(theme.unknown)
                    }
            }
        }
        .frame(width: 40, height: 52)
        .overlay {
            RoundedRectangle(cornerRadius: LumiiRadius.xs, style: .continuous)
                .strokeBorder(theme.paperEdge, lineWidth: 1)
        }
        .accessibilityHidden(true)
    }

    private var actions: some View {
        HStack(spacing: LumiiSpace.xs) {
            LumiiChip("That's it", symbolName: "checkmark", tone: .accent, action: onAccept)
                .accessibilityLabel("Accept \(colour.name) as the colour")
            LumiiChip("Call it something else", symbolName: "pencil", tone: .neutral) {
                draftName = colour.name
                isRenaming = true
                isNameFocused = true
            }
            LumiiChip("Not on this", symbolName: "xmark", tone: .neutral, action: onReject)
                .accessibilityLabel("Remove \(colour.name)")
        }
    }

    private var renameField: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.xs) {
            TextField("What do you call this colour?", text: $draftName)
                .lumiiFont(.body)
                .textInputAutocapitalization(.never)
                .focused($isNameFocused)
                .padding(LumiiSpace.sm)
                .frame(minHeight: LumiiSpace.minimumTouchTarget)
                .background {
                    RoundedRectangle(cornerRadius: LumiiRadius.sm, style: .continuous)
                        .fill(theme.sunken)
                }
                .accessibilityLabel("Colour name")

            HStack(spacing: LumiiSpace.xs) {
                LumiiChip("Save", symbolName: "checkmark", tone: .accent) {
                    onRename(draftName)
                    isRenaming = false
                }
                LumiiChip("Leave it", tone: .neutral) {
                    isRenaming = false
                }
            }
        }
    }
}
