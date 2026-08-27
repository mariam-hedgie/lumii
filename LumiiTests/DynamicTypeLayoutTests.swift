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

    // MARK: - The dock, in each of the states it swaps through

    /// The screens above are measured at rest. The dressing session's dock is
    /// not a screen — it is four layouts that replace each other in the same
    /// strip above the composer, and none of them exists until a person has
    /// asked for a look and tapped a piece.
    ///
    /// Measuring only the resting screens is exactly how the swap tray reached
    /// AX5 with every garment truncated to an ellipsis and its rows drawn on
    /// top of one another. The tray is the one place Lumii asks someone to
    /// choose between garments by name, and it was offering a choice between
    /// two ellipses.
    ///
    /// **Each state is measured at the moment it exists.** An earlier attempt
    /// built all four views into an array first and measured them afterwards;
    /// they all captured the same `TodaySession` by reference, so by the time
    /// anything was measured every one of them rendered the final state and all
    /// four returned an identical number. That looked like the content-size
    /// trait failing to propagate. It was not — the trait propagates fine, as
    /// the numbers below show.
    private func withEachDockState(
        _ inspect: (String, AnyView) throws -> Void
    ) async throws {
        let model = LumiiAppModel.preview()
        model.loadIfNeeded()

        let session = TodaySession()
        await session.submit(
            "dinner after class",
            using: TodaySession.Dependencies(
                intelligence: DeterministicStyleIntelligence(),
                engine: StyleRecommendationEngine(),
                closet: LumiiSampleCloset.items
            )
        )
        let layerID = try XCTUnwrap(session.mostChangeableLayerID, "the sample closet offers no swappable layer")

        func dock() -> AnyView {
            AnyView(
                TodayActionDock(session: session, onKeep: {}, onChangeAPiece: {})
                    .environment(model)
                    .lumiiTheme(model.theme)
                    .padding(.horizontal, LumiiSpace.screenMargin)
            )
        }

        try inspect("dock — look actions", dock())
        session.inspect(layerID: layerID)
        try inspect("dock — quick strip", dock())
        session.openSwapTray(forLayerID: layerID)
        try inspect("dock — swap tray", dock())
        if let option = session.swapOptions(forLayerID: layerID).first {
            _ = session.startPreview(of: option, forLayerID: layerID)
            try inspect("dock — preview", dock())
        }
    }

    /// The composer sits below the dock and is always on screen. Measured from
    /// the AX5 review screenshots, it occupies roughly 160pt with its padding.
    /// A dock taller than what is left is a dock the safe-area inset will
    /// compress — and compression is not clipping: frames shrink while the text
    /// inside keeps drawing at full size, so labels spill outside their own
    /// buttons and onto each other. That is the exact failure this guards.
    private var roomTheDockCanHave: CGFloat { phoneHeight - 160 }

    func testEveryDockStateFitsTheRoomItIsGivenAtAX5() async throws {
        try await withEachDockState { name, state in
            let measured = self.layout(state, at: self.ax5)
            XCTAssertLessThanOrEqual(
                measured.required.width, self.phoneWidth + 0.5,
                "\(name) asks for \(measured.required.width)pt of width at AX5"
            )
            XCTAssertLessThanOrEqual(
                measured.required.height, self.roomTheDockCanHave,
                """
                \(name) needs \(Int(measured.required.height))pt of height at AX5 but only \
                \(Int(self.roomTheDockCanHave))pt is left above the composer, so the inset \
                will compress it and its labels will spill out of their buttons
                """
            )
        }
    }

    func testNothingInTheDockIsLaidOutBeyondTheEdgeOfThePhoneAtAX5() async throws {
        try await withEachDockState { name, state in
            let measured = self.layout(state, at: self.ax5)
            XCTAssertTrue(
                measured.overflowing.isEmpty,
                "\(name) lays views out past the edge at AX5: \(measured.overflowing)"
            )
        }
    }

    /// Proof that the harness is measuring the app and not itself: if the dock
    /// did not respond to type size, the bound above would pass for the wrong
    /// reason and guard nothing.
    func testTheDockActuallyGrowsWithTypeSize() async throws {
        try await withEachDockState { name, state in
            let standard = self.layout(state, at: .large)
            let large = self.layout(state, at: self.ax5)
            XCTAssertGreaterThan(
                large.required.height, standard.required.height,
                "\(name) is the same height at AX5 as at the default size, so its type is not scaling"
            )
        }
    }
}
