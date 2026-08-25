import SwiftUI

// MARK: - Spacing

/// A small, deliberately incomplete spacing scale. If a layout needs a value
/// that is not here, the layout is usually the thing that is wrong.
public enum LumiiSpace {
    /// 2 — optical nudges only.
    public static let hair: CGFloat = 2
    /// 4 — inside a chip, between an icon and its label.
    public static let xxs: CGFloat = 4
    /// 8 — tight related pairs.
    public static let xs: CGFloat = 8
    /// 12 — inside small controls.
    public static let sm: CGFloat = 12
    /// 16 — the default gutter and card padding.
    public static let md: CGFloat = 16
    /// 24 — between grouped blocks.
    public static let lg: CGFloat = 24
    /// 32 — between distinct ideas.
    public static let xl: CGFloat = 32
    /// 48 — editorial breathing room around a display line.
    public static let xxl: CGFloat = 48
    /// 64 — between major sections of a long screen.
    public static let section: CGFloat = 64

    /// The minimum interactive target Lumii ships. Nothing tappable is smaller.
    public static let minimumTouchTarget: CGFloat = 44
    /// Standard screen side margin on iPhone.
    public static let screenMargin: CGFloat = 20
}

// MARK: - Radius

public enum LumiiRadius {
    /// 6 — chips, small swatches.
    public static let xs: CGFloat = 6
    /// 10 — inputs, inline markers.
    public static let sm: CGFloat = 10
    /// 14 — buttons.
    public static let md: CGFloat = 14
    /// 20 — paper cards.
    public static let lg: CGFloat = 20
    /// 28 — the dressing canvas, sheets.
    public static let xl: CGFloat = 28
    /// Fully rounded (chips-as-pills, the prompt dock).
    public static let pill: CGFloat = 999
}

// MARK: - Elevation

/// Depth in Lumii is *paper*, not Material Design layers: a soft, warm,
/// slightly offset shadow that makes a garment card feel like a real object
/// resting on the page. Two shadows per level — a wide ambient one and a
/// tighter contact one — because a single blurred shadow reads as a sticker.
public struct LumiiElevation: Sendable, Hashable, Identifiable {

    public struct ShadowSpec: Sendable, Hashable {
        public let radius: CGFloat
        public let yOffset: CGFloat
        public let lightOpacity: Double
        public let darkOpacity: Double
    }

    public let id: String
    public let name: String
    public let ambient: ShadowSpec?
    public let contact: ShadowSpec?

    /// Flush with the page. Separation comes from a hairline, not a shadow.
    public static let flat = LumiiElevation(id: "flat", name: "Flat", ambient: nil, contact: nil)

    /// A sheet of paper laid on the page. The default for a garment card.
    public static let resting = LumiiElevation(
        id: "resting",
        name: "Resting",
        ambient: ShadowSpec(radius: 14, yOffset: 6, lightOpacity: 0.07, darkOpacity: 0.34),
        contact: ShadowSpec(radius: 2, yOffset: 1, lightOpacity: 0.05, darkOpacity: 0.22)
    )

    /// Picked up: being dragged, previewed, or swapped onto the look.
    public static let lifted = LumiiElevation(
        id: "lifted",
        name: "Lifted",
        ambient: ShadowSpec(radius: 28, yOffset: 14, lightOpacity: 0.11, darkOpacity: 0.44),
        contact: ShadowSpec(radius: 4, yOffset: 2, lightOpacity: 0.06, darkOpacity: 0.26)
    )

    /// Above everything: the quick strip, the inspector, a sheet.
    public static let overlay = LumiiElevation(
        id: "overlay",
        name: "Overlay",
        ambient: ShadowSpec(radius: 44, yOffset: 20, lightOpacity: 0.14, darkOpacity: 0.52),
        contact: ShadowSpec(radius: 6, yOffset: 2, lightOpacity: 0.07, darkOpacity: 0.30)
    )

    public static let all: [LumiiElevation] = [.flat, .resting, .lifted, .overlay]
}

private struct LumiiElevationModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    let elevation: LumiiElevation

    private func colour(_ spec: LumiiElevation.ShadowSpec) -> Color {
        let opacity = colorScheme == .dark ? spec.darkOpacity : spec.lightOpacity
        return LumiiPalette.shadow.opacity(opacity)
    }

    func body(content: Content) -> some View {
        content
            .shadow(
                color: elevation.ambient.map(colour) ?? .clear,
                radius: elevation.ambient?.radius ?? 0,
                x: 0,
                y: elevation.ambient?.yOffset ?? 0
            )
            .shadow(
                color: elevation.contact.map(colour) ?? .clear,
                radius: elevation.contact?.radius ?? 0,
                x: 0,
                y: elevation.contact?.yOffset ?? 0
            )
    }
}

public extension View {
    func lumiiElevation(_ elevation: LumiiElevation) -> some View {
        modifier(LumiiElevationModifier(elevation: elevation))
    }
}
