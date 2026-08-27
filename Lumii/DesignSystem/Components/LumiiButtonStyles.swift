import SwiftUI

/// The decisive action: "Keep this", "Find an outfit".
/// Filled with the user's accent, `onAccent` text, one soft shadow.
public struct LumiiPrimaryButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        PrimaryButtonBody(configuration: configuration)
    }

    fileprivate struct PrimaryButtonBody: View {
        @Environment(\.lumiiTheme) private var theme
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        let configuration: ButtonStyleConfiguration

        var body: some View {
            configuration.label
                .lumiiFont(.headline)
                // A button that truncates its own name — "try a saved i…" —
                // is not a smaller button, it is an unreadable one. Wrapping
                // is the only honest response to a label that no longer fits.
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(theme.onAccentFill)
                .padding(.horizontal, LumiiSpace.lg)
                .padding(.vertical, LumiiSpace.sm)
                .frame(minHeight: LumiiSpace.minimumTouchTarget)
                .frame(maxWidth: .infinity)
                .background {
                    RoundedRectangle(cornerRadius: LumiiRadius.md, style: .continuous)
                        .fill(theme.accentFill)
                }
                .opacity(isEnabled ? 1 : 0.45)
                .lumiiElevation(configuration.isPressed ? .flat : .resting)
                .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
                .animation(LumiiMotion.immediate.animation(reduceMotion: reduceMotion), value: configuration.isPressed)
        }
    }
}

/// The alternative that is still a real choice: "Change a piece", "Save for later".
/// Paper fill, ink text, an accent-tinted edge — quieter, never greyed out.
public struct LumiiSecondaryButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        SecondaryButtonBody(configuration: configuration)
    }

    fileprivate struct SecondaryButtonBody: View {
        @Environment(\.lumiiTheme) private var theme
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        let configuration: ButtonStyleConfiguration

        var body: some View {
            configuration.label
                .lumiiFont(.headline)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(theme.textPrimary)
                .padding(.horizontal, LumiiSpace.lg)
                .padding(.vertical, LumiiSpace.sm)
                .frame(minHeight: LumiiSpace.minimumTouchTarget)
                .frame(maxWidth: .infinity)
                .background {
                    RoundedRectangle(cornerRadius: LumiiRadius.md, style: .continuous)
                        .fill(configuration.isPressed ? theme.accentWash : theme.raised)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: LumiiRadius.md, style: .continuous)
                        .strokeBorder(theme.accentEdge, lineWidth: 1)
                }
                .opacity(isEnabled ? 1 : 0.45)
                .lumiiElevation(configuration.isPressed ? .flat : .resting)
                .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
                .animation(LumiiMotion.immediate.animation(reduceMotion: reduceMotion), value: configuration.isPressed)
        }
    }
}

public extension ButtonStyle where Self == LumiiPrimaryButtonStyle {
    static var lumiiPrimary: LumiiPrimaryButtonStyle { LumiiPrimaryButtonStyle() }
}

public extension ButtonStyle where Self == LumiiSecondaryButtonStyle {
    static var lumiiSecondary: LumiiSecondaryButtonStyle { LumiiSecondaryButtonStyle() }
}
