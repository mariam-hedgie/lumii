import SwiftUI

struct ClosetCaptureView: View {
    @Environment(\.dismiss) private var dismiss

    let onSave: (ClosetItem) -> Void

    @State private var name = ""
    @State private var category: ClosetCategory = .top
    @State private var availability: Availability = .clean
    @State private var warmth = 1
    @State private var originalNote = ""
    @State private var validationMessage: String?
    @State private var isShowingValidation = false

    var body: some View {
        NavigationStack {
            Form {
                Section("The piece") {
                    TextField("Name", text: $name)
                    Picker("Category", selection: $category) {
                        ForEach(ClosetCategory.allCases, id: \.self) { category in
                            Text(category.rawValue.capitalized).tag(category)
                        }
                    }
                    Picker("Availability", selection: $availability) {
                        ForEach(Availability.allCases, id: \.self) { availability in
                            Text(availability.rawValue.capitalized).tag(availability)
                        }
                    }
                    Stepper("Warmth: \(warmth)", value: $warmth, in: 0...5)
                }

                Section("Your note") {
                    TextField("Anything real about this piece?", text: $originalNote, axis: .vertical)
                        .lineLimit(3...6)
                        .accessibilityIdentifier("Original item note")
                    Text("Lumii keeps this wording exactly. You can translate it into useful tags later.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

            }
            .navigationTitle("Add to closet")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: dismiss.callAsFunction)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add", action: save)
                }
            }
            .alert("Can’t add this yet", isPresented: $isShowingValidation) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(validationMessage ?? "")
            }
        }
    }

    private func save() {
        let draft = ClosetItemDraft(
            name: name,
            category: category,
            availability: availability,
            warmth: warmth,
            originalNote: originalNote
        )

        do {
            onSave(try draft.validatedItem())
            dismiss()
        } catch ClosetItemDraftError.missingName {
            validationMessage = "Give this piece a name before adding it."
            isShowingValidation = true
        } catch {
            validationMessage = "Lumii could not add that piece. Try again."
            isShowingValidation = true
        }
    }
}
