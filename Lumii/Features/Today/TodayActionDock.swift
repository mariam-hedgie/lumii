import SwiftUI

/// The one place an action ever appears during a dressing session.
///
/// It sits directly above the composer and swaps its contents rather than its
/// position: the look's own actions, then the quick strip for a tapped piece,
/// then the swap tray. The primary action is always the trailing one, so the
/// thumb learns a single place to go.
struct TodayActionDock: View {
    @Environment(\.lumiiTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let session: TodaySession
    let onKeep: () -> Void
    let onChangeAPiece: () -> Void

    /// The dock lives in a bottom safe-area inset, which offers it the room
    /// left over rather than the room it asks for. When its content is taller
    /// than that, SwiftUI does not clip it — it *compresses* it, and the swap
    /// tray at AX5 came out with every garment truncated to an ellipsis and its
    /// rows drawn on top of one another.
    ///
    /// So the tray scrolls inside itself rather than being squeezed. The dock
    /// as a whole is left to ask for the height it needs: the canvas above it
    /// is a scroll view and can give the room up, and the actions are what a
    /// person came to the screen for.
    var body: some View {
        dockBody
            // The inset does not clip an oversized dock, it *compresses* it —
            // frames shrink while the text inside keeps drawing at full size,
            // so labels spill outside their own buttons and onto each other.
            // Refusing vertical compression makes the inset grow to the height
            // the actions actually need, and the canvas above is a scroll view
            // that can give the room up.
            .fixedSize(horizontal: false, vertical: true)
    }

    private var dockBody: some View {
        Group {
            if let layerID = session.swapTrayLayerID, let piece = session.piece(forLayerID: layerID) {
                swapTray(for: piece)
            } else if let layerID = session.inspectedLayerID, let piece = session.piece(forLayerID: layerID) {
                quickStrip(for: piece)
            } else {
                lookActions
            }
        }
        .transition(LumiiMotion.transition(.quick, reduceMotion: reduceMotion))
    }

    // MARK: - The look's own actions

    /// Side by side normally; stacked once the type is large.
    ///
    /// Two buttons sharing a row each get half the width, and at AX5 that turned
    /// "change a piece" into "chan / ge a" with the rest clipped by the
    /// composer. Stacking is the only way both keep their names.
    ///
    /// The primary action stays the **last** one either way, so the thumb still
    /// learns a single place to go — and stacked, that place is the bottom of
    /// the pair, which is nearer the thumb rather than further from it.
    private var actionPairLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: LumiiSpace.xs))
            : AnyLayout(HStackLayout(spacing: LumiiSpace.xs))
    }

    private var lookActions: some View {
        actionPairLayout {
            Button("change a piece", action: onChangeAPiece)
                .buttonStyle(.lumiiSecondary)
                .disabled(session.mostChangeableLayerID == nil)
                .frame(maxWidth: .infinity)

            Button("keep this", action: onKeep)
                .buttonStyle(.lumiiPrimary)
                .frame(maxWidth: .infinity)
        }
        .controlSize(.large)
    }

    // MARK: - Quick strip

    /// Low, non-blocking, and about one piece: what it is, the single most
    /// useful thing to know about it tonight, and the one action worth having.
    private func quickStrip(for piece: TodaySession.WornPiece) -> some View {
        PaperSurface(elevation: .overlay, fill: .raised, cornerRadius: LumiiRadius.lg, padding: LumiiSpace.md) {
            // Scrolls at accessibility sizes for the same reason the swap tray
            // does, and it was the typeface change that made it necessary: the
            // strip needed 751.7pt at AX5 against the 714pt the composer leaves
            // it, because Nunito sets lines at 1.364em where SF Rounded set
            // them at 1.19em. Re-fitting the scale's leading recovered 15pt of
            // that; the remaining 22pt is the face, and no amount of tuning
            // makes a garment name plus an uncertainty sentence plus two
            // buttons fit an accessibility screen.
            //
            // A bottom `safeAreaInset` does not clip an oversized child, it
            // *compresses* it: frames shrink while text keeps drawing at full
            // size, so labels spill out of their own buttons and onto each
            // other. Scrolling is what stops that, and it is what the tray next
            // door already does.
            ScrollView(.vertical) {
                quickStripContent(for: piece)
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: dynamicTypeSize.isAccessibilitySize ? 360 : nil)
        }
    }

    private func quickStripContent(for piece: TodaySession.WornPiece) -> some View {
        VStack(alignment: .leading, spacing: LumiiSpace.sm) {
            VStack(alignment: .leading, spacing: LumiiSpace.hair) {
                Text(piece.label)
                    .lumiiFont(.eyebrow)
                    .foregroundStyle(theme.textTertiary)
                Text(piece.item.name)
                    .lumiiFont(.headline)
                    .foregroundStyle(theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)

            factLabel(for: piece)

            actionPairLayout {
                Button("close") { session.dismissInspector() }
                    .buttonStyle(.lumiiSecondary)

                Button("swap") { session.openSwapTray(forLayerID: piece.layerID) }
                    .buttonStyle(.lumiiPrimary)
                    .disabled(!piece.canSwap)
            }
        }
    }

    @ViewBuilder
    private func factLabel(for piece: TodaySession.WornPiece) -> some View {
        if let fact = piece.fact {
            switch fact.ground {
            case .userConfirmed:
                UncertaintyLabel(claim: fact.text, confidence: .stated, source: .youTold, layout: .inline)
            case .rule(let name):
                UncertaintyLabel(claim: fact.text, confidence: .likely, source: .rule(name), layout: .inline)
            case .derived(let detail, let confidence):
                UncertaintyLabel(
                    claim: fact.text,
                    confidence: Self.confidence(confidence),
                    source: .rule(detail),
                    layout: .inline
                )
            }
        } else {
            UncertaintyLabel(
                claim: "nothing about tonight changes how this piece behaves.",
                confidence: .unknown,
                source: .nothingYet(needs: "a fit note would give lumii something to say"),
                layout: .inline
            )
        }
    }

    private static func confidence(_ confidence: Confidence) -> LumiiConfidence {
        switch confidence {
        case .certain: .stated
        case .high: .likely
        case .medium, .low: .possible
        case .unknown: .unknown
        }
    }

    // MARK: - Swap tray

    /// A few credible replacements, never the closet. Choosing one previews it
    /// on the canvas immediately; the look itself is untouched until Keep.
    private func swapTray(for piece: TodaySession.WornPiece) -> some View {
        PaperSurface(elevation: .overlay, fill: .raised, cornerRadius: LumiiRadius.lg, padding: LumiiSpace.md) {
            // The tray is the tallest thing the dock ever shows — a header, up
            // to three named options, and its own actions. At accessibility
            // sizes that is more than the strip can hold, so it scrolls inside
            // itself instead of compressing its rows onto one another.
            ScrollView(.vertical) {
                trayContent(for: piece)
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: dynamicTypeSize.isAccessibilitySize ? 360 : nil)
        }
    }

    private func trayContent(for piece: TodaySession.WornPiece) -> some View {
        VStack(alignment: .leading, spacing: LumiiSpace.sm) {
                if let preview = session.preview, preview.layerID == piece.layerID {
                    VStack(alignment: .leading, spacing: LumiiSpace.hair) {
                        Text("preview: \(preview.incoming.name)")
                            .lumiiFont(.headline)
                            .foregroundStyle(theme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("\(preview.reason). \(preview.previous.name) is one tap away.")
                            .lumiiFont(.caption)
                            .foregroundStyle(theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } else {
                    VStack(alignment: .leading, spacing: LumiiSpace.hair) {
                        Text("change \(piece.label)")
                            .lumiiFont(.headline)
                            .foregroundStyle(theme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("a few that work here. tap one to see it on.")
                            .lumiiFont(.caption)
                            .foregroundStyle(theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }

                if session.preview?.layerID != piece.layerID {
                    let options = Array(session.swapOptions(forLayerID: piece.layerID).prefix(3))
                    if options.isEmpty {
                        Text("nothing else in your closet does this job today.")
                            .lumiiFont(.callout)
                            .foregroundStyle(theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        VStack(spacing: LumiiSpace.xxs) { ForEach(options) { option in optionRow(option, layerID: piece.layerID) } }
                    }
                }

            trayActions(for: piece)
        }
    }

    private func optionRow(_ option: TodaySession.SwapOption, layerID: UUID) -> some View {
        Button {
            session.startPreview(of: option, forLayerID: layerID)
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: LumiiSpace.xs) {
                VStack(alignment: .leading, spacing: LumiiSpace.hair) {
                    // Both wrap. This is the one place Lumii asks someone to
                    // choose between garments by name, and under vertical
                    // compression these were truncating to "Soft pink…" over
                    // "White lac…" and drawing on top of each other. A choice
                    // between two ellipses is not a choice.
                    Text(option.item.name)
                        .lumiiFont(.body)
                        .foregroundStyle(theme.textPrimary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(option.reason)
                        .lumiiFont(.caption)
                        .foregroundStyle(theme.textSecondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: LumiiSpace.xs)
                Image(systemName: "arrow.right")
                    .lumiiSymbol(.caption, weight: .semibold)
                    .foregroundStyle(theme.accentInk)
            }
            .frame(minHeight: LumiiSpace.minimumTouchTarget)
            .padding(.horizontal, LumiiSpace.sm)
            .padding(.vertical, LumiiSpace.xs)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: LumiiRadius.sm, style: .continuous)
                    .fill(theme.surface)
            }
            .overlay {
                RoundedRectangle(cornerRadius: LumiiRadius.sm, style: .continuous)
                    .strokeBorder(theme.separator, lineWidth: 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: LumiiRadius.sm, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(option.item.name), \(option.reason)")
        .accessibilityHint("previews this piece on the look")
    }

    @ViewBuilder
    private func trayActions(for piece: TodaySession.WornPiece) -> some View {
        if session.preview?.layerID == piece.layerID {
            actionPairLayout {
                Button("undo preview") { session.undoPreview() }
                    .buttonStyle(.lumiiSecondary)

                Button("keep the change") { session.keepPreview() }
                    .buttonStyle(.lumiiPrimary)
            }
        } else {
            HStack(spacing: LumiiSpace.xs) {
                Button("back to the look") { session.dismissInspector() }
                    .buttonStyle(.lumiiSecondary)
            }
        }
    }
}
