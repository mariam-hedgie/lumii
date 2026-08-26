import SwiftUI

/// Lumii's type scale.
///
/// **One rounded family, at every size.** The confirmed direction in
/// `docs/product-decisions.md` is a single rounded face rather than a serif
/// display paired with a sans; the scale carries the editorial feeling through
/// size, weight, and tracking instead of through a change of voice.
///
/// It is set in **lowercase throughout** — that is the interface language, not a
/// styling flourish, so `eyebrow` is a small tracked-out *lowercase* label and
/// never an all-caps one. `LumiiTypeStyle` cannot enforce that on a string, so
/// `CopyStyleTests` does.
///
/// Every style is sized with `@ScaledMetric(relativeTo:)`, so a base size of
/// 40pt is a *starting* size that grows and shrinks with Dynamic Type rather
/// than a fixed one. Nothing here hard-codes a point size onto the screen.
public enum LumiiTypeStyle: String, Sendable, Hashable, CaseIterable, Identifiable {
    /// The one big editorial line. "What are we getting dressed for?"
    case display
    /// Section and screen titles.
    case title
    /// The strongest sans voice: card titles, decisive lines.
    case headline
    /// Reading text.
    case body
    /// Supporting text, reasons, captions under a garment.
    case callout
    /// The smallest legible voice: provenance, timestamps, chip text.
    case caption
    /// A small tracked-out label above a section. Editorial, used sparingly.
    case eyebrow

    public var id: String { rawValue }

    /// Base size at the default Dynamic Type setting (Large).
    public var baseSize: CGFloat {
        switch self {
        case .display: 40
        case .title: 27
        case .headline: 19
        case .body: 17
        case .callout: 15
        case .caption: 13
        case .eyebrow: 11
        }
    }

    /// The Dynamic Type ramp this style rides.
    public var textStyle: Font.TextStyle {
        switch self {
        case .display: .largeTitle
        case .title: .title
        case .headline: .headline
        case .body: .body
        case .callout: .callout
        case .caption: .caption
        case .eyebrow: .caption2
        }
    }

    public var design: Font.Design {
        switch self {
        case .display, .title, .headline, .body, .callout, .caption, .eyebrow: .rounded
        }
    }

    public var weight: Font.Weight {
        switch self {
        case .display: .semibold
        case .title: .semibold
        case .headline: .semibold
        case .body: .regular
        case .callout: .regular
        case .caption: .medium
        case .eyebrow: .semibold
        }
    }

    /// Letter-spacing at `baseSize`; scaled proportionally when type grows.
    /// Editorial display type is set tight; small tracked labels open up.
    public var tracking: CGFloat {
        switch self {
        case .display: -1.1
        case .title: -0.6
        case .headline: -0.3
        case .body: -0.1
        case .callout: 0
        case .caption: 0.1
        case .eyebrow: 1.4
        }
    }

    /// Extra leading on top of the font's own, at `baseSize`.
    public var lineSpacing: CGFloat {
        switch self {
        case .display: 0
        case .title: 1
        case .headline: 1
        case .body: 4
        case .callout: 3
        case .caption: 2
        case .eyebrow: 0
        }
    }

    public var displayName: String {
        switch self {
        case .display: "display"
        case .title: "title"
        case .headline: "headline"
        case .body: "body"
        case .callout: "callout"
        case .caption: "caption"
        case .eyebrow: "eyebrow"
        }
    }

    /// Human-readable spec, shown in the gallery.
    public var specification: String {
        "\(Int(baseSize))pt \(faceName) · \(weightName) · tracking \(String(format: "%.1f", tracking)) · scales with .\(textStyleName)"
    }

    private var faceName: String {
        switch design {
        case .rounded: "rounded"
        case .serif: "serif"
        case .monospaced: "mono"
        default: "sans"
        }
    }

    private var weightName: String {
        switch weight {
        case .semibold: "semibold"
        case .medium: "medium"
        case .bold: "bold"
        default: "regular"
        }
    }

    private var textStyleName: String {
        switch textStyle {
        case .largeTitle: "largeTitle"
        case .title: "title"
        case .headline: "headline"
        case .body: "body"
        case .callout: "callout"
        case .caption: "caption"
        case .caption2: "caption2"
        default: "body"
        }
    }
}

private struct LumiiFontModifier: ViewModifier {
    @ScaledMetric private var size: CGFloat
    private let style: LumiiTypeStyle

    init(style: LumiiTypeStyle) {
        self.style = style
        _size = ScaledMetric(wrappedValue: style.baseSize, relativeTo: style.textStyle)
    }

    func body(content: Content) -> some View {
        let scale = size / style.baseSize
        content
            .font(.system(size: size, weight: style.weight, design: style.design))
            .tracking(style.tracking * scale)
            .lineSpacing(style.lineSpacing * scale)
    }
}

public extension View {
    /// Applies a Lumii type style, including its tracking and leading.
    func lumiiFont(_ style: LumiiTypeStyle) -> some View {
        modifier(LumiiFontModifier(style: style))
    }
}
