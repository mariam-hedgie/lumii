import SwiftUI

/// Lumii's home.
///
/// At rest it holds one question and one place to answer it — no weather card,
/// no feed, no dashboard. A submitted request turns the *same* screen into a
/// dressing session rather than pushing a chat transcript, which is the whole
/// claim of `first-screen-flow.md`.
public struct TodayView: View {
    @Environment(LumiiAppModel.self) private var model
    @Environment(\.lumiiTheme) private var theme
    @Environment(\.lumiiNavigate) private var navigate
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var session = TodaySession()
    @State private var requestText = ""
    @FocusState private var isComposerFocused: Bool

    public init() {}

    // MARK: - Body

    public var body: some View {
        ZStack(alignment: .top) {
            theme.ground.ignoresSafeArea()

            VStack(spacing: 0) {
                topBar
                scrollingContent
                bottomDock
            }
        }
        .lumiiAnimation(.standard, value: session.phase)
        .lumiiAnimation(.quick, value: session.inspectedLayerID)
        .lumiiAnimation(.quick, value: session.preview)
        .task { model.loadIfNeeded() }
    }

    // MARK: - Top safe area

    /// One quiet control, and the honest count of what the user has added.
    /// Deliberately not a navigation bar: no title, no chrome, no back chevron.
    private var topBar: some View {
        HStack(alignment: .center, spacing: LumiiSpace.sm) {
            Button {
                isComposerFocused = false
                navigate(.menu)
            } label: {
                HStack(spacing: LumiiSpace.xs) {
                    Image(systemName: "line.3.horizontal")
                        .lumiiSymbol(.callout, weight: .medium)
                    Text("lumii")
                        .lumiiFont(.headline)
                }
                .foregroundStyle(theme.textSecondary)
                .frame(minWidth: LumiiSpace.minimumTouchTarget, minHeight: LumiiSpace.minimumTouchTarget, alignment: .leading)
                .contentShape(Rectangle())
            }
            .accessibilityLabel("open menu")
            .accessibilityIdentifier("Open menu")
            .accessibilityHint("your closet, lookbooks, search and settings")

            Spacer(minLength: LumiiSpace.xs)

            if model.personalPieces.count > 0 {
                Text(personalPieceCount)
                    .lumiiFont(.caption)
                    .foregroundStyle(theme.textTertiary)
                    .accessibilityIdentifier("Personal piece count")
            }
        }
        .padding(.horizontal, LumiiSpace.screenMargin)
        .padding(.top, LumiiSpace.xs)
    }

    private var personalPieceCount: String {
        let count = model.personalPieces.count
        return count == 1 ? "1 personal piece" : "\(count) personal pieces"
    }

    // MARK: - Content

    private var scrollingContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: LumiiSpace.lg) {
                switch session.phase {
                case .resting, .thinking, .clue:
                    restingContent
                case .gaps:
                    gapContent
                case .look:
                    sessionContent
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, LumiiSpace.screenMargin)
            .padding(.top, LumiiSpace.lg)
            .padding(.bottom, LumiiSpace.xl)
        }
        .scrollDismissesKeyboard(.interactively)
        .frame(maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture { session.dismissInspector() }
    }

    // MARK: Resting

    @ViewBuilder
    private var restingContent: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.md) {
            Spacer(minLength: LumiiSpace.xl)

            Text(restingPrompt)
                .lumiiFont(.display)
                .foregroundStyle(theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            if case .clue(let clue) = session.phase {
                VStack(alignment: .leading, spacing: LumiiSpace.xs) {
                    Text(clue.headline)
                        .lumiiFont(.headline)
                        .foregroundStyle(theme.accentInk)
                    Text(clue.detail)
                        .lumiiFont(.callout)
                        .foregroundStyle(theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .transition(LumiiMotion.transition(.quick, reduceMotion: reduceMotion))
            }

            if session.thinkingLooksSlow {
                HStack(spacing: LumiiSpace.xs) {
                    ProgressView().controlSize(.small)
                    Text("reading what you wrote, on your device.")
                        .lumiiFont(.callout)
                        .foregroundStyle(theme.textSecondary)
                }
                .accessibilityElement(children: .combine)
            }

            if let parkedNote = session.parkedNote {
                Text(parkedNote)
                    .lumiiFont(.callout)
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let problem = model.storageProblem {
                Text(problem)
                    .lumiiFont(.caption)
                    .foregroundStyle(theme.caution)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// The invitation earns familiarity gradually — it never assumes a plan.
    private var restingPrompt: String {
        let keptSomethingToday = model.savedOutfits.contains {
            Calendar.current.isDateInToday($0.savedAt)
        }
        return keptSomethingToday ? "what else does today need?" : "what are we getting dressed for?"
    }

    // MARK: Gaps

    @ViewBuilder
    private var gapContent: some View {
        if let gap = session.nextNeededPiece {
            VStack(alignment: .leading, spacing: LumiiSpace.md) {
                Text("one thing missing")
                    .lumiiFont(.eyebrow)
                    .foregroundStyle(theme.textTertiary)

                Text(gap.request)
                    .lumiiFont(.title)
                    .foregroundStyle(theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                Text("lumii asks for one piece at a time, and only the piece this look actually needs.")
                    .lumiiFont(.callout)
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(alignment: .leading, spacing: LumiiSpace.xs) {
                    Button("add \(gap.label)") {
                        navigate(.closet)
                    }
                    .buttonStyle(.lumiiPrimary)

                    Button("try the sample closet") {
                        model.replaceCloset(with: LumiiSampleCloset.items)
                        submit()
                    }
                    .buttonStyle(.lumiiSecondary)

                    Button("save this for later") {
                        session.saveForLater()
                    }
                    .buttonStyle(.lumiiSecondary)
                }
                .padding(.top, LumiiSpace.xs)
            }
        }
    }

    // MARK: Dressing session

    @ViewBuilder
    private var sessionContent: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.lg) {
            VStack(alignment: .leading, spacing: LumiiSpace.xs) {
                Text("your first idea")
                    .lumiiFont(.eyebrow)
                    .foregroundStyle(theme.textTertiary)

                Text(session.lookHeadline)
                    .lumiiFont(.title)
                    .foregroundStyle(theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                Text(session.lookLine)
                    .lumiiFont(.body)
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let prompt = session.sentPrompt {
                Text("“\(prompt)”")
                    .lumiiFont(.callout)
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            TodayLookCanvas(
                pieces: session.wornPieces,
                selectedLayerID: session.inspectedLayerID,
                onSelect: { session.inspect(layerID: $0) }
            )

            if let confirmation = session.savedConfirmation {
                HStack(spacing: LumiiSpace.xs) {
                    Image(systemName: "checkmark.seal")
                        .foregroundStyle(theme.success)
                        .accessibilityHidden(true)
                    Text(confirmation)
                        .lumiiFont(.callout)
                        .foregroundStyle(theme.textPrimary)
                }
            }

            if let referenceStatus = session.referenceStatusLine {
                Text(referenceStatus)
                    .lumiiFont(.caption)
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - Bottom dock

    /// One place, every time: the contextual action row sits directly above the
    /// composer, so the primary action never moves and stays inside the thumb
    /// arc of a hand holding the phone.
    private var bottomDock: some View {
        VStack(spacing: LumiiSpace.xs) {
            if session.isSessionActive {
                VStack(spacing: LumiiSpace.xs) {
                    if session.isPreviewingReference {
                        HStack(spacing: LumiiSpace.xs) {
                            Button("undo idea") { session.undoReferencePreview() }
                                .buttonStyle(.lumiiSecondary)
                                .frame(maxWidth: .infinity)
                            Button("keep idea") { _ = session.keepReferencePreview() }
                                .buttonStyle(.lumiiPrimary)
                                .frame(maxWidth: .infinity)
                        }
                    } else if !model.references.isEmpty {
                        Menu("try a saved idea") {
                            ForEach(model.references) { reference in
                                Button(reference.note.originalText) { _ = session.previewReference(reference) }
                            }
                        }
                        .buttonStyle(.lumiiSecondary)
                        .frame(maxWidth: .infinity)
                        // Same reason as the dock below it: the bottom inset
                        // compresses rather than clips, so without this the
                        // wrapped label drew outside its own button and over
                        // the look's headline at AX5.
                        .fixedSize(horizontal: false, vertical: true)
                    }

                    TodayActionDock(
                        session: session,
                        onKeep: keepLook,
                        onChangeAPiece: { session.changeAPiece() }
                    )
                }
                .padding(.horizontal, LumiiSpace.screenMargin)
            } else if case .resting = session.phase {
                Text("try: \u{201C}dinner, but i\u{2019}ll be walking and it might rain.\u{201D}")
                    .lumiiFont(.caption)
                    .foregroundStyle(theme.textTertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, LumiiSpace.screenMargin)
            }

            composer
        }
        .padding(.bottom, LumiiSpace.xs)
        .background(theme.ground)
    }

    private var composer: some View {
        HStack(spacing: LumiiSpace.xs) {
            TextField(composerPlaceholder, text: $requestText)
                .lumiiFont(.body)
                .foregroundStyle(theme.textPrimary)
                .textInputAutocapitalization(.sentences)
                .autocorrectionDisabled(false)
                .submitLabel(.go)
                .focused($isComposerFocused)
                .onSubmit(submit)
                .accessibilityLabel("outfit request")
                .accessibilityIdentifier("Outfit request")
                .padding(.leading, LumiiSpace.sm)

            Button(action: submit) {
                Image(systemName: "arrow.up")
                    .lumiiSymbol(.headline, weight: .semibold)
                    .foregroundStyle(theme.onAccentFill)
                    .frame(width: LumiiSpace.minimumTouchTarget, height: LumiiSpace.minimumTouchTarget)
                    .background(theme.accentFill, in: Circle())
            }
            .accessibilityLabel("find an outfit")
            .accessibilityIdentifier("Find an outfit")
        }
        .padding(LumiiSpace.xxs)
        .background {
            Capsule(style: .continuous).fill(theme.sunken)
        }
        .overlay {
            Capsule(style: .continuous).strokeBorder(isComposerFocused ? theme.accentEdge : theme.separator, lineWidth: 1)
        }
        .lumiiElevation(isComposerFocused ? .lifted : .flat)
        .lumiiAnimation(.quick, value: isComposerFocused)
        .padding(.horizontal, LumiiSpace.screenMargin)
    }

    private var composerPlaceholder: String {
        session.isSessionActive ? "describe a different day" : "tell lumii about your day"
    }

    // MARK: - Actions

    private var dependencies: TodaySession.Dependencies {
        TodaySession.Dependencies(
            intelligence: model.intelligence,
            engine: model.engine,
            closet: model.closet,
            profile: model.styleSystem,
            session: model.session,
            feedback: model.feedback
        )
    }

    private func submit() {
        isComposerFocused = false
        let text = requestText
        Task { await session.submit(text, using: dependencies) }
    }

    private func keepLook() {
        session.keepLook { model.saveOutfit($0) }
    }
}

#Preview("today — resting") {
    TodayView()
        .environment(LumiiAppModel.preview())
}
