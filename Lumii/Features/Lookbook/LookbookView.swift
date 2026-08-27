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
            Section("new lookbook") {
                TextField("e.g. internship fits", text: $composer.newLookbookName)
                Button("create lookbook") { _ = composer.createLookbook(in: app) }
            }
            Section("save an idea") {
                Picker("file in", selection: $composer.selectedLookbookID) {
                    Text("unfiled").tag(UUID?.none)
                    ForEach(composer.workspace.lookbooks) { Text($0.name).tag(Optional($0.id)) }
                }
                TextField("describe the formula in your words", text: $composer.referenceText, axis: .vertical)
                Button("save reference") { _ = composer.saveTextReference(in: app) }
            }
            Section("your lookbooks") {
                ForEach(composer.workspace.lookbooks) { book in
                    VStack(alignment: .leading) {
                        Text(book.name)
                        Text("\(book.referenceIDs.count) saved ideas")
                            .lumiiFont(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            Section("references") {
                ForEach(composer.workspace.references) { reference in
                    VStack(alignment: .leading) {
                        Text(reference.note.originalText)
                        Text("lumii read \(reference.ingredients.count) editable ideas")
                            .lumiiFont(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle("lookbooks")
        .task { composer.workspace.loadIfNeeded(mergingFrom: app) }
    }
}
