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

    let session: TodaySession
    let onKeep: () -> Void
    let onChangeAPiece: () -> Void

    var body: some View {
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

    private var lookActions: some View {
        HStack(spacing: LumiiSpace.xs) {
            Button("Change a piece", action: onChangeAPiece)
                .buttonStyle(.lumiiSecondary)
                .disabled(session.mostChangeableLayerID == nil)
                .frame(maxWidth: .infinity)

            Button("Keep this", action: onKeep)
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
            VStack(alignment: .leading, spacing: LumiiSpace.sm) {
                VStack(alignment: .leading, spacing: LumiiSpace.hair) {
                    Text(piece.label)
                        .lumiiFont(.eyebrow)
                        .foregroundStyle(theme.textTertiary)
                    Text(piece.item.name)
                        .lumiiFont(.headline)
                        .foregroundStyle(theme.textPrimary)
                }
                .accessibilityElement(children: .combine)

                factLabel(for: piece)

                HStack(spacing: LumiiSpace.xs) {
                    Button("Close") { session.dismissInspector() }
                        .buttonStyle(.lumiiSecondary)

                    Button("Swap") { session.openSwapTray(forLayerID: piece.layerID) }
                        .buttonStyle(.lumiiPrimary)
                        .disabled(!piece.canSwap)
                }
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
                claim: "Nothing about tonight changes how this piece behaves.",
                confidence: .unknown,
                source: .nothingYet(needs: "a fit note would give Lumii something to say"),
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
            VStack(alignment: .leading, spacing: LumiiSpace.sm) {
                if let preview = session.preview, preview.layerID == piece.layerID {
                    VStack(alignment: .leading, spacing: LumiiSpace.hair) {
                        Text("Preview: \(preview.incoming.name)")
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
                        Text("Change \(piece.label)")
                            .lumiiFont(.headline)
                            .foregroundStyle(theme.textPrimary)
                        Text("A few that work here. Tap one to see it on.")
                            .lumiiFont(.caption)
                            .foregroundStyle(theme.textSecondary)
                    }
                    .accessibilityElement(children: .combine)
                }

                if session.preview?.layerID != piece.layerID {
                    let options = Array(session.swapOptions(forLayerID: piece.layerID).prefix(3))
                    if options.isEmpty {
                        Text("Nothing else in your closet does this job today.")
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
    }

    private func optionRow(_ option: TodaySession.SwapOption, layerID: UUID) -> some View {
        Button {
            session.startPreview(of: option, forLayerID: layerID)
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: LumiiSpace.xs) {
                VStack(alignment: .leading, spacing: LumiiSpace.hair) {
                    Text(option.item.name)
                        .lumiiFont(.body)
                        .foregroundStyle(theme.textPrimary)
                        .multilineTextAlignment(.leading)
                    Text(option.reason)
                        .lumiiFont(.caption)
                        .foregroundStyle(theme.textSecondary)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: LumiiSpace.xs)
                Image(systemName: "arrow.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(theme.accentColor)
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
        .accessibilityHint("Previews this piece on the look")
    }

    @ViewBuilder
    private func trayActions(for piece: TodaySession.WornPiece) -> some View {
        if session.preview?.layerID == piece.layerID {
            HStack(spacing: LumiiSpace.xs) {
                Button("Undo preview") { session.undoPreview() }
                    .buttonStyle(.lumiiSecondary)

                Button("Keep the change") { session.keepPreview() }
                    .buttonStyle(.lumiiPrimary)
            }
        } else {
            HStack(spacing: LumiiSpace.xs) {
                Button("Back to the look") { session.dismissInspector() }
                    .buttonStyle(.lumiiSecondary)
            }
        }
    }
}
