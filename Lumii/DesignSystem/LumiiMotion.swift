import SwiftUI

/// Motion tokens.
///
/// The rule from `ui-direction.md`: motion clarifies state or creates a quiet
/// moment of delight — it never delays a rushed decision. So the scale tops out
/// well under half a second, and anything on the critical path to "here's the
/// move" uses `.immediate` or `.quick`.
///
/// Every token respects `accessibilityReduceMotion`: with Reduce Motion on,
/// movement and springs become a short cross-fade, and decorative motion is
/// dropped entirely.
public enum LumiiMotion: String, Sendable, Hashable, CaseIterable, Identifiable {

    /// 0.12s — a press, a toggle. Feedback, not animation.
    case immediate
    /// 0.20s — a chip selecting, a value changing in place.
    case quick
    /// 0.30s — the default: a panel opening, content swapping.
    case standard
    /// 0.42s, springy — a garment settling onto the look or into the closet.
    case settle
    /// 0.45s — a considered reveal, e.g. the profile recognition moment.
    /// Never gate a decision behind this one.
    case reveal

    public var id: String { rawValue }

    public var duration: Double {
        switch self {
        case .immediate: 0.12
        case .quick: 0.20
        case .standard: 0.30
        case .settle: 0.42
        case .reveal: 0.45
        }
    }

    public var displayName: String {
        switch self {
        case .immediate: "immediate"
        case .quick: "quick"
        case .standard: "standard"
        case .settle: "settle"
        case .reveal: "reveal"
        }
    }

    public var usage: String {
        switch self {
        case .immediate: "press feedback, toggles"
        case .quick: "selection, in-place value changes"
        case .standard: "panels, content swaps"
        case .settle: "a garment landing on the look"
        case .reveal: "recognition moments only"
        }
    }

    public var curveName: String {
        switch self {
        case .immediate: "easeOut"
        case .quick: "easeOut"
        case .standard: "easeInOut"
        case .settle: "spring(0.42, damping 0.82)"
        case .reveal: "easeOut"
        }
    }

    /// The animation with motion. Prefer `View.lumiiAnimation(_:value:)`, which
    /// applies the Reduce Motion substitution for you.
    public var animation: Animation {
        switch self {
        case .immediate: .easeOut(duration: duration)
        case .quick: .easeOut(duration: duration)
        case .standard: .easeInOut(duration: duration)
        case .settle: .spring(response: duration, dampingFraction: 0.82)
        case .reveal: .easeOut(duration: duration)
        }
    }

    /// How long the token runs once Reduce Motion has taken the travel out.
    ///
    /// Held to 0.2s, and never zero. A zero-length fade is not a gentler
    /// animation — it is no animation, with the content changing between one
    /// frame and the next and nothing to show that it did. Reduce Motion asks
    /// for less movement, not for less feedback.
    public var reducedDuration: Double { min(duration, 0.2) }

    /// The Reduce Motion substitute: same timing intent, no travel or bounce.
    public var reducedAnimation: Animation {
        .easeInOut(duration: reducedDuration)
    }

    public func animation(reduceMotion: Bool) -> Animation {
        reduceMotion ? reducedAnimation : animation
    }

    /// What a transition actually does, in a value that can be inspected.
    ///
    /// `AnyTransition` is opaque: nothing can ask one whether it moves, scales,
    /// or fades, which is why Lumii's Reduce Motion behaviour went four waves
    /// without a test that could see it. The shape is the contract; the
    /// `AnyTransition` below is built from it.
    ///
    /// There is deliberately **no** `none` case. A transition that reduces to
    /// nothing makes the state change invisible, and the type should not be
    /// able to express that.
    public enum TransitionShape: String, Sendable, Hashable, CaseIterable {
        /// Opacity only. What every token becomes under Reduce Motion.
        case fade
        /// Rises from the bottom edge as it fades in.
        case rise
        /// Settles in from slightly smaller as it fades in.
        case scaleIn
    }

    /// The shape a token transitions with, given the person's Reduce Motion
    /// setting. Travel is what Reduce Motion removes; the fade always stays.
    public static func transitionShape(_ token: LumiiMotion, reduceMotion: Bool) -> TransitionShape {
        guard !reduceMotion else { return .fade }
        switch token {
        case .settle: return .scaleIn
        case .reveal, .standard: return .rise
        case .quick, .immediate: return .fade
        }
    }

    /// Transitions Lumii uses. All of them degrade to a plain opacity fade.
    public static func transition(_ token: LumiiMotion, reduceMotion: Bool) -> AnyTransition {
        switch transitionShape(token, reduceMotion: reduceMotion) {
        case .fade:
            return .opacity
        case .rise:
            return .move(edge: .bottom).combined(with: .opacity)
        case .scaleIn:
            return .scale(scale: 0.96).combined(with: .opacity)
        }
    }
}

private struct LumiiAnimationModifier<V: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let token: LumiiMotion
    let value: V

    func body(content: Content) -> some View {
        content.animation(token.animation(reduceMotion: reduceMotion), value: value)
    }
}

public extension View {
    /// Animates `value` changes with a Lumii motion token, honouring
    /// Reduce Motion automatically.
    func lumiiAnimation<V: Equatable>(_ token: LumiiMotion, value: V) -> some View {
        modifier(LumiiAnimationModifier(token: token, value: value))
    }
}
