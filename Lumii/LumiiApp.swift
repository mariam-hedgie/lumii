import SwiftUI

@main
struct LumiiApp: App {
    @State private var model = LumiiApp.makeInitialModel()

    /// The launch argument UI tests pass so a run starts from a clean, in-memory
    /// closet instead of inheriting whatever the simulator happens to hold.
    ///
    /// The name says what it does. An earlier name said "reset ... local closet",
    /// which described a destructive act this flag has never performed and must
    /// never grow into: it selects an in-memory store, so the person's real
    /// `closet.json`, `outfits.json`, and `outfit-feedback.json` are not read,
    /// not written, and not deleted.
    static let inMemoryStoreLaunchArgument = "-lumiiUseInMemoryStore"

    init() {
        // Lumii's two faces are bundle resources, not `UIAppFonts` entries —
        // the project generates its own `Info.plist`, so there is no plist on
        // disk to list them in. Touching the registry here is what registers
        // them with Core Text, before the first view resolves a style.
        //
        // Nothing is checked and nothing throws: if a face is missing the type
        // scale falls back to the rounded system font and every screen still
        // draws. That is the point of the fallback.
        _ = LumiiFontRegistry.shared

        // The navigation bar is UIKit chrome: it takes a `UIFont` or nothing,
        // so the SwiftUI type scale cannot reach it. Left alone it said
        // "closet" in San Francisco directly above a screen set in Fraunces.
        LumiiChrome.applyNavigationBarAppearance()
    }

    private static func makeInitialModel() -> LumiiAppModel {
        if ProcessInfo.processInfo.arguments.contains(inMemoryStoreLaunchArgument) {
            return .preview()
        }
        return .live()
    }

    var body: some Scene {
        WindowGroup {
            LumiiRootView()
                .environment(model)
                .lumiiTheme(model.theme)
        }
    }
}

/// The only feature-aware integration point. Features request a destination;
/// this root alone chooses its presentation, keeping Today focused on dressing.
private struct LumiiRootView: View {
    @State private var isPresentingMenu = false
    @State private var destination: LumiiDestination?

    var body: some View {
        TodayView()
            .environment(\.lumiiNavigate, navigate)
            .sheet(isPresented: $isPresentingMenu) {
                LumiiMenu { chosen in
                    isPresentingMenu = false
                    destination = chosen
                }
            }
            .sheet(item: $destination) { destination in
                NavigationStack {
                    destinationScreen(destination)
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button("close") { self.destination = nil }
                            }
                        }
                }
            }
    }

    private func navigate(_ destination: LumiiDestination) {
        if destination == .menu {
            isPresentingMenu = true
        } else {
            self.destination = destination
        }
    }

    @ViewBuilder
    private func destinationScreen(_ destination: LumiiDestination) -> some View {
        switch destination {
        case .menu, .today:
            TodayView()
        case .closet:
            ClosetView()
        case .lookbook:
            LookbookView()
        case .search:
            SearchView()
        case .memory:
            SavedLookHistoryView()
        case .settings:
            SettingsView()
        }
    }
}

private struct LumiiMenu: View {
    let select: (LumiiDestination) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.lumiiTheme) private var theme

    var body: some View {
        NavigationStack {
            List(LumiiDestination.menuDestinations) { destination in
                Button {
                    select(destination)
                } label: {
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(destination.title)
                            Text(destination.subtitle)
                                .lumiiFont(.caption)
                                .foregroundStyle(theme.textSecondary)
                        }
                    } icon: {
                        Image(systemName: destination.symbolName)
                    }
                }
                .accessibilityIdentifier("Open \(destination.title)")
            }
            .navigationTitle("lumii")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("close") { dismiss() }
                }
            }
        }
    }
}
