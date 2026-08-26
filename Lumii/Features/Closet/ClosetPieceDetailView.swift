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
    /// Wardrobe memory writes through immediately — see `memoryPanel`.
    let onToggleFavourite: (UUID) -> Void
    let onSetConfirmedSeasons: (Set<ConfirmedSeason>, UUID) -> Void

    @State private var draft: ClosetItem
    @State private var noteText: String
    @State private var isConfirmingRemoval = false
    @State private var validationMessage: String?
    @State private var isShowingValidation = false

    init(
        piece: ClosetItem,
        isSample: Bool,
        onSave: @escaping (ClosetItem) -> Void,
        onRemove: @escaping (UUID) -> Void,
        onToggleFavourite: @escaping (UUID) -> Void,
        onSetConfirmedSeasons: @escaping (Set<ConfirmedSeason>, UUID) -> Void
    ) {
        self.isSample = isSample
        self.onSave = onSave
        self.onRemove = onRemove
        self.onToggleFavourite = onToggleFavourite
        self.onSetConfirmedSeasons = onSetConfirmedSeasons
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
            .navigationTitle(draft.name.isEmpty ? "this piece" : draft.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("close") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button("Remove from closet", systemImage: "trash", role: .destructive) {
                            isConfirmingRemoval = true
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .accessibilityLabel("more actions for this piece")
                    }
                }
            }
            .safeAreaInset(edge: .bottom) { saveBar }
            .alert("can’t save this yet", isPresented: $isShowingValidation) {
                Button("ok", role: .cancel) {}
            } message: {
                Text(validationMessage ?? "")
            }
            .confirmationDialog(
                "remove “\(draft.name)” from your closet?",
                isPresented: $isConfirmingRemoval,
                titleVisibility: .visible
            ) {
                Button("remove", role: .destructive) {
                    onRemove(draft.id)
                    dismiss()
                }
                Button("keep it", role: .cancel) {}
            } message: {
                Text("lumii will stop suggesting it. anything you wrote about it goes too.")
            }
        }
    }

    // MARK: Sample

    private var sampleNotice: some View {
        PaperSurface(elevation: .flat, fill: .sunken) {
            VStack(alignment: .leading, spacing: LumiiSpace.xxs) {
                Text("a sample piece")
                    .lumiiFont(.eyebrow)
                    .foregroundStyle(theme.textTertiary)
                Text("this is one of the fictional pieces lumii ships with, not something you own. editing it changes the sample, not your wardrobe.")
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
            Text("what you call it")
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
                .accessibilityLabel("piece name")
        }
    }

    // MARK: Availability

    private var availabilityPicker: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.xs) {
            Text("right now it is")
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
                Text("lumii will skip this today because \(reason).")
                    .lumiiFont(.caption)
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("lumii can use this today.")
                    .lumiiFont(.caption)
                    .foregroundStyle(theme.success)
            }
        }
    }

    // MARK: Warmth

    /// Favourite and confirmed seasons commit the moment they are tapped.
    ///
    /// The rest of this screen is a draft the person edits and then saves,
    /// because a half-typed name is not an answer. A tapped heart *is* the whole
    /// answer, and it changes appearance immediately — so leaving it in the
    /// draft meant the chip said "favourite" while Close threw the tap away.
    /// A control that shows a state it did not save is lying about their data.
    private var memoryPanel: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.sm) {
            Text("wardrobe memory")
                .lumiiFont(.eyebrow)
                .foregroundStyle(theme.textTertiary)

            LumiiChip(draft.isFavourite ? "favourite" : "add to favourites", symbolName: draft.isFavourite ? "heart.fill" : "heart") {
                draft.isFavourite.toggle()
                onToggleFavourite(draft.id)
            }
            .accessibilityLabel(draft.isFavourite ? "remove from favourites" : "add to favourites")

            Text(draft.wearCount == 0 ? "no wears recorded yet." : "worn \(draft.wearCount) time\(draft.wearCount == 1 ? "" : "s").")
                .lumiiFont(.caption)
                .foregroundStyle(theme.textSecondary)

            Text("seasons you confirm")
                .lumiiFont(.eyebrow)
                .foregroundStyle(theme.textTertiary)
            LumiiFlowLayout {
                ForEach(ConfirmedSeason.allCases, id: \.self) { season in
                    LumiiChip(season.displayName, tone: .neutral, isSelected: draft.confirmedSeasons.contains(season)) {
                        if draft.confirmedSeasons.contains(season) {
                            draft.confirmedSeasons.remove(season)
                        } else {
                            draft.confirmedSeasons.insert(season)
                        }
                        onSetConfirmedSeasons(draft.confirmedSeasons, draft.id)
                    }
                }
            }
            Text(draft.confirmedSeasons.isEmpty ? "no season is assumed." : "only the seasons you confirmed here are used when you browse.")
                .lumiiFont(.caption)
                .foregroundStyle(theme.textSecondary)
        }
    }

    private var warmthPanel: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.xs) {
            Text("warmth")
                .lumiiFont(.eyebrow)
                .foregroundStyle(theme.textTertiary)

            if let warmth = draft.attributes.warmth {
                UncertaintyLabel(
                    claim: warmth.value.plainDescription.closetSentenceCased,
                    confidence: warmth.reviewConfidence,
                    source: warmth.reviewSource(needs: "you telling lumii — a photo cannot show it"),
                    layout: .inline
                )
            } else {
                UncertaintyLabel(
                    claim: "not known yet",
                    confidence: .unknown,
                    source: .nothingYet(needs: "you telling lumii — a photo cannot show it"),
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
                Text("set how warm it is")
                    .lumiiFont(.callout)
                    .foregroundStyle(theme.textPrimary)
            }
            .frame(minHeight: LumiiSpace.minimumTouchTarget)
            .accessibilityLabel("warmth")
        }
    }

    // MARK: Colour

    @ViewBuilder
    private var colourPanel: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.sm) {
            Text("colour")
                .lumiiFont(.eyebrow)
                .foregroundStyle(theme.textTertiary)

            if draft.attributes.colors.isEmpty {
                UncertaintyLabel(
                    claim: "not known yet",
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
                                LumiiChip("yes, that's the colour", symbolName: "checkmark", tone: .accent) {
                                    draft.attributes.colors[index].confirmCurrentValue()
                                }
                                .accessibilityLabel("confirm \(attribute.value.name) as the colour")
                            }
                        }
                    }
                }
            }
        }
    }

    private func pendingRow(_ proposal: AttributeProposal<GarmentColor>, index: Int) -> some View {
        VStack(alignment: .leading, spacing: LumiiSpace.xs) {
            Text("a later photo suggested “\(proposal.value.name)” instead. your answer is untouched until you say so.")
                .lumiiFont(.caption)
                .foregroundStyle(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: LumiiSpace.xs) {
                LumiiChip("use “\(proposal.value.name)”", tone: .accent) {
                    draft.attributes.colors[index].acceptPendingProposal()
                }
                LumiiChip("keep mine", tone: .neutral) {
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
            Text("your note")
                .lumiiFont(.eyebrow)
                .foregroundStyle(theme.textTertiary)

            TextField("anything real about this piece?", text: $noteText, axis: .vertical)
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
                .accessibilityLabel("your note")

            Text("only you can change this. nothing lumii reads from a photo is ever written into it.")
                .lumiiFont(.caption)
                .foregroundStyle(theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Unknowns

    private var unknownsPanel: some View {
        PaperSurface(elevation: .flat, fill: .sunken) {
            VStack(alignment: .leading, spacing: LumiiSpace.xs) {
                Text("still unknown")
                    .lumiiFont(.eyebrow)
                    .foregroundStyle(theme.textTertiary)
                if draft.attributes.attributesAwaitingConfirmation.isEmpty {
                    Text("everything lumii holds about this piece came from you.")
                        .lumiiFont(.caption)
                        .foregroundStyle(theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("lumii has a reading for these but you have not confirmed them. it will keep treating them as guesses.")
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
        Button("save changes") { save() }
            .buttonStyle(.lumiiPrimary)
            .padding(.horizontal, LumiiSpace.screenMargin)
            .padding(.vertical, LumiiSpace.sm)
            .background(.bar)
    }

    private func save() {
        let trimmedName = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            validationMessage = "a piece needs a name you would actually use, so lumii can talk about it."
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
