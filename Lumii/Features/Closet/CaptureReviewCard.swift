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
                    Text("the photo")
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
                                        .lumiiSymbol(.eyebrow)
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
            Text("lumii did not read a colour from this one.")
                .lumiiFont(.headline)
                .foregroundStyle(theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text("rather than guess, it is leaving this blank. another photo in better light will give a much better answer — or just name the piece yourself and carry on.")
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
                label: "colour",
                claim: "not read from this photo",
                confidence: .unknown,
                source: .nothingYet(needs: "a photo with more of the garment in frame")
            )
        } else {
            VStack(alignment: .leading, spacing: LumiiSpace.sm) {
                sectionHeading("colour", detail: "tap to accept, or correct it in your own words.")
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
                sectionHeading("see-through", detail: "a weak hint from the cut-out. hold it up to the light to be sure.")
                PaperSurface(elevation: .resting) {
                    VStack(alignment: .leading, spacing: LumiiSpace.sm) {
                        UncertaintyLabel(
                            claim: "looks \(opacity.value.plainDescription)",
                            confidence: opacity.reviewConfidence,
                            source: opacity.reviewSource(needs: "holding it up to the light")
                        )
                        if !opacity.isUserConfirmed {
                            HStack(spacing: LumiiSpace.xs) {
                                LumiiChip("that's right", symbolName: "checkmark", tone: .accent) {
                                    model.acceptOpacity()
                                }
                                LumiiChip("not really", symbolName: "xmark", tone: .neutral) {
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
                sectionHeading("surface", detail: nil)
                UncertaintyLabel(
                    claim: reading.surface == .undetermined
                        ? "solid or patterned is not clear from this photo"
                        : "reads as \(reading.surface.displayName)",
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
                Text("not visible in a photo")
                    .lumiiFont(.eyebrow)
                    .foregroundStyle(theme.textTertiary)
                Text("lumii will not guess at these from a picture — a linen shirt and a viscose shirt of the same colour are the same pixels. tell it when you want to; leaving them unknown is fine.")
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
                        label: isDominant ? "reads first" : "also here",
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
                            .lumiiSymbol(.eyebrow)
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
            LumiiChip("that's it", symbolName: "checkmark", tone: .accent, action: onAccept)
                .accessibilityLabel("accept \(colour.name) as the colour")
            LumiiChip("call it something else", symbolName: "pencil", tone: .neutral) {
                draftName = colour.name
                isRenaming = true
                isNameFocused = true
            }
            LumiiChip("not on this", symbolName: "xmark", tone: .neutral, action: onReject)
                .accessibilityLabel("remove \(colour.name)")
        }
    }

    private var renameField: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.xs) {
            TextField("what do you call this colour?", text: $draftName)
                .lumiiFont(.body)
                .textInputAutocapitalization(.never)
                .focused($isNameFocused)
                .padding(LumiiSpace.sm)
                .frame(minHeight: LumiiSpace.minimumTouchTarget)
                .background {
                    RoundedRectangle(cornerRadius: LumiiRadius.sm, style: .continuous)
                        .fill(theme.sunken)
                }
                .accessibilityLabel("colour name")

            HStack(spacing: LumiiSpace.xs) {
                LumiiChip("save", symbolName: "checkmark", tone: .accent) {
                    onRename(draftName)
                    isRenaming = false
                }
                LumiiChip("leave it", tone: .neutral) {
                    isRenaming = false
                }
            }
        }
    }
}
