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
    /// The confirmation shown after the person starts from the sample closet.
    ///
    /// It lives here rather than in a separate `@State` on the view so that the
    /// act and the record of the act cannot drift apart: whatever performs the
    /// replacement is what says it happened.
    public private(set) var sampleStatus: String?

    public init() {}

    public func startWithSampleCloset(in app: LumiiAppModel) {
        app.replaceCloset(with: LumiiSampleCloset.items)
        sampleStatus = "sample closet ready"
    }
}

/// Local controls only. Sensitive profile, sync, and external connections are
/// intentionally not represented here because they are outside Slice 1.
public struct SettingsView: View {
    @Environment(LumiiAppModel.self) private var app
    @Environment(\.lumiiTheme) private var theme
    @State private var settings = SettingsModel()
    @State private var exportDocument: LumiiExportDocument?
    @State private var exportError: String?

    public init() {}

    /// How many things are set aside just for today.
    private var activeOverrideCount: Int {
        app.styleEditor.session.activeOverrides(at: Date()).count
    }

    /// Says it out loud on the settings screen, because an override somebody
    /// set this morning and forgot is an override that looks like Lumii
    /// behaving oddly.
    private var setAsideSentence: String {
        let count = activeOverrideCount
        return "\(count) \(count == 1 ? "thing is" : "things are") set aside for today. \(count == 1 ? "it comes" : "they come") back by \(count == 1 ? "itself" : "themselves") tomorrow."
    }

    public var body: some View {
        Form {
            Section("appearance") {
                Picker("appearance", selection: Binding(
                    get: { app.theme.appearance }, set: { app.theme.appearance = $0 }
                )) {
                    ForEach(LumiiAppearance.allCases) { Text($0.displayName).tag($0) }
                }
                Picker("accent", selection: Binding(
                    get: { app.theme.accent }, set: { app.theme.accent = $0 }
                )) {
                    ForEach(LumiiAccent.allCases) { Text($0.displayName).tag($0) }
                }
            }
            .listRowBackground(theme.raised)

            // The style system sits above data and sample controls because it
            // is the only section here that is *about the person* rather than
            // about the app. Everything below it is housekeeping.
            Section("your style") {
                Text("the mix of directions you actually hold, and what you know about fit — in your own words. lumii keeps several at once rather than giving you one label.")
                    .lumiiFont(.caption)
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                NavigationLink("edit your style system") {
                    StyleSystemView()
                }
                .accessibilityIdentifier("Edit style system")
                if activeOverrideCount > 0 {
                    Text(setAsideSentence)
                        .lumiiFont(.caption)
                        .foregroundStyle(theme.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .listRowBackground(theme.raised)

            // Your data comes before the sample closet, and the export is not
            // hidden behind a disclosure. Portability is a stated product
            // requirement — "you can always take your data" is worth nothing if
            // the control is two taps down under a heading called "advanced".
            Section("your data") {
                Text("everything lumii knows is on this device. export a json copy of your closet, saved looks, lookbooks, references, reflections, and style settings whenever you like — lumii never sends it anywhere.")
                    .lumiiFont(.caption)
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("export a copy of everything") {
                    do {
                        exportDocument = LumiiExportDocument(data: try app.localExportData())
                        exportError = nil
                    } catch {
                        exportError = "lumii could not prepare that export. please try again."
                    }
                }
                .accessibilityIdentifier("Export local data")
                if let exportError {
                    Text(exportError)
                        .lumiiFont(.caption)
                        .foregroundStyle(theme.caution)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .listRowBackground(theme.raised)

            Section("sample closet") {
                Text("the sample closet is fictional and stays on this device. starting over replaces the current local closet only after you choose it.")
                    .lumiiFont(.caption)
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("use the sample closet") {
                    settings.startWithSampleCloset(in: app)
                }
                if let sampleStatus = settings.sampleStatus {
                    Text(sampleStatus)
                        .lumiiFont(.caption)
                        .foregroundStyle(theme.success)
                        .accessibilityIdentifier("Sample closet ready")
                }
            }
            .listRowBackground(theme.raised)

            Section("not in this local prototype") {
                Text("no account, sync, calendar, location, shopping connection, or sensitive body data is enabled here. nothing you record leaves this device.")
                    .lumiiFont(.caption)
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .listRowBackground(theme.raised)
        }
        .scrollContentBackground(.hidden)
        .background(theme.ground)
        .navigationTitle("settings")
        .fileExporter(
            isPresented: Binding(get: { exportDocument != nil }, set: { if !$0 { exportDocument = nil } }),
            document: exportDocument,
            contentType: .json,
            defaultFilename: "lumii-local-export"
        ) { result in
            if case .failure = result { exportError = "lumii could not save that export. please try again." }
            exportDocument = nil
        }
    }
}
