import SwiftUI

/// The local record of looks a person deliberately kept. It is history, not a
/// claim that they wore every saved idea.
public struct SavedLookHistoryView: View {
    @Environment(LumiiAppModel.self) private var model
    @Environment(\.lumiiTheme) private var theme
    @State private var reflectingOn: SavedOutfit?

    public init() {}

    private var looks: [SavedOutfit] { SavedLookHistory.ordered(model.savedOutfits) }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: LumiiSpace.lg) {
                Text("memory")
                    .lumiiFont(.display)
                    .foregroundStyle(theme.textPrimary)
                Text("the looks you kept, newest first. a look is saved when you keep it — lumii does not call it worn until you say so.")
                    .lumiiFont(.callout)
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                if looks.isEmpty {
                    PaperSurface(elevation: .resting) {
                        Text("no saved looks yet. keep one from today when it feels worth returning to.")
                            .lumiiFont(.callout)
                            .foregroundStyle(theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } else {
                    ForEach(looks) { look in
                        savedLookRow(look)
                    }
                }
            }
            .padding(.horizontal, LumiiSpace.screenMargin)
            .padding(.vertical, LumiiSpace.lg)
        }
        .background(theme.ground)
        .navigationTitle("memory")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $reflectingOn) { look in
            ReflectionForm(outfit: look, existing: model.latestReflection(forOutfitID: look.id)) { entry in
                model.record(entry)
            }
        }
    }

    private func savedLookRow(_ look: SavedOutfit) -> some View {
        // The person's latest word about this look, not an arbitrary one out of
        // the ledger. A reflection they corrected must read as the correction.
        let reflection = model.latestReflection(forOutfitID: look.id)
        return PaperSurface(elevation: .resting) {
            VStack(alignment: .leading, spacing: LumiiSpace.sm) {
                Text(look.originalRequest.isEmpty ? "a saved look" : look.originalRequest)
                    .lumiiFont(.headline)
                    .foregroundStyle(theme.textPrimary)
                Text("kept \(look.savedAt.formatted(date: .abbreviated, time: .shortened))")
                    .lumiiFont(.caption)
                    .foregroundStyle(theme.textTertiary)

                Text(reflectionLine(reflection))
                    .lumiiFont(.caption)
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                Button(reflection == nil ? "record what happened" : "change what you recorded") {
                    reflectingOn = look
                }
                .buttonStyle(.lumiiSecondary)
                .accessibilityLabel(
                    reflection == nil
                        ? "record what happened with this saved look"
                        : "change what you recorded about this saved look"
                )
            }
        }
    }

    private func reflectionLine(_ reflection: WearFeedback?) -> String {
        guard let reflection else { return "no wear recorded yet." }
        let outcome = reflection.wasWorn ? "you recorded this as worn." : "you recorded this as not worn."
        let learning = reflection.learningPermission.allowsLearning
            ? " lumii may learn from it."
            : " lumii is not learning from it."
        return outcome + learning
    }
}


/// One reflection about one saved look.
///
/// It asks for very little and assumes none of it. Every rating starts at "not
/// recorded" and stays there unless the person answers, because a default
/// answer would be Lumii putting words in their mouth about their own day.
///
/// **Miller's Law drives the layout.** A reflection is written at the end of a
/// day, often tired, and six ranked questions in a row is a wall. The resting
/// form asks one question — was it worn — and offers a note and the learning
/// choice. The five detail dimensions are real and still here, one tap away
/// behind "add more detail", where someone who wants to say more can.
///
/// It is built from Lumii's own components rather than a stock `Form`, so the
/// one screen where a person tells Lumii about their day does not look like it
/// belongs to a different app.
private struct ReflectionForm: View {
    let outfit: SavedOutfit
    let existing: WearFeedback?
    let save: (WearFeedback) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.lumiiTheme) private var theme

    @State private var wasWorn: Bool
    @State private var comfortAtEnd: FeedbackRating?
    @State private var confidence: FeedbackRating?
    @State private var temperature: TemperatureExperience?
    @State private var movement: FeedbackRating?
    @State private var support: FeedbackRating?
    @State private var coverage: FeedbackRating?
    @State private var note: String
    @State private var allowLearning: Bool
    @State private var isShowingDetail: Bool

    init(outfit: SavedOutfit, existing: WearFeedback?, save: @escaping (WearFeedback) -> Void) {
        self.outfit = outfit
        self.existing = existing
        self.save = save
        _wasWorn = State(initialValue: existing?.wasWorn ?? true)
        _comfortAtEnd = State(initialValue: existing?.comfortAtEnd)
        _confidence = State(initialValue: existing?.confidence)
        _temperature = State(initialValue: existing?.temperature)
        _movement = State(initialValue: existing?.movement)
        _support = State(initialValue: existing?.support)
        _coverage = State(initialValue: existing?.coverage)
        _note = State(initialValue: existing?.note.originalText ?? "")
        _allowLearning = State(initialValue: existing?.learningPermission.allowsLearning ?? false)
        // Someone reopening a reflection they already filled in should see what
        // they said, not have to go looking for it.
        _isShowingDetail = State(initialValue: existing.map(Self.hasDetail) ?? false)
    }

    private static func hasDetail(_ feedback: WearFeedback) -> Bool {
        feedback.comfortAtEnd != nil || feedback.confidence != nil || feedback.movement != nil
            || feedback.support != nil || feedback.coverage != nil || feedback.temperature != nil
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: LumiiSpace.lg) {
                    lookHeader
                    wornPanel
                    if wasWorn { detailPanel }
                    notePanel
                    learningPanel
                }
                .padding(.horizontal, LumiiSpace.screenMargin)
                .padding(.vertical, LumiiSpace.lg)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(theme.ground)
            .navigationTitle("reflection")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("save") { commit() } }
            }
        }
    }

    // MARK: The look this is about

    private var lookHeader: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.xxs) {
            Text("the look you kept")
                .lumiiFont(.eyebrow)
                .foregroundStyle(theme.textTertiary)
            Text(outfit.originalRequest.isEmpty ? "a saved look" : outfit.originalRequest)
                .lumiiFont(.title)
                .foregroundStyle(theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: The one question that is never optional

    private var wornPanel: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.sm) {
            Text("did you wear it?")
                .lumiiFont(.eyebrow)
                .foregroundStyle(theme.textTertiary)
            HStack(spacing: LumiiSpace.xs) {
                LumiiChip("i wore it", symbolName: wasWorn ? "checkmark" : nil, tone: wasWorn ? .accent : .neutral, isSelected: wasWorn) {
                    wasWorn = true
                }
                LumiiChip("i did not", symbolName: wasWorn ? nil : "checkmark", tone: wasWorn ? .neutral : .accent, isSelected: !wasWorn) {
                    wasWorn = false
                }
            }
            Text(wasWorn
                 ? "this adds one wear to each piece in the look."
                 : "nothing is added to any piece's wear history.")
                .lumiiFont(.caption)
                .foregroundStyle(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Optional detail, folded away until asked for

    @ViewBuilder
    private var detailPanel: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.sm) {
            Button {
                isShowingDetail.toggle()
            } label: {
                HStack(spacing: LumiiSpace.xxs) {
                    Text(isShowingDetail ? "hide the detail" : "add more detail")
                    Image(systemName: isShowingDetail ? "chevron.up" : "chevron.down")
                        .lumiiSymbol(.caption, weight: .semibold)
                }
                .lumiiFont(.callout)
                .foregroundStyle(theme.accentInk)
                .frame(minHeight: LumiiSpace.minimumTouchTarget, alignment: .leading)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(isShowingDetail ? "hide the optional detail" : "add more detail about how it went")

            if isShowingDetail {
                VStack(alignment: .leading, spacing: LumiiSpace.md) {
                    Text("all optional. anything you skip stays unrecorded rather than becoming a guess.")
                        .lumiiFont(.caption)
                        .foregroundStyle(theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)

                    ratingRow("comfort by the end", selection: $comfortAtEnd)
                    ratingRow("confidence", selection: $confidence)
                    ratingRow("movement", selection: $movement)
                    ratingRow("support", selection: $support)
                    ratingRow("coverage", selection: $coverage)
                    temperatureRow
                }
            }
        }
    }

    private func ratingRow(_ title: String, selection: Binding<FeedbackRating?>) -> some View {
        VStack(alignment: .leading, spacing: LumiiSpace.xs) {
            Text(title)
                .lumiiFont(.caption)
                .foregroundStyle(theme.textSecondary)
            LumiiFlowLayout {
                ForEach(FeedbackRating.allCases, id: \.self) { value in
                    LumiiChip(
                        value.displayName,
                        tone: selection.wrappedValue == value ? .accent : .neutral,
                        isSelected: selection.wrappedValue == value
                    ) {
                        // Tapping the chosen answer takes it back to unrecorded.
                        // There is no way to be stuck with an answer you did not
                        // mean to give.
                        selection.wrappedValue = selection.wrappedValue == value ? nil : value
                    }
                    .accessibilityLabel("\(title), \(value.displayName)")
                }
            }
        }
    }

    private var temperatureRow: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.xs) {
            Text("temperature")
                .lumiiFont(.caption)
                .foregroundStyle(theme.textSecondary)
            LumiiFlowLayout {
                ForEach(TemperatureExperience.allCases, id: \.self) { value in
                    LumiiChip(
                        value.displayName,
                        tone: temperature == value ? .accent : .neutral,
                        isSelected: temperature == value
                    ) {
                        temperature = temperature == value ? nil : value
                    }
                    .accessibilityLabel("temperature, \(value.displayName)")
                }
            }
        }
    }

    // MARK: The user's own words

    private var notePanel: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.xs) {
            Text("your note")
                .lumiiFont(.eyebrow)
                .foregroundStyle(theme.textTertiary)
            TextField("optional — in your own words", text: $note, axis: .vertical)
                .lumiiFont(.body)
                .foregroundStyle(theme.textPrimary)
                .lineLimit(3...6)
                .padding(LumiiSpace.sm)
                .background {
                    RoundedRectangle(cornerRadius: LumiiRadius.md, style: .continuous)
                        .fill(theme.sunken)
                }
                .accessibilityLabel("your note")
            Text("kept exactly as you write it.")
                .lumiiFont(.caption)
                .foregroundStyle(theme.textSecondary)
        }
    }

    // MARK: Consent

    private var learningPanel: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.xs) {
            Text("learning")
                .lumiiFont(.eyebrow)
                .foregroundStyle(theme.textTertiary)
            Toggle("lumii may learn from this", isOn: $allowLearning)
                .lumiiFont(.body)
                .tint(theme.accentFill)
            Text("off means this stays in your private history only. nothing here leaves your device either way.")
                .lumiiFont(.caption)
                .foregroundStyle(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func commit() {
        var entry = WearFeedback(
            outfitID: outfit.id,
            wasWorn: wasWorn,
            comfortAtEnd: wasWorn ? comfortAtEnd : nil,
            confidence: wasWorn ? confidence : nil,
            temperature: wasWorn ? temperature : nil,
            movement: wasWorn ? movement : nil,
            support: wasWorn ? support : nil,
            coverage: wasWorn ? coverage : nil,
            note: note
        )
        if allowLearning { entry.grantLearningPermission() }
        save(entry)
        dismiss()
    }
}
