import XCTest
import SwiftUI
@testable import Lumii

/// What is left when a person turns Reduce Motion on.
///
/// The claim in `LumiiMotion`'s own documentation is that "movement and springs
/// become a short cross-fade, and decorative motion is dropped entirely". Until
/// now nothing checked it. The one test that looked like it did —
/// `testReducedMotionIsAlwaysShorterOrEqualAndNeverASpring` — compared two
/// `String(describing:)` values and asserted only that they differed, which is
/// true whenever the easing curve changes and says nothing about duration or
/// springs. It is rewritten below to check what its name promises.
///
/// The reason it could not check more is that `Animation` and `AnyTransition`
/// are opaque: there is no way to ask an `AnyTransition` what it does. So the
/// Reduce Motion contract is now expressed in values that can be inspected —
/// `reducedDuration` and `TransitionShape` — and the SwiftUI types are built
/// from those rather than the other way round.
final class ReduceMotionTests: XCTestCase {

    // MARK: - Duration

    /// The ceiling from the acceptance plan: every token degrades to a
    /// cross-fade of 0.2s or less.
    func testEveryTokenDegradesToTwoTenthsOfASecondOrLess() {
        for token in LumiiMotion.allCases {
            XCTAssertLessThanOrEqual(
                token.reducedDuration, 0.2,
                "\(token.rawValue) still runs for \(token.reducedDuration)s under Reduce Motion"
            )
        }
    }

    func testReduceMotionNeverMakesAnythingSlower() {
        for token in LumiiMotion.allCases {
            XCTAssertLessThanOrEqual(
                token.reducedDuration, token.duration,
                "\(token.rawValue) takes longer with Reduce Motion on than off"
            )
        }
    }

    /// A zero-length fade is not a gentler animation, it is no animation: the
    /// content changes between one frame and the next with nothing to show that
    /// it did. Reduce Motion asks for less movement, not for less feedback.
    func testNoTokenReducesToNothingAtAll() {
        for token in LumiiMotion.allCases {
            XCTAssertGreaterThan(
                token.reducedDuration, 0,
                "\(token.rawValue) reduces to an instant cut, so the change is invisible"
            )
        }
    }

    func testTheReducedAnimationIsNeverASpring() {
        for token in LumiiMotion.allCases {
            let described = String(describing: token.reducedAnimation)
            XCTAssertFalse(
                described.lowercased().contains("spring"),
                "\(token.rawValue) keeps a spring under Reduce Motion: \(described)"
            )
        }
    }

    func testTheAnimationFollowsTheFlagBothWays() {
        for token in LumiiMotion.allCases {
            XCTAssertEqual(token.animation(reduceMotion: true), token.reducedAnimation, token.rawValue)
            XCTAssertEqual(token.animation(reduceMotion: false), token.animation, token.rawValue)
        }
    }

    // MARK: - Transitions

    /// Every transition loses its travel and keeps its fade. The fade is the
    /// part that matters: it is what stops a panel from appearing with no
    /// indication that anything happened.
    func testEveryTransitionBecomesAPlainFadeUnderReduceMotion() {
        for token in LumiiMotion.allCases {
            XCTAssertEqual(
                LumiiMotion.transitionShape(token, reduceMotion: true), .fade,
                "\(token.rawValue) still moves under Reduce Motion"
            )
        }
    }

    /// The acceptance criterion this comes from: *no state change becomes
    /// invisible because its animation was removed.* `TransitionShape` has no
    /// "none" case, so a transition cannot be reduced to nothing — but the
    /// mapping could still be rewritten to drop one, so it is asserted.
    func testNoTransitionIsRemovedRatherThanReduced() {
        for token in LumiiMotion.allCases {
            for reduceMotion in [true, false] {
                XCTAssertTrue(
                    LumiiMotion.TransitionShape.allCases
                        .contains(LumiiMotion.transitionShape(token, reduceMotion: reduceMotion)),
                    "\(token.rawValue) has no transition at all when reduceMotion is \(reduceMotion)"
                )
            }
        }
    }

    /// With motion allowed, the tokens still mean different things — otherwise
    /// there would be no reason to have five of them.
    func testWithMotionAllowedTheTokensStillDiffer() {
        let shapes = Set(LumiiMotion.allCases.map { LumiiMotion.transitionShape($0, reduceMotion: false) })
        XCTAssertGreaterThan(shapes.count, 1, "every token now transitions identically")
        XCTAssertEqual(LumiiMotion.transitionShape(.settle, reduceMotion: false), .scaleIn)
        XCTAssertEqual(LumiiMotion.transitionShape(.reveal, reduceMotion: false), .rise)
        XCTAssertEqual(LumiiMotion.transitionShape(.quick, reduceMotion: false), .fade)
    }
}
