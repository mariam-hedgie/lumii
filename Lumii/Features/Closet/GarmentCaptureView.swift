import PhotosUI
import SwiftUI

/// One contained capture: a single piece, tied to a request, with the photo
/// review card underneath it.
///
/// This is not an inventory form. The mission at the top says which one piece
/// Lumii is asking for and why; everything below it is optional except the
/// name. A user in a hurry can type four words and be finished (the time
/// promise); a user with a minute can photograph it and answer the proposals.
struct GarmentCaptureView: View {
    @Environment(\.lumiiTheme) private var theme
    @Environment(\.dismiss) private var dismiss

    /// Handed the finished piece. The closet is written by whoever owns it,
    /// not by this sheet.
    let onAdd: (ClosetItem) -> Void

    @State private var model: GarmentCaptureModel
    @State private var libraryItem: PhotosPickerItem?
    @State private var isShowingCamera = false
    @FocusState private var isNameFocused: Bool

    init(mission: CaptureMission = .openEnded, onAdd: @escaping (ClosetItem) -> Void) {
        self.onAdd = onAdd
        _model = State(initialValue: GarmentCaptureModel(mission: mission))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: LumiiSpace.xl) {
                    missionHeader
                    photoSection
                    pieceSection
                    noteSection
                }
                .padding(.horizontal, LumiiSpace.screenMargin)
                .padding(.top, LumiiSpace.md)
                .padding(.bottom, LumiiSpace.xl)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(theme.ground)
            .navigationTitle("add to closet")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("cancel") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) { addBar }
            .alert("can’t add this yet", isPresented: $model.isShowingValidation) {
                Button("ok", role: .cancel) {}
            } message: {
                Text(model.validationMessage ?? "")
            }
            .sheet(isPresented: $isShowingCamera) {
                GarmentCameraPicker(
                    onCapture: { image in
                        isShowingCamera = false
                        Task { await model.read(image) }
                    },
                    onCancel: { isShowingCamera = false }
                )
                .ignoresSafeArea()
            }
            .onChange(of: libraryItem) { _, item in
                guard let item else { return }
                Task { await loadFromLibrary(item) }
            }
        }
    }

    // MARK: The mission

    private var missionHeader: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.sm) {
            Text(model.mission.headline)
                .lumiiFont(.title)
                .foregroundStyle(theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            if let reason = model.mission.reason {
                Text(reason)
                    .lumiiFont(.callout)
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text(model.mission.scopeNote)
                .lumiiFont(.caption)
                .foregroundStyle(theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: The photo

    @ViewBuilder
    private var photoSection: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.md) {
            switch model.photoState {
            case .awaiting:
                emptyPhotoWell
            case .analysing:
                analysingWell
            case .read:
                photoPreview
                CaptureReviewCard(model: model)
            case .refused(let message):
                refusedWell(message)
            }
        }
    }

    private var emptyPhotoWell: some View {
        PaperSurface(elevation: .flat, fill: .sunken, padding: LumiiSpace.lg) {
            VStack(alignment: .leading, spacing: LumiiSpace.md) {
                Text("a photo is optional")
                    .lumiiFont(.headline)
                    .foregroundStyle(theme.textPrimary)
                Text("if you send one, lumii reads the colour off it on this device, shows you what it found before anything is saved, and keeps it on your phone as how this piece looks. photograph the garment itself — flat, or on a hanger. lumii never looks for people in your photos and never asks for a picture of you.")
                    .lumiiFont(.caption)
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                photoSourceButtons
            }
        }
    }

    private var photoSourceButtons: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.xs) {
            HStack(spacing: LumiiSpace.sm) {
                PhotosPicker(selection: $libraryItem, matching: .images, photoLibrary: .shared()) {
                    CaptureSourceLabel(title: "choose a photo", symbolName: "photo.on.rectangle.angled")
                }

                if GarmentCameraPicker.isAvailable {
                    Button {
                        isShowingCamera = true
                    } label: {
                        CaptureSourceLabel(title: "take a photo", symbolName: "camera")
                    }
                }
            }

            if !GarmentCameraPicker.isAvailable {
                Text("this device has no camera lumii can use, so only the photo library is offered.")
                    .lumiiFont(.caption)
                    .foregroundStyle(theme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var analysingWell: some View {
        PaperSurface(elevation: .flat, fill: .sunken, padding: LumiiSpace.lg) {
            HStack(spacing: LumiiSpace.sm) {
                ProgressView()
                Text("reading this photo on your phone…")
                    .lumiiFont(.callout)
                    .foregroundStyle(theme.textSecondary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("reading this photo on your phone")
    }

    private func refusedWell(_ message: String) -> some View {
        PaperSurface(elevation: .flat, fill: .sunken, padding: LumiiSpace.lg) {
            VStack(alignment: .leading, spacing: LumiiSpace.sm) {
                Label("Lumii could not use that photo", systemImage: "exclamationmark.triangle")
                    .lumiiFont(.headline)
                    .foregroundStyle(theme.caution)
                Text(message)
                    .lumiiFont(.callout)
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("you can still add this piece by name — nothing here depends on a photo.")
                    .lumiiFont(.caption)
                    .foregroundStyle(theme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
                photoSourceButtons
            }
        }
    }

    @ViewBuilder
    private var photoPreview: some View {
        if let photo = model.photo {
            VStack(alignment: .leading, spacing: LumiiSpace.xs) {
                Image(photo, scale: 1, label: Text("the garment photo you chose"))
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity)
                    .frame(maxHeight: 260)
                    .clipShape(RoundedRectangle(cornerRadius: LumiiRadius.lg, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: LumiiRadius.lg, style: .continuous)
                            .strokeBorder(theme.paperEdge, lineWidth: 1)
                    }
                    .lumiiElevation(.resting)

                HStack(spacing: LumiiSpace.xs) {
                    LumiiChip("use a different photo", symbolName: "arrow.triangle.2.circlepath", tone: .neutral) {
                        model.discardPhoto()
                    }
                }

                Text("this photo is kept on your phone, in lumii's own folder, and nowhere else. it is read for colour here, and it becomes how this piece looks in your closet. deleting the piece deletes the photo with it.")
                    .lumiiFont(.caption)
                    .foregroundStyle(theme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: The piece

    private var pieceSection: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.md) {
            Text("the piece")
                .lumiiFont(.eyebrow)
                .foregroundStyle(theme.textTertiary)

            nameField

            if let suggestion = model.suggestedName {
                LumiiChip("call it “\(suggestion)”", symbolName: "text.quote", tone: .accent) {
                    model.useSuggestedName()
                }
                .accessibilityLabel("use the suggested name, \(suggestion)")
            }

            categoryPicker
            availabilityPicker
            warmthControl
        }
    }

    private var nameField: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.xxs) {
            TextField("what do you call it?", text: $model.name)
                .lumiiFont(.body)
                .foregroundStyle(theme.textPrimary)
                .textInputAutocapitalization(.sentences)
                .submitLabel(.done)
                .focused($isNameFocused)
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
                .accessibilityLabel("name")
                .accessibilityIdentifier("Name")

            Text("your words, kept as you type them.")
                .lumiiFont(.caption)
                .foregroundStyle(theme.textTertiary)
        }
    }

    private var categoryPicker: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.xs) {
            Text("shelf")
                .lumiiFont(.caption)
                .foregroundStyle(theme.textTertiary)
            LumiiFlowLayout {
                ForEach(ClosetCategory.allCases, id: \.self) { option in
                    LumiiChip(
                        option.displayName,
                        tone: .neutral,
                        isSelected: model.category == option
                    ) {
                        model.category = option
                    }
                }
            }
        }
    }

    private var availabilityPicker: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.xs) {
            Text("right now it is")
                .lumiiFont(.caption)
                .foregroundStyle(theme.textTertiary)
            LumiiFlowLayout {
                ForEach(Availability.captureChoices, id: \.self) { option in
                    LumiiChip(
                        option.displayName,
                        tone: .neutral,
                        isSelected: model.availability == option
                    ) {
                        model.availability = option
                    }
                }
            }
        }
    }

    private var warmthControl: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.xs) {
            Text("how warm is it?")
                .lumiiFont(.caption)
                .foregroundStyle(theme.textTertiary)

            if let warmth = model.statedWarmth {
                HStack(spacing: LumiiSpace.sm) {
                    Stepper(
                        value: Binding(
                            get: { warmth },
                            set: { model.stateWarmth($0) }
                        ),
                        in: 0...5
                    ) {
                        Text(WarmthLevel(clamping: warmth).plainDescription.closetSentenceCased)
                            .lumiiFont(.callout)
                            .foregroundStyle(theme.textPrimary)
                    }
                    .frame(minHeight: LumiiSpace.minimumTouchTarget)
                    .accessibilityLabel("warmth")
                }
                LumiiChip("actually, i'm not sure", tone: .neutral) {
                    model.clearWarmth()
                }
            } else {
                UncertaintyLabel(
                    claim: "not known yet",
                    confidence: .unknown,
                    source: .nothingYet(needs: "you telling lumii, since a photo cannot show it"),
                    layout: .inline
                )
                LumiiChip("set how warm it is", symbolName: "thermometer.medium", tone: .neutral) {
                    model.stateWarmth(2)
                }
            }
        }
    }

    // MARK: The note

    private var noteSection: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.xs) {
            Text("your note")
                .lumiiFont(.eyebrow)
                .foregroundStyle(theme.textTertiary)

            TextField("anything real about this piece?", text: $model.note, axis: .vertical)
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
                .accessibilityIdentifier("Original item note")

            Text("kept word for word. lumii will never swap your wording for a tidier tag of its own.")
                .lumiiFont(.caption)
                .foregroundStyle(theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: The one decisive action

    /// The primary action sits at the bottom, in the thumb arc, in the same
    /// place on every Lumii screen (Fitts's Law). Cancel stays in the top-left
    /// nav bar — far away from it, and never adjacent to the action that
    /// commits.
    private var addBar: some View {
        VStack(spacing: LumiiSpace.xs) {
            if model.unconfirmedProposalCount > 0 {
                Text("\(model.unconfirmedProposalCount) of lumii's guesses are still unanswered. they will be saved as guesses, not as facts.")
                    .lumiiFont(.caption)
                    .foregroundStyle(theme.textTertiary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button("add") { add() }
                .buttonStyle(.lumiiPrimary)
        }
        .padding(.horizontal, LumiiSpace.screenMargin)
        .padding(.vertical, LumiiSpace.sm)
        .background(.bar)
    }

    // MARK: Actions

    private func add() {
        isNameFocused = false
        guard let item = model.addPiece() else { return }
        onAdd(item)
        dismiss()
    }

    private func loadFromLibrary(_ item: PhotosPickerItem) async {
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else {
                model.rejectPhoto(reason: "lumii could not read that item as a photo.")
                libraryItem = nil
                return
            }
            await model.readPhoto(data: data)
        } catch {
            model.rejectPhoto(reason: "lumii could not load that photo out of your library. picking it again usually works.")
        }
        libraryItem = nil
    }
}


/// The two ways a photo can arrive, drawn identically so neither reads as the
/// "real" one. A full 44pt target, paper fill, accent edge — the secondary
/// button shape, without the full-width stretch a `.lumiiSecondary` would give.
private struct CaptureSourceLabel: View {
    @Environment(\.lumiiTheme) private var theme

    let title: String
    let symbolName: String

    var body: some View {
        Label(title, systemImage: symbolName)
            .lumiiFont(.callout)
            .foregroundStyle(theme.textPrimary)
            .padding(.horizontal, LumiiSpace.md)
            .frame(minHeight: LumiiSpace.minimumTouchTarget)
            .background {
                RoundedRectangle(cornerRadius: LumiiRadius.md, style: .continuous)
                    .fill(theme.raised)
            }
            .overlay {
                RoundedRectangle(cornerRadius: LumiiRadius.md, style: .continuous)
                    .strokeBorder(theme.accentEdge, lineWidth: 1)
            }
    }
}
