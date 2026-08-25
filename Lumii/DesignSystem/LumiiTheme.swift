import SwiftUI

/// The resolved design system for the current view tree: semantic colours,
/// folded together with the accent the user chose.
///
/// Call sites use `theme.textPrimary`, never a raw hex. That is the whole
/// point of the token layer — a future theme, or a change to the ivory, lands
/// in one file rather than in three hundred call sites.
public struct LumiiTheme: Sendable, Hashable {

    public var accent: LumiiAccent

    public init(accent: LumiiAccent = .default) {
        self.accent = accent
    }

    // Grounds
    public var ground: Color { LumiiPalette.ground.color }
    public var surface: Color { LumiiPalette.surface.color }
    public var raised: Color { LumiiPalette.raised.color }
    public var sunken: Color { LumiiPalette.sunken.color }

    // Ink
    public var textPrimary: Color { LumiiPalette.textPrimary.color }
    public var textSecondary: Color { LumiiPalette.textSecondary.color }
    public var textTertiary: Color { LumiiPalette.textTertiary.color }

    // Lines
    public var separator: Color { LumiiPalette.separator.color }
    public var paperEdge: Color { LumiiPalette.paperEdge.color }

    // Accent
    public var accentColor: Color { accent.palette.accent.color }
    public var onAccent: Color { accent.palette.onAccent.color }
    public var accentWash: Color { accent.palette.accentWash.color }
    public var accentEdge: Color { accent.palette.accentEdge.color }

    // States
    public var success: Color { LumiiPalette.success.color }
    public var caution: Color { LumiiPalette.caution.color }
    /// Lumii's honest "I am not sure" colour.
    public var unknown: Color { LumiiPalette.unknown.color }

    public var successWash: Color { LumiiPalette.wash(of: LumiiPalette.success).color }
    public var cautionWash: Color { LumiiPalette.wash(of: LumiiPalette.caution).color }
    public var unknownWash: Color { LumiiPalette.wash(of: LumiiPalette.unknown).color }

    /// Shadow ink at a given strength. Elevation tokens use this.
    public func shadow(_ opacity: Double) -> Color {
        LumiiPalette.shadow.opacity(opacity)
    }
}

public extension EnvironmentValues {
    @Entry var lumiiTheme = LumiiTheme()
}

public extension View {

    /// Applies the user's saved appearance and accent to this view tree.
    /// Put this at the root of the app, once.
    func lumiiTheme(_ controller: LumiiThemeController) -> some View {
        modifier(LumiiThemeControllerModifier(controller: controller))
    }

    /// Explicit form for previews, the gallery, and any surface that needs to
    /// demonstrate a specific combination.
    func lumiiTheme(accent: LumiiAccent = .default, appearance: LumiiAppearance = .system) -> some View {
        modifier(LumiiThemeModifier(theme: LumiiTheme(accent: accent), appearance: appearance))
    }
}

private struct LumiiThemeControllerModifier: ViewModifier {
    let controller: LumiiThemeController

    func body(content: Content) -> some View {
        // Read the observable controller inside the modifier body so changing
        // a picker updates the already-presented sheet immediately.
        content.modifier(LumiiThemeModifier(theme: controller.theme, appearance: controller.appearance))
    }
}

private struct LumiiThemeModifier: ViewModifier {
    let theme: LumiiTheme
    let appearance: LumiiAppearance

    func body(content: Content) -> some View {
        content
            .environment(\.lumiiTheme, theme)
            .tint(theme.accentColor)
            .foregroundStyle(theme.textPrimary)
            .background(theme.ground.ignoresSafeArea())
            .preferredColorScheme(appearance.preferredColorScheme)
    }
}
