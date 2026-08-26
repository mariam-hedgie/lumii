import SwiftUI

/// The five places Lumii can be. Today is the home; the other four are reached
/// from the one discreet control in the top safe area, because
/// `first-screen-flow.md` requires a resting screen with no navigation chrome
/// beyond that control.
///
/// Jakob's Law: this is an ordinary iOS navigation model, not an invented one.
public enum LumiiDestination: String, Sendable, Hashable, CaseIterable, Identifiable {
    case menu
    case today
    case closet
    case lookbook
    case search
    case memory
    case settings

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .menu: "menu"
        case .today: "today"
        case .closet: "closet"
        case .lookbook: "lookbooks"
        case .search: "search"
        case .memory: "memory"
        case .settings: "settings"
        }
    }

    public var symbolName: String {
        switch self {
        case .menu: "line.3.horizontal"
        case .today: "sun.horizon"
        case .closet: "square.stack"
        case .lookbook: "books.vertical"
        case .search: "magnifyingglass"
        case .memory: "clock.arrow.circlepath"
        case .settings: "slider.horizontal.3"
        }
    }

    /// What the destination is for, in one line. Shown under the title in the
    /// menu so the labels do not have to carry all the meaning alone.
    public var subtitle: String {
        switch self {
        case .menu: "go somewhere else"
        case .today: "get dressed for what is actually happening"
        case .closet: "everything lumii can dress you from"
        case .lookbook: "references and looks you saved"
        case .search: "find a piece, in your own words"
        case .memory: "the looks you kept, and what happened"
        case .settings: "appearance, your style system, your data"
        }
    }

    /// The four reachable from the menu. Today is where the menu is shown from.
    public static let menuDestinations: [LumiiDestination] = [.closet, .lookbook, .search, .memory, .settings]
}

/// The feature a sheet-style destination is presented as, shared so no feature
/// has to know how another one is presented.
public extension EnvironmentValues {
    /// Set by the root so any feature can send the user somewhere else without
    /// owning navigation itself.
    @Entry var lumiiNavigate: @MainActor (LumiiDestination) -> Void = { _ in }
}
