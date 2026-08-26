import XCTest
import SwiftUI
@testable import Lumii

/// Dynamic Type, observed rather than asserted.
///
/// Lumii's type scales through `@ScaledMetric` and `lumiiFont`, and that has
/// been true since Wave 1 — but nobody had ever measured a screen at an
/// accessibility size, so "it scales" was a claim about the code rather than
/// about the layout. This suite lays each screen out for real, in a real
/// `UIWindow`, at AX5, and measures what comes back.
///
/// It is deliberately **not** a snapshot test. Snapshots fail on every
/// intentional design change and teach people to re-record them, which turns a
/// test into a rubber stamp. These assertions are about layout *behaviour*: a
/// screen must fit the width of the phone it is on, and larger type must make
/// content taller rather than making it disappear.
@MainActor
final class DynamicTypeLayoutTests: XCTestCase {

    /// iPhone 17 Pro portrait, the destination the build is verified on.
    private let phoneWidth: CGFloat = 402
    private let phoneHeight: CGFloat = 874

    /// The largest size a person can choose. If a screen survives this, it
    /// survives every size below it.
    private let ax5 = UIContentSizeCategory.accessibilityExtraExtraExtraLarge

    // MARK: - Harness

    private struct Layout {
        /// The size the screen asks for when offered the phone's width.
        let required: CGSize
        /// How tall the screen's content actually is once laid out.
        ///
        /// `sizeThatFits` is the honest answer for a `ScrollView`-based screen,
        /// but a `List` is a `UICollectionView` that reports a fixed intrinsic
        /// height and keeps its real extent in `contentSize`. Taking the larger
        /// of the two measures both kinds of screen without special-casing any
        /// screen by name.
        let contentHeight: CGFloat
        /// Views laid out beyond the phone's edges, excluding the contents of
        /// scroll views that are legitimately scrollable in that direction.
        let overflowing: [String]
    }

    private func layout(
        _ view: some View,
        at category: UIContentSizeCategory,
        width: CGFloat? = nil
    ) -> Layout {
        let width = width ?? phoneWidth
        let host = UIHostingController(rootView: view)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: width, height: phoneHeight))
        window.rootViewController = host
        window.makeKeyAndVisible()
        host.traitOverrides.preferredContentSizeCategory = category
        host.view.frame = window.bounds
        host.view.setNeedsLayout()
        host.view.layoutIfNeeded()

        let required = host.sizeThatFits(
            in: CGSize(width: width, height: CGFloat.greatestFiniteMagnitude)
        )

        var overflowing: [String] = []
        var scrolledContentHeight: CGFloat = 0
        func walk(_ candidate: UIView, insideHorizontalScroll: Bool) {
            let frame = candidate.convert(candidate.bounds, to: host.view)
            if let scroll = candidate as? UIScrollView {
                scrolledContentHeight = max(scrolledContentHeight, scroll.contentSize.height)
            }
            // A section background is chrome: it is painted behind rounded rows
            // and deliberately bleeds past the inset, it holds no text, and it
            // cannot cut anything off. The claim here is about content being
            // clipped, so decoration is outside it.
            let isDecoration = String(describing: type(of: candidate)).contains("DecorationView")
            if !insideHorizontalScroll, !isDecoration,
               frame.maxX > width + 0.5 || frame.minX < -0.5 {
                overflowing.append("\(type(of: candidate)) at \(frame.integral)")
            }
            // A horizontal scroll view's content is *meant* to be wider than the
            // screen — that is what makes it scrollable. Its subtree is not
            // overflow, so it is not counted as any.
            let scrollsHorizontally = (candidate as? UIScrollView)
                .map { $0.contentSize.width > $0.bounds.width + 0.5 } ?? false
            for subview in candidate.subviews {
                walk(subview, insideHorizontalScroll: insideHorizontalScroll || scrollsHorizontally)
            }
        }
        walk(host.view, insideHorizontalScroll: false)

        return Layout(
            required: required,
            contentHeight: max(required.height, scrolledContentHeight),
            overflowing: overflowing
        )
    }

    /// Every screen a person can reach from the menu, wired to the sample
    /// closet so each has real content to lay out rather than an empty state.
    private func screens() -> [(String, AnyView)] {
        let model = LumiiAppModel.preview()
        model.loadIfNeeded()
        func dressed(_ view: some View) -> AnyView {
            AnyView(view.environment(model).lumiiTheme(model.theme))
        }
        return [
            ("today", dressed(TodayView())),
            ("closet", dressed(ClosetView())),
            ("search", dressed(SearchView())),
            ("lookbook", dressed(LookbookView())),
            ("memory", dressed(SavedLookHistoryView())),
            ("settings", dressed(SettingsView()))
        ]
    }

    // MARK: - No screen asks for more width than the phone has

    /// The acceptance criterion this comes from: *no horizontal scrolling of
    /// body text*. A screen offered 402pt that answers "I need 715pt" has told
    /// you it is going to be cut off, whatever it looks like at default size.
    func testNoScreenNeedsMoreWidthThanThePhoneHasAtAX5() {
        for (name, screen) in screens() {
            let measured = layout(screen, at: ax5)
            XCTAssertLessThanOrEqual(
                measured.required.width, phoneWidth + 0.5,
                """
                the \(name) screen asks for \(measured.required.width)pt of width \
                on a \(phoneWidth)pt phone at AX5, so its content is cut off
                """
            )
        }
    }

    /// The same claim, one level down: nothing is actually laid out past the
    /// edge of the phone. `sizeThatFits` reports the intent; this reports the
    /// result, so a screen cannot satisfy one and fail the other silently.
    func testNothingIsLaidOutBeyondTheEdgeOfThePhoneAtAX5() {
        for (name, screen) in screens() {
            let measured = layout(screen, at: ax5)
            XCTAssertTrue(
                measured.overflowing.isEmpty,
                "the \(name) screen lays views out past the edge at AX5: \(measured.overflowing)"
            )
        }
    }

    // MARK: - Larger type actually reaches the screen

    /// If a screen measures the same at AX5 as it does at the default size, its
    /// type is not scaling — which is exactly the thing this wave exists to
    /// stop asserting without looking.
    func testLargerTypeMakesScreensTallerRatherThanDroppingContent() {
        for (name, screen) in screens() {
            let standard = layout(screen, at: .large)
            let large = layout(screen, at: ax5)
            XCTAssertGreaterThan(
                large.contentHeight, standard.contentHeight,
                "the \(name) screen is the same height at AX5 as at the default size, so its type is not scaling"
            )
        }
    }
}
