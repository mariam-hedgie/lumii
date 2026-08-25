import Observation
import SwiftUI

@MainActor
@Observable
public final class LookbookComposer {
    public var newLookbookName = ""
    public var referenceText = ""
    public var selectedLookbookID: UUID?
    public let workspace: LookbookWorkspace

    public init(workspace: LookbookWorkspace) { self.workspace = workspace }

    @discardableResult public func createLookbook(in app: LumiiAppModel? = nil) -> Bool {
        let name = newLookbookName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return false }
        let lookbook = Lookbook(name: name)
        workspace.add(lookbook, in: app)
        selectedLookbookID = lookbook.id
        newLookbookName = ""
        return true
    }

    @discardableResult public func saveTextReference(in app: LumiiAppModel? = nil) -> Bool {
        let text = referenceText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return false }
        workspace.add(ReferenceReading().reference(describedAs: referenceText), to: selectedLookbookID, in: app)
        referenceText = ""
        return true
    }
}

public struct LookbookView: View {
    @Environment(LumiiAppModel.self) private var app
    @State private var composer = LookbookComposer(workspace: .live())

    public init() {}

    public var body: some View {
        List {
            Section("New lookbook") {
                TextField("e.g. Internship fits", text: $composer.newLookbookName)
                Button("Create lookbook") { _ = composer.createLookbook(in: app) }
            }
            Section("Save an idea") {
                Picker("File in", selection: $composer.selectedLookbookID) {
                    Text("Unfiled").tag(UUID?.none)
                    ForEach(composer.workspace.lookbooks) { Text($0.name).tag(Optional($0.id)) }
                }
                TextField("Describe the formula in your words", text: $composer.referenceText, axis: .vertical)
                Button("Save reference") { _ = composer.saveTextReference(in: app) }
            }
            Section("Your lookbooks") {
                ForEach(composer.workspace.lookbooks) { book in
                    VStack(alignment: .leading) {
                        Text(book.name)
                        Text("\(book.referenceIDs.count) saved ideas")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            Section("References") {
                ForEach(composer.workspace.references) { reference in
                    VStack(alignment: .leading) {
                        Text(reference.note.originalText)
                        Text("lumii read \(reference.ingredients.count) editable ideas")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle("Lookbooks")
        .task { composer.workspace.loadIfNeeded(mergingFrom: app) }
    }
}
