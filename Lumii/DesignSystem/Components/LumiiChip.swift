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
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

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
        case .accent: theme.accentInk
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

    /// Whether the person has chosen an accessibility text size.
    ///
    /// A chip normally refuses to wrap: a two-word tag broken across lines
    /// reads as a layout accident, so the label is one line and the capsule
    /// hugs it. That promise is keepable at ordinary sizes and not at large
    /// ones — "sample piece — not yours" on one line at AX5 wants 549pt on a
    /// 402pt phone, which is how the whole closet screen came to ask for 715pt
    /// of width and lay its search field out off the left edge.
    ///
    /// So the promise is kept where it can be kept and released where keeping
    /// it would push content off the screen. Text always wins over shape.
    private var isWrapping: Bool { dynamicTypeSize.isAccessibilitySize }

    /// A capsule drawn around two or three wrapped lines reads as a lozenge
    /// with a bulge, so the wrapped chip becomes a rounded rectangle. Same
    /// token family, same tone, a shape that fits the text it now holds.
    private var shape: AnyInsettableShape {
        isWrapping
            ? AnyInsettableShape(RoundedRectangle(cornerRadius: LumiiRadius.sm, style: .continuous))
            : AnyInsettableShape(Capsule(style: .continuous))
    }

    private var label: some View {
        HStack(alignment: .firstTextBaseline, spacing: LumiiSpace.xxs) {
            if let symbolName {
                Image(systemName: symbolName)
                    .lumiiSymbol(.eyebrow, weight: .semibold)
                    .accessibilityHidden(true)
            }
            Text(title)
                .lumiiFont(.caption)
                .lineLimit(isWrapping ? nil : 1)
                .fixedSize(horizontal: !isWrapping, vertical: isWrapping)
        }
        .foregroundStyle(foreground)
        .padding(.horizontal, LumiiSpace.sm)
        .padding(.vertical, LumiiSpace.xs)
        .background {
            shape.fill(background)
        }
        .overlay {
            shape.strokeBorder(border, lineWidth: 1)
        }
        .lumiiAnimation(.quick, value: isSelected)
    }

    public var body: some View {
        if let action {
            Button(action: action) {
                label
                    .frame(minHeight: LumiiSpace.minimumTouchTarget)
                    .contentShape(shape)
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


/// A type-erased `InsettableShape`, so a chip can choose its outline at runtime
/// and still use `strokeBorder`, which insets the stroke rather than straddling
/// the edge. `AnyShape` alone would lose the insettable conformance and force
/// `stroke`, which puts half the line outside the fill.
struct AnyInsettableShape: InsettableShape {
    private let makePath: @Sendable (CGRect) -> Path
    private let makeInset: @Sendable (CGFloat) -> AnyInsettableShape

    init<S: InsettableShape & Sendable>(_ shape: S) {
        makePath = { shape.path(in: $0) }
        makeInset = { AnyInsettableShape(shape.inset(by: $0)) }
    }

    func path(in rect: CGRect) -> Path { makePath(rect) }

    func inset(by amount: CGFloat) -> AnyInsettableShape { makeInset(amount) }
}
