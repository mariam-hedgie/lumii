import SwiftUI

/// Lumii's type scale.
///
/// **Two faces, chosen rather than inherited.** Until Wave 6 every size was
/// `Font.system(design: .rounded)` — SF Rounded — which reads anonymous for a
/// simple reason: it is Apple's default friendly face, so it is the voice of
/// every app that did not pick one. Lumii now sets display type in **Fraunces**,
/// a soft serif with real `SOFT` and `WONK` axes, and everything a person reads
/// in **Nunito**, a plain humanist sans that stays out of the way. This
/// supersedes the earlier "one rounded family at every size" rule in
/// `docs/ui-direction.md` and `CLAUDE.md`, both updated with it.
///
/// The serif is deliberately confined to `display` and `title`. A serif on a
/// caption under a garment is decoration; a serif on the one line that asks
/// what you are getting dressed for is a voice.
///
/// It is set in **lowercase throughout** — that is the interface language, not a
/// styling flourish, so `eyebrow` is a small tracked-out *lowercase* label and
/// never an all-caps one. `LumiiTypeStyle` cannot enforce that on a string, so
/// `CopyStyleTests` does.
///
/// Sizes ride the Dynamic Type ramp through `Font.custom(_:size:relativeTo:)`,
/// never a fixed `Font.custom(_:size:)`, which looks correct in every screenshot
/// taken at the default setting and never grows for anyone who needs it to. The
/// `@ScaledMetric` that survives exists only to derive the ratio that tracking
/// and leading are scaled by, since those are not sizes SwiftUI knows about.
///
/// If a face fails to register, every style falls back to the rounded system
/// font at the same scaled size. That is *deterministic fallback everywhere*
/// applied to type: a missing resource must cost Lumii its voice, never a screen.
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

    /// The shipped cut this style is set in.
    ///
    /// Weight comes from the cut, not from a `Font.Weight`: a custom face has
    /// only the weights that were drawn for it, and asking SwiftUI to
    /// synthesise one produces a smeared approximation.
    public var face: LumiiFontFace {
        switch self {
        case .display: .frauncesDisplay
        case .title: .frauncesTitle
        case .headline: .nunitoSemibold
        case .body: .nunitoRegular
        case .callout: .nunitoRegular
        case .caption: .nunitoMedium
        case .eyebrow: .nunitoSemibold
        }
    }

    /// The weight the fallback asks the system face for, so the hierarchy
    /// survives even when the shipped faces do not.
    public var fallbackWeight: Font.Weight {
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
    ///
    /// Fraunces is drawn with more built-in fit than SF Rounded, so the display
    /// and title lines are tracked less tightly than they were under the
    /// rounded face; the numbers were re-measured against the new cuts rather
    /// than carried over.
    public var tracking: CGFloat {
        switch self {
        case .display: -0.6
        case .title: -0.3
        case .headline: -0.2
        case .body: 0
        case .callout: 0
        case .caption: 0.1
        case .eyebrow: 1.4
        }
    }

    /// Extra leading on top of the font's own, at `baseSize`.
    ///
    /// Re-fitted for the new faces, and it had to be. These numbers were tuned
    /// against SF Rounded, which sets lines at 1.19em; Nunito sets them at
    /// 1.364em and Fraunces at 1.233em, so the old values were adding
    /// hand-leading on top of a face that already carries it. Left alone the
    /// difference was measurable, not cosmetic: the dressing session's quick
    /// strip wanted **751.7pt at AX5 against a 714pt budget**, which is the
    /// compression failure Wave 5 spent four iterations fixing.
    public var lineSpacing: CGFloat {
        switch self {
        case .display: 0
        case .title: 0
        case .headline: 0
        case .body: 1
        case .callout: 1
        case .caption: 0.5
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

    /// Which face a style actually got, once the registry has had its say.
    ///
    /// Inspectable on purpose. "It falls back gracefully" is a claim about a
    /// branch nobody can see from outside; this is the branch, named.
    public func resolution(in registry: LumiiFontRegistry = .shared) -> LumiiFontResolution {
        guard let name = registry.postScriptName(for: face) else { return .roundedSystemFallback }
        return .face(face, name)
    }

    /// The font for this style at an already-scaled size.
    ///
    /// - Parameter scaledSize: the fallback's size, worked out by the caller's
    ///   `@ScaledMetric`. The custom path does not use it — `relativeTo:` does
    ///   its own scaling off the same metrics — but the fallback has no
    ///   `relativeTo:` of its own, so it needs the number.
    public func font(scaledSize: CGFloat, in registry: LumiiFontRegistry = .shared) -> Font {
        switch resolution(in: registry) {
        case .face(_, let name):
            .custom(name, size: baseSize, relativeTo: textStyle)
        case .roundedSystemFallback:
            .system(size: scaledSize, weight: fallbackWeight, design: .rounded)
        }
    }

    /// Human-readable spec, for a diagnostic or a review note.
    public var specification: String {
        "\(Int(baseSize))pt \(face.displayName) · tracking "
        + "\(String(format: "%.1f", tracking)) · scales with .\(textStyleName)"
    }

    private var textStyleName: String {
        switch textStyle {
        case .largeTitle: "largetitle"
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

/// Which face a style resolved to, or that it could not.
public enum LumiiFontResolution: Sendable, Equatable, Hashable {
    /// The shipped cut, and the name Core Text registered it under.
    case face(LumiiFontFace, String)
    /// No shipped cut was available; the rounded system face is standing in.
    case roundedSystemFallback
}

private struct LumiiFontModifier: ViewModifier {
    @ScaledMetric private var size: CGFloat
    private let style: LumiiTypeStyle
    private let registry: LumiiFontRegistry

    init(style: LumiiTypeStyle, registry: LumiiFontRegistry) {
        self.style = style
        self.registry = registry
        _size = ScaledMetric(wrappedValue: style.baseSize, relativeTo: style.textStyle)
    }

    func body(content: Content) -> some View {
        let scale = size / style.baseSize
        content
            .font(style.font(scaledSize: size, in: registry))
            .tracking(style.tracking * scale)
            .lineSpacing(style.lineSpacing * scale)
    }
}

private struct LumiiSymbolModifier: ViewModifier {
    @ScaledMetric private var size: CGFloat
    private let weight: Font.Weight

    init(style: LumiiTypeStyle, weight: Font.Weight) {
        self.weight = weight
        _size = ScaledMetric(wrappedValue: style.baseSize, relativeTo: style.textStyle)
    }

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: weight))
    }
}

public extension View {
    /// Applies a Lumii type style, including its face, tracking, and leading.
    ///
    /// - Parameter registry: only ever passed in tests, to exercise the
    ///   fallback without deleting a file from the bundle.
    func lumiiFont(_ style: LumiiTypeStyle, registry: LumiiFontRegistry = .shared) -> some View {
        modifier(LumiiFontModifier(style: style, registry: registry))
    }

    /// Sizes an **SF Symbol** on Lumii's type scale.
    ///
    /// A symbol is not text. Routing a glyph through Fraunces or Nunito would
    /// be indirection with no payoff — neither face contains it, and the point
    /// size is the only thing a symbol takes from a font. So this deliberately
    /// resolves the system face, and takes from the type scale the one thing
    /// that matters: the size, on the same Dynamic Type ramp as the words the
    /// symbol sits beside.
    ///
    /// It exists so that "no view names a font" can be a rule rather than a
    /// preference. Before Wave 6, seventeen views reached for `.font(.caption2)`
    /// directly; with two custom faces in play that is no longer merely untidy,
    /// because a bare `.font(.caption)` on a `Text` renders in San Francisco
    /// beside Nunito.
    func lumiiSymbol(_ style: LumiiTypeStyle, weight: Font.Weight = .regular) -> some View {
        modifier(LumiiSymbolModifier(style: style, weight: weight))
    }
}
