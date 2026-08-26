import SwiftUI

@main
struct LumiiApp: App {
    @State private var model = LumiiApp.makeInitialModel()

    private static func makeInitialModel() -> LumiiAppModel {
        if ProcessInfo.processInfo.arguments.contains("-resetLumiiLocalClosetForTesting") {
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
                                .font(.caption)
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
