import Observation
import SwiftUI

@MainActor
@Observable
public final class LookbookComposer {
    public var newLookbookName = ""
    public var referenceText = ""
    public var selectedLookbookID: UUID?
    public let workspace: LookbookWorkspace

    public init(workspace: LookbookWorkspace) { self.workspace = workspace }

    @discardableResult public func createLookbook(in app: LumiiAppModel? = nil) -> Bool {
        let name = newLookbookName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return false }
        let lookbook = Lookbook(name: name)
        workspace.add(lookbook, in: app)
        selectedLookbookID = lookbook.id
        newLookbookName = ""
        return true
    }

    @discardableResult public func saveTextReference(in app: LumiiAppModel? = nil) -> Bool {
        let text = referenceText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return false }
        workspace.add(ReferenceReading().reference(describedAs: referenceText), to: selectedLookbookID, in: app)
        referenceText = ""
        return true
    }
}

/// Where a person keeps the looks and the ideas they want to come back to.
///
/// Rebuilt in Wave 6, and it was overdue: this was the last screen still on a
/// stock grouped `List`, so it drew on iOS system grey rather than on Lumii's
/// paper, set its section headers in San Francisco next to Fraunces, and told
/// anyone with one saved idea that they had "1 saved ideas". Every other
/// destination had had that pass in Wave 3.
///
/// It is also the screen the social layer would eventually publish from, so
/// leaving it as scaffolding while building image-led browsing next door would
/// have been building on sand.
public struct LookbookView: View {
    @Environment(LumiiAppModel.self) private var app
    @Environment(\.lumiiTheme) private var theme
    @State private var composer = LookbookComposer(workspace: .live())

    public init() {}

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: LumiiSpace.xl) {
                header

                if let problem = composer.workspace.storageProblem {
                    storageNotice(problem)
                }

                saveAnIdea
                lookbooks
                references
            }
            .padding(.horizontal, LumiiSpace.screenMargin)
            .padding(.top, LumiiSpace.md)
            .padding(.bottom, LumiiSpace.xl)
        }
        .background(theme.ground)
        .navigationTitle("lookbooks")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) { newLookbookBar }
        .task { composer.workspace.loadIfNeeded(mergingFrom: app) }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.xs) {
            Text("the looks you want\nto come back to.")
                .lumiiFont(.display)
                .foregroundStyle(theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            Text(countSentence)
                .lumiiFont(.callout)
                .foregroundStyle(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("Lookbook count")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var countSentence: String {
        let books = composer.workspace.lookbooks.count
        let ideas = composer.workspace.references.count
        guard books > 0 || ideas > 0 else {
            return "nothing saved yet."
        }
        return "\(books) \(books == 1 ? "lookbook" : "lookbooks") · \(ideas) \(ideas == 1 ? "idea" : "ideas")."
    }

    private func storageNotice(_ problem: String) -> some View {
        PaperSurface(elevation: .flat, fill: .sunken) {
            Label {
                Text(problem)
                    .lumiiFont(.callout)
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "exclamationmark.triangle")
                    .lumiiSymbol(.callout)
                    .foregroundStyle(theme.caution)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Saving an idea

    private var saveAnIdea: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.sm) {
            Text("save an idea")
                .lumiiFont(.eyebrow)
                .foregroundStyle(theme.textTertiary)

            PaperSurface(elevation: .resting) {
                VStack(alignment: .leading, spacing: LumiiSpace.sm) {
                    // Lumii reads this and keeps the person's exact words
                    // beside whatever it read, which is why the placeholder
                    // asks for their words rather than for a structured entry.
                    TextField(
                        "describe the formula in your words",
                        text: $composer.referenceText,
                        axis: .vertical
                    )
                    .lumiiFont(.body)
                    .foregroundStyle(theme.textPrimary)
                    .lineLimit(2...5)
                    .accessibilityIdentifier("Reference text")

                    if !composer.workspace.lookbooks.isEmpty {
                        LumiiFlowLayout {
                            LumiiChip(
                                "unfiled",
                                tone: composer.selectedLookbookID == nil ? .accent : .neutral,
                                isSelected: composer.selectedLookbookID == nil
                            ) {
                                composer.selectedLookbookID = nil
                            }
                            ForEach(composer.workspace.lookbooks) { book in
                                LumiiChip(
                                    book.name,
                                    tone: composer.selectedLookbookID == book.id ? .accent : .neutral,
                                    isSelected: composer.selectedLookbookID == book.id
                                ) {
                                    composer.selectedLookbookID = book.id
                                }
                            }
                        }
                    }

                    Button("save this idea") { _ = composer.saveTextReference(in: app) }
                        .buttonStyle(.lumiiSecondary)
                        .disabled(composer.referenceText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    // MARK: The lookbooks

    private var lookbooks: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.sm) {
            Text("your lookbooks")
                .lumiiFont(.eyebrow)
                .foregroundStyle(theme.textTertiary)

            if composer.workspace.lookbooks.isEmpty {
                emptyNote(
                    "no lookbooks yet.",
                    "a lookbook is a folder for one part of your life — a trip, an internship, a season. ideas can sit unfiled until one is worth making."
                )
            } else {
                ForEach(composer.workspace.lookbooks) { book in
                    PaperSurface(elevation: .resting) {
                        VStack(alignment: .leading, spacing: LumiiSpace.xxs) {
                            Text(book.name)
                                .lumiiFont(.headline)
                                .foregroundStyle(theme.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(ideaCount(book.referenceIDs.count))
                                .lumiiFont(.caption)
                                .foregroundStyle(theme.textSecondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    /// "1 saved idea", not "1 saved ideas".
    ///
    /// The old screen got this wrong, and a plural on a count of one is the
    /// kind of thing that quietly tells somebody nobody looked at this screen.
    private func ideaCount(_ count: Int) -> String {
        count == 1 ? "1 saved idea" : "\(count) saved ideas"
    }

    // MARK: The ideas themselves

    private var references: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.sm) {
            Text("ideas")
                .lumiiFont(.eyebrow)
                .foregroundStyle(theme.textTertiary)

            if composer.workspace.references.isEmpty {
                emptyNote(
                    "nothing saved yet.",
                    "write down a look you liked — \u{201C}cream cardigan with dark jeans and loafers\u{201D} — and lumii will read the parts of it, keeping your words exactly as you wrote them."
                )
            } else {
                ForEach(composer.workspace.references) { reference in
                    PaperSurface(elevation: .resting) {
                        VStack(alignment: .leading, spacing: LumiiSpace.xxs) {
                            // The person's own words, verbatim and first.
                            Text(reference.note.originalText)
                                .lumiiFont(.body)
                                .foregroundStyle(theme.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)

                            Text(readingSentence(for: reference))
                                .lumiiFont(.caption)
                                .foregroundStyle(theme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    /// What Lumii made of an idea, said as a reading rather than as a fact.
    private func readingSentence(for reference: StyleReference) -> String {
        let count = reference.ingredients.count
        guard count > 0 else {
            return "lumii could not pick out separate pieces here. your words are kept exactly as written."
        }
        return "lumii read \(count) editable \(count == 1 ? "idea" : "ideas") in this."
    }

    // MARK: Empty states

    /// An honest empty state, not an empty section.
    ///
    /// The old screen rendered an empty `List` section — a header with nothing
    /// under it, which reads as a screen that failed to load rather than as a
    /// person who has not started yet.
    private func emptyNote(_ title: String, _ body: String) -> some View {
        PaperSurface(elevation: .flat, fill: .sunken) {
            VStack(alignment: .leading, spacing: LumiiSpace.xxs) {
                Text(title)
                    .lumiiFont(.headline)
                    .foregroundStyle(theme.textPrimary)
                Text(body)
                    .lumiiFont(.callout)
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: The one primary action

    /// Same position, same style, every screen: the decisive action lives in
    /// the thumb arc at the bottom (Fitts's Law).
    private var newLookbookBar: some View {
        HStack(spacing: LumiiSpace.xs) {
            LumiiSearchField("name a new lookbook", text: $composer.newLookbookName)

            Button("create") { _ = composer.createLookbook(in: app) }
                .buttonStyle(.lumiiPrimary)
                .disabled(composer.newLookbookName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(.horizontal, LumiiSpace.screenMargin)
        .padding(.vertical, LumiiSpace.sm)
        .background(.bar)
    }
}
