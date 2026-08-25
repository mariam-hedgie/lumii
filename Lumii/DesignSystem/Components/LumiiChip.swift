import SwiftUI

/// A quiet tag: a garment attribute, an interpreted constraint ("walking",
/// "rain after 6"), a session scope.
///
/// Chips are informational by default and stay visually subordinate to
/// garments. A chip only becomes interactive when given an `action`, and then
/// it gets a full 44pt target regardless of how small the text is.
public struct LumiiChip: View {
    @Environment(\.lumiiTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public enum Tone: Sendable, Hashable, CaseIterable {
        case neutral
        case accent
        case success
        case caution
        /// For anything Lumii is not sure about. Reads as calm, not wrong.
        case unknown
    }

    private let title: String
    private let symbolName: String?
    private let tone: Tone
    private let isSelected: Bool
    private let action: (() -> Void)?

    public init(
        _ title: String,
        symbolName: String? = nil,
        tone: Tone = .neutral,
        isSelected: Bool = false,
        action: (() -> Void)? = nil
    ) {
        self.title = title
        self.symbolName = symbolName
        self.tone = tone
        self.isSelected = isSelected
        self.action = action
    }

    private var foreground: Color {
        switch tone {
        case .neutral: isSelected ? theme.textPrimary : theme.textSecondary
        case .accent: theme.accentColor
        case .success: theme.success
        case .caution: theme.caution
        case .unknown: theme.unknown
        }
    }

    private var background: Color {
        switch tone {
        case .neutral: isSelected ? theme.accentWash : theme.surface
        case .accent: theme.accentWash
        case .success: theme.successWash
        case .caution: theme.cautionWash
        case .unknown: theme.unknownWash
        }
    }

    private var border: Color {
        switch tone {
        case .neutral: isSelected ? theme.accentEdge : theme.separator
        case .accent: theme.accentEdge
        case .success, .caution, .unknown: foreground.opacity(0.32)
        }
    }

    private var label: some View {
        HStack(spacing: LumiiSpace.xxs) {
            if let symbolName {
                Image(systemName: symbolName)
                    .font(.caption2.weight(.semibold))
                    .accessibilityHidden(true)
            }
            Text(title)
                .lumiiFont(.caption)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
        }
        .foregroundStyle(foreground)
        .padding(.horizontal, LumiiSpace.sm)
        .padding(.vertical, LumiiSpace.xs)
        .background {
            Capsule(style: .continuous).fill(background)
        }
        .overlay {
            Capsule(style: .continuous).strokeBorder(border, lineWidth: 1)
        }
        .lumiiAnimation(.quick, value: isSelected)
    }

    public var body: some View {
        if let action {
            Button(action: action) {
                label
                    .frame(minHeight: LumiiSpace.minimumTouchTarget)
                    .contentShape(Capsule(style: .continuous))
            }
            .buttonStyle(ChipPressStyle(reduceMotion: reduceMotion))
            .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        } else {
            label
        }
    }
}

private struct ChipPressStyle: ButtonStyle {
    let reduceMotion: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(LumiiMotion.immediate.animation(reduceMotion: reduceMotion), value: configuration.isPressed)
    }
}
