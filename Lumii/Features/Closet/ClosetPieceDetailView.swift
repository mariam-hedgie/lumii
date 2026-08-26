import SwiftUI

/// One piece, opened.
///
/// Editing here is ordinary: change the name, say where it is in the laundry
/// cycle, say how warm it is. What is not ordinary — and is the reason this
/// screen exists rather than a plain form — is that every derived attribute is
/// shown with where it came from, and turning one into a fact takes a
/// deliberate tap. Nothing on this screen promotes a guess on its own.
///
/// Removal is a destructive action, so it lives behind the overflow menu and
/// asks first. It is never placed beside "Save".
struct ClosetPieceDetailView: View {
    @Environment(\.lumiiTheme) private var theme
    @Environment(\.dismiss) private var dismiss

    let isSample: Bool
    let onSave: (ClosetItem) -> Void
    let onRemove: (UUID) -> Void

    @State private var draft: ClosetItem
    @State private var noteText: String
    @State private var isConfirmingRemoval = false
    @State private var validationMessage: String?
    @State private var isShowingValidation = false

    init(
        piece: ClosetItem,
        isSample: Bool,
        onSave: @escaping (ClosetItem) -> Void,
        onRemove: @escaping (UUID) -> Void
    ) {
        self.isSample = isSample
        self.onSave = onSave
        self.onRemove = onRemove
        _draft = State(initialValue: piece)
        _noteText = State(initialValue: piece.originalNote)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: LumiiSpace.xl) {
                    if isSample { sampleNotice }
                    nameField
                    availabilityPicker
                    memoryPanel
                    warmthPanel
                    colourPanel
                    notePanel
                    unknownsPanel
                }
                .padding(.horizontal, LumiiSpace.screenMargin)
                .padding(.top, LumiiSpace.md)
                .padding(.bottom, LumiiSpace.xl)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(theme.ground)
            .navigationTitle(draft.name.isEmpty ? "This piece" : draft.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button("Remove from closet", systemImage: "trash", role: .destructive) {
                            isConfirmingRemoval = true
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .accessibilityLabel("More actions for this piece")
                    }
                }
            }
            .safeAreaInset(edge: .bottom) { saveBar }
            .alert("Can’t save this yet", isPresented: $isShowingValidation) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(validationMessage ?? "")
            }
            .confirmationDialog(
                "Remove “\(draft.name)” from your closet?",
                isPresented: $isConfirmingRemoval,
                titleVisibility: .visible
            ) {
                Button("Remove", role: .destructive) {
                    onRemove(draft.id)
                    dismiss()
                }
                Button("Keep it", role: .cancel) {}
            } message: {
                Text("Lumii will stop suggesting it. Anything you wrote about it goes too.")
            }
        }
    }

    // MARK: Sample

    private var sampleNotice: some View {
        PaperSurface(elevation: .flat, fill: .sunken) {
            VStack(alignment: .leading, spacing: LumiiSpace.xxs) {
                Text("A SAMPLE PIECE")
                    .lumiiFont(.eyebrow)
                    .foregroundStyle(theme.textTertiary)
                Text("This is one of the fictional pieces Lumii ships with, not something you own. Editing it changes the sample, not your wardrobe.")
                    .lumiiFont(.caption)
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Name

    private var nameField: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.xs) {
            Text("WHAT YOU CALL IT")
                .lumiiFont(.eyebrow)
                .foregroundStyle(theme.textTertiary)
            TextField("Name", text: $draft.name)
                .lumiiFont(.body)
                .foregroundStyle(theme.textPrimary)
                .padding(LumiiSpace.sm)
                .frame(minHeight: LumiiSpace.minimumTouchTarget)
                .background {
                    RoundedRectangle(cornerRadius: LumiiRadius.sm, style: .continuous)
                        .fill(theme.sunken)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: LumiiRadius.sm, style: .continuous)
                        .strokeBorder(theme.separator, lineWidth: 1)
                }
                .accessibilityLabel("Piece name")
        }
    }

    // MARK: Availability

    private var availabilityPicker: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.xs) {
            Text("RIGHT NOW IT IS")
                .lumiiFont(.eyebrow)
                .foregroundStyle(theme.textTertiary)

            LumiiFlowLayout {
                ForEach(Availability.captureChoices, id: \.self) { option in
                    LumiiChip(
                        option.displayName,
                        tone: .neutral,
                        isSelected: draft.availability == option
                    ) {
                        draft.availability = option
                    }
                }
            }

            if let reason = draft.unavailabilityExplanation {
                Text("Lumii will skip this today because \(reason).")
                    .lumiiFont(.caption)
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Lumii can use this today.")
                    .lumiiFont(.caption)
                    .foregroundStyle(theme.success)
            }
        }
    }

    // MARK: Warmth

    private var memoryPanel: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.sm) {
            Text("WARDROBE MEMORY")
                .lumiiFont(.eyebrow)
                .foregroundStyle(theme.textTertiary)

            LumiiChip(draft.isFavourite ? "favourite" : "add to favourites", symbolName: draft.isFavourite ? "heart.fill" : "heart") {
                draft.isFavourite.toggle()
            }

            Text(draft.wearCount == 0 ? "No wears recorded yet." : "Worn \(draft.wearCount) time\(draft.wearCount == 1 ? "" : "s").")
                .lumiiFont(.caption)
                .foregroundStyle(theme.textSecondary)

            Text("SEASONS YOU CONFIRM")
                .lumiiFont(.eyebrow)
                .foregroundStyle(theme.textTertiary)
            LumiiFlowLayout {
                ForEach(ConfirmedSeason.allCases, id: \.self) { season in
                    LumiiChip(season.displayName.lowercased(), tone: .neutral, isSelected: draft.confirmedSeasons.contains(season)) {
                        if draft.confirmedSeasons.contains(season) {
                            draft.confirmedSeasons.remove(season)
                        } else {
                            draft.confirmedSeasons.insert(season)
                        }
                    }
                }
            }
            Text(draft.confirmedSeasons.isEmpty ? "No season is assumed." : "Only these user-confirmed seasons are used in browsing.")
                .lumiiFont(.caption)
                .foregroundStyle(theme.textSecondary)
        }
    }

    private var warmthPanel: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.xs) {
            Text("WARMTH")
                .lumiiFont(.eyebrow)
                .foregroundStyle(theme.textTertiary)

            if let warmth = draft.attributes.warmth {
                UncertaintyLabel(
                    claim: warmth.value.plainDescription.closetSentenceCased,
                    confidence: warmth.reviewConfidence,
                    source: warmth.reviewSource(needs: "you telling Lumii — a photo cannot show it"),
                    layout: .inline
                )
            } else {
                UncertaintyLabel(
                    claim: "Not known yet",
                    confidence: .unknown,
                    source: .nothingYet(needs: "you telling Lumii — a photo cannot show it"),
                    layout: .inline
                )
            }

            Stepper(
                value: Binding(
                    get: { draft.attributes.warmth?.value.rawValue ?? 0 },
                    set: { newValue in
                        var attribute = draft.attributes.warmth ?? .unknown(WarmthLevel(clamping: newValue))
                        attribute.confirm(WarmthLevel(clamping: newValue))
                        draft.attributes.warmth = attribute
                    }
                ),
                in: 0...5
            ) {
                Text("Set how warm it is")
                    .lumiiFont(.callout)
                    .foregroundStyle(theme.textPrimary)
            }
            .frame(minHeight: LumiiSpace.minimumTouchTarget)
            .accessibilityLabel("Warmth")
        }
    }

    // MARK: Colour

    @ViewBuilder
    private var colourPanel: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.sm) {
            Text("COLOUR")
                .lumiiFont(.eyebrow)
                .foregroundStyle(theme.textTertiary)

            if draft.attributes.colors.isEmpty {
                UncertaintyLabel(
                    claim: "Not known yet",
                    confidence: .unknown,
                    source: .nothingYet(needs: "a photo of this piece, or you naming the colour"),
                    layout: .inline
                )
            } else {
                ForEach(Array(draft.attributes.colors.enumerated()), id: \.offset) { index, attribute in
                    PaperSurface(elevation: .resting) {
                        VStack(alignment: .leading, spacing: LumiiSpace.xs) {
                            HStack(alignment: .top, spacing: LumiiSpace.sm) {
                                swatch(for: attribute.value)
                                UncertaintyLabel(
                                    claim: attribute.value.name,
                                    confidence: attribute.reviewConfidence,
                                    source: attribute.reviewSource(needs: "a clearer photo, or you naming it")
                                )
                            }

                            if let pending = attribute.pendingProposal {
                                pendingRow(pending, index: index)
                            } else if !attribute.isUserConfirmed {
                                LumiiChip("Yes, that's the colour", symbolName: "checkmark", tone: .accent) {
                                    draft.attributes.colors[index].confirmCurrentValue()
                                }
                                .accessibilityLabel("Confirm \(attribute.value.name) as the colour")
                            }
                        }
                    }
                }
            }
        }
    }

    private func pendingRow(_ proposal: AttributeProposal<GarmentColor>, index: Int) -> some View {
        VStack(alignment: .leading, spacing: LumiiSpace.xs) {
            Text("A later photo suggested “\(proposal.value.name)” instead. Your answer is untouched until you say so.")
                .lumiiFont(.caption)
                .foregroundStyle(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: LumiiSpace.xs) {
                LumiiChip("Use “\(proposal.value.name)”", tone: .accent) {
                    draft.attributes.colors[index].acceptPendingProposal()
                }
                LumiiChip("Keep mine", tone: .neutral) {
                    draft.attributes.colors[index].rejectPendingProposal()
                }
            }
        }
    }

    private func swatch(for colour: GarmentColor) -> some View {
        RoundedRectangle(cornerRadius: LumiiRadius.xs, style: .continuous)
            .fill(colour.swatchColor ?? theme.sunken)
            .frame(width: 40, height: 52)
            .overlay {
                RoundedRectangle(cornerRadius: LumiiRadius.xs, style: .continuous)
                    .strokeBorder(theme.paperEdge, lineWidth: 1)
            }
            .accessibilityHidden(true)
    }

    // MARK: Note

    private var notePanel: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.xs) {
            Text("YOUR NOTE")
                .lumiiFont(.eyebrow)
                .foregroundStyle(theme.textTertiary)

            TextField("Anything real about this piece?", text: $noteText, axis: .vertical)
                .lumiiFont(.body)
                .foregroundStyle(theme.textPrimary)
                .lineLimit(3...6)
                .padding(LumiiSpace.sm)
                .background {
                    RoundedRectangle(cornerRadius: LumiiRadius.sm, style: .continuous)
                        .fill(theme.sunken)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: LumiiRadius.sm, style: .continuous)
                        .strokeBorder(theme.separator, lineWidth: 1)
                }
                .accessibilityLabel("Your note")

            Text("Only you can change this. Nothing Lumii reads from a photo is ever written into it.")
                .lumiiFont(.caption)
                .foregroundStyle(theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Unknowns

    private var unknownsPanel: some View {
        PaperSurface(elevation: .flat, fill: .sunken) {
            VStack(alignment: .leading, spacing: LumiiSpace.xs) {
                Text("STILL UNKNOWN")
                    .lumiiFont(.eyebrow)
                    .foregroundStyle(theme.textTertiary)
                if draft.attributes.attributesAwaitingConfirmation.isEmpty {
                    Text("Everything Lumii holds about this piece came from you.")
                        .lumiiFont(.caption)
                        .foregroundStyle(theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("Lumii has a reading for these but you have not confirmed them. It will keep treating them as guesses.")
                        .lumiiFont(.caption)
                        .foregroundStyle(theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    LumiiFlowLayout {
                        ForEach(draft.attributes.attributesAwaitingConfirmation, id: \.self) { field in
                            LumiiChip(field.closetSentenceCased, tone: .unknown)
                        }
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Save

    private var saveBar: some View {
        Button("Save changes") { save() }
            .buttonStyle(.lumiiPrimary)
            .padding(.horizontal, LumiiSpace.screenMargin)
            .padding(.vertical, LumiiSpace.sm)
            .background(.bar)
    }

    private func save() {
        let trimmedName = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            validationMessage = "A piece needs a name you would actually use, so Lumii can talk about it."
            isShowingValidation = true
            return
        }

        var updated = draft
        updated.name = trimmedName
        if noteText != draft.originalNote {
            // The user rewriting their own words. `UserWording.originalText` is
            // a `let`, so a new note is a new wording rather than an edit of
            // the old one — which is exactly the guarantee: nothing but the
            // person who wrote it can replace it.
            updated.note = UserWording(noteText)
        }
        onSave(updated)
        dismiss()
    }
}
