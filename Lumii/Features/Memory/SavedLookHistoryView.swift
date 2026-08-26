import SwiftUI

/// The local record of looks a person deliberately kept. It is history, not a
/// claim that they wore every saved idea.
public struct SavedLookHistoryView: View {
    @Environment(LumiiAppModel.self) private var model
    @Environment(\.lumiiTheme) private var theme
    @State private var reflectingOn: SavedOutfit?

    public init() {}

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: LumiiSpace.lg) {
                Text("Saved looks")
                    .lumiiFont(.display)
                    .foregroundStyle(theme.textPrimary)
                Text("A look is saved when you keep it. Lumii does not call it worn until you say so.")
                    .lumiiFont(.callout)
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                if SavedLookHistory.ordered(model.savedOutfits).isEmpty {
                    PaperSurface(elevation: .resting) {
                        Text("No saved looks yet. Keep one from Today when it feels worth returning to.")
                            .lumiiFont(.callout)
                            .foregroundStyle(theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } else {
                    ForEach(SavedLookHistory.ordered(model.savedOutfits)) { look in
                        savedLookRow(look)
                    }
                }
            }
            .padding(.horizontal, LumiiSpace.screenMargin)
            .padding(.vertical, LumiiSpace.lg)
        }
        .background(theme.ground)
        .navigationTitle("Memory")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $reflectingOn) { look in
            ReflectionForm(outfit: look) { entry in
                model.record(entry)
            }
        }
    }

    private func savedLookRow(_ look: SavedOutfit) -> some View {
        PaperSurface(elevation: .resting) {
            VStack(alignment: .leading, spacing: LumiiSpace.sm) {
                Text(look.originalRequest.isEmpty ? "A saved look" : look.originalRequest)
                    .lumiiFont(.headline)
                    .foregroundStyle(theme.textPrimary)
                Text(look.savedAt.formatted(date: .abbreviated, time: .shortened))
                    .lumiiFont(.caption)
                    .foregroundStyle(theme.textTertiary)
                if let reflection = model.feedback.all.first(where: { $0.outfitID == look.id }) {
                    Text(reflection.wasWorn ? "You recorded this as worn." : "You recorded this as not worn.")
                        .lumiiFont(.caption)
                        .foregroundStyle(theme.textSecondary)
                } else {
                    Text("No wear recorded yet.")
                        .lumiiFont(.caption)
                        .foregroundStyle(theme.textSecondary)
                }
                Button("Record what happened") { reflectingOn = look }
                    .buttonStyle(.lumiiSecondary)
                    .accessibilityLabel("Record what happened with saved look")
            }
        }
    }
}

private struct ReflectionForm: View {
    let outfit: SavedOutfit
    let save: (WearFeedback) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.lumiiTheme) private var theme
    @State private var wasWorn = true
    @State private var comfort: FeedbackRating?
    @State private var confidence: FeedbackRating?
    @State private var temperature: TemperatureExperience?
    @State private var movement: FeedbackRating?
    @State private var support: FeedbackRating?
    @State private var coverage: FeedbackRating?
    @State private var note = ""
    @State private var allowLearning = false

    var body: some View {
        NavigationStack {
            Form {
                Section("What happened") {
                    Picker("This look", selection: $wasWorn) {
                        Text("was worn").tag(true)
                        Text("was not worn").tag(false)
                    }
                }
                if wasWorn {
                    ratingPicker("Comfort", selection: $comfort)
                    ratingPicker("Confidence", selection: $confidence)
                    ratingPicker("Movement", selection: $movement)
                    ratingPicker("Support", selection: $support)
                    ratingPicker("Coverage", selection: $coverage)
                    Picker("Temperature", selection: $temperature) {
                        Text("Not recorded").tag(TemperatureExperience?.none)
                        ForEach(TemperatureExperience.allCases, id: \.self) { value in
                            Text(value.displayName).tag(Optional(value))
                        }
                    }
                }
                Section("Your note") {
                    TextField("Optional — keep it in your own words", text: $note, axis: .vertical)
                }
                Section("Learning") {
                    Toggle("Lumii may learn from this reflection", isOn: $allowLearning)
                    Text("Off means this stays in your private history only.")
                        .font(.caption)
                        .foregroundStyle(theme.textSecondary)
                }
            }
            .navigationTitle("Reflection")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        var entry = WearFeedback(
                            outfitID: outfit.id, wasWorn: wasWorn,
                            comfortAtStart: comfort, comfortAtEnd: comfort,
                            confidence: confidence, temperature: temperature,
                            movement: movement, support: support, coverage: coverage,
                            note: note
                        )
                        if allowLearning { entry.grantLearningPermission() }
                        save(entry)
                        dismiss()
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func ratingPicker(_ title: String, selection: Binding<FeedbackRating?>) -> some View {
        Picker(title, selection: selection) {
            Text("Not recorded").tag(FeedbackRating?.none)
            ForEach(FeedbackRating.allCases, id: \.self) { value in
                Text(String(describing: value).capitalized).tag(Optional(value))
            }
        }
    }
}
