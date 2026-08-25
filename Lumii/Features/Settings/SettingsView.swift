import Observation
import SwiftUI
import UniformTypeIdentifiers

struct LumiiExportDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    let data: Data

    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

@MainActor
@Observable
public final class SettingsModel {
    public init() {}

    public func startWithSampleCloset(in app: LumiiAppModel) {
        app.replaceCloset(with: LumiiSampleCloset.items)
    }
}

/// Local controls only. Sensitive profile, sync, and external connections are
/// intentionally not represented here because they are outside Slice 1.
public struct SettingsView: View {
    @Environment(LumiiAppModel.self) private var app
    @State private var settings = SettingsModel()
    @State private var sampleStatus: String?
    @State private var exportDocument: LumiiExportDocument?
    @State private var exportError: String?

    public init() {}

    public var body: some View {
        Form {
            Section("appearance") {
                Picker("Appearance", selection: Binding(
                    get: { app.theme.appearance }, set: { app.theme.appearance = $0 }
                )) {
                    ForEach(LumiiAppearance.allCases) { Text($0.displayName).tag($0) }
                }
                Picker("Accent", selection: Binding(
                    get: { app.theme.accent }, set: { app.theme.accent = $0 }
                )) {
                    ForEach(LumiiAccent.allCases) { Text($0.displayName).tag($0) }
                }
            }
            Section("sample closet") {
                Text("The sample closet is fictional and stays on this device. Starting over replaces the current local closet only after you choose it.")
                    .font(.footnote)
                Button("Use the sample closet") {
                    settings.startWithSampleCloset(in: app)
                    sampleStatus = "Sample closet ready"
                }
                if let sampleStatus {
                    Label(sampleStatus, systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .accessibilityIdentifier("Sample closet ready")
                }
            }
            Section("privacy") {
                DisclosureGroup("advanced") {
                    Text("Export a JSON copy of your closet, saved looks, lookbooks, references, and style settings. Lumii never sends it anywhere.")
                        .font(.footnote)
                    Button("export local data") {
                        do {
                            exportDocument = LumiiExportDocument(data: try app.localExportData())
                            exportError = nil
                        } catch {
                            exportError = "Lumii could not prepare that export. Please try again."
                        }
                    }
                    if let exportError { Text(exportError).foregroundStyle(.red) }
                }
            }
            Section {
                Text("you’re all set")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 12)
            }
            Section("not in this local prototype") {
                Text("No account, sync, calendar, location, shopping connection, or sensitive body data is enabled here.")
                    .font(.footnote)
            }
        }
        .navigationTitle("Settings")
        .fileExporter(
            isPresented: Binding(get: { exportDocument != nil }, set: { if !$0 { exportDocument = nil } }),
            document: exportDocument,
            contentType: .json,
            defaultFilename: "lumii-local-export"
        ) { result in
            if case .failure = result { exportError = "Lumii could not save that export. Please try again." }
            exportDocument = nil
        }
    }
}
