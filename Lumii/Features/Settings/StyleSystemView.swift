import SwiftUI

/// The person's own style system, in their own words.
///
/// Not a quiz and not a label. `product-decisions.md` is explicit that Lumii
/// holds *several* simultaneous directions with relative priority rather than
/// assigning one permanent aesthetic, because nobody dresses as one adjective —
/// so this screen is a list somebody writes and rearranges, never a result
/// Lumii hands them.
///
/// The "just for today" control is the part that earns the screen. A style
/// system somebody cannot set aside on a bad morning is a system they start
/// working around, and the alternative — deleting a direction to quieten it —
/// loses something real. Setting aside expires by itself tonight and can never
/// become a lasting preference without an explicit confirmation.
struct StyleSystemView: View {
    @Environment(LumiiAppModel.self) private var app
    @Environment(\.lumiiTheme) private var theme

    @State private var newDirectionName = ""
    @State private var newDirectionDescription = ""
    @State private var newRuleWording = ""
    @State private var newRuleSubject = FitSubject.volume
    @State private var newRuleStance = FitRuleStance.usuallyAvoid

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: LumiiSpace.xl) {
                header

                if let problem = app.styleEditor.storageProblem {
                    storageNotice(problem)
                }

                directions
                addADirection
                fitRules
                addARule
            }
            .padding(.horizontal, LumiiSpace.screenMargin)
            .padding(.top, LumiiSpace.md)
            .padding(.bottom, LumiiSpace.xl)
        }
        .background(theme.ground)
        .navigationTitle("your style")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { app.styleEditor.pruneExpiredOverrides() }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.xs) {
            Text("several things at once,\nin your own words.")
                .lumiiFont(.display)
                .foregroundStyle(theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            Text("lumii keeps a mix rather than one label, because nobody dresses as one adjective. everything here is yours to write, reorder, pause, or set aside just for today.")
                .lumiiFont(.callout)
                .foregroundStyle(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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

    // MARK: Directions

    private var directions: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.sm) {
            Text("your directions")
                .lumiiFont(.eyebrow)
                .foregroundStyle(theme.textTertiary)

            if app.styleEditor.system.directions.isEmpty {
                emptyNote(
                    "nothing written down yet.",
                    "name one below — \u{201C}old money for work\u{201D}, \u{201C}casual y2k\u{201D}. lumii works fine without any of this; it just gets more like you with it."
                )
            } else {
                ForEach(app.styleEditor.system.directions) { direction in
                    directionCard(direction)
                }
            }
        }
    }

    private func directionCard(_ direction: StyleDirection) -> some View {
        let subject = OverrideSubject.styleDirection(direction.id)
        let isSetAside = app.styleEditor.isSetAsideToday(subject)

        return PaperSurface(elevation: .resting) {
            VStack(alignment: .leading, spacing: LumiiSpace.xs) {
                Text(direction.name)
                    .lumiiFont(.headline)
                    .foregroundStyle(theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                // Their sentence, verbatim, in quotation marks so it reads as
                // theirs rather than as something Lumii decided about them.
                if !direction.description.originalText.isEmpty {
                    Text("\u{201C}\(direction.description.originalText)\u{201D}")
                        .lumiiFont(.callout)
                        .foregroundStyle(theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if isSetAside {
                    Text(setAsideSentence(for: subject))
                        .lumiiFont(.caption)
                        .foregroundStyle(theme.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                LumiiFlowLayout {
                    Menu(direction.priority.displayName) {
                        ForEach(StyleDirectionPriority.allCases, id: \.self) { priority in
                            Button(priority.displayName) {
                                app.styleEditor.setPriority(priority, forDirectionID: direction.id)
                            }
                        }
                    }
                    .buttonStyle(.lumiiSecondary)

                    LumiiChip(
                        isSetAside ? "bring it back" : "not today",
                        symbolName: isSetAside ? "arrow.uturn.backward" : "moon",
                        tone: isSetAside ? .accent : .neutral,
                        isSelected: isSetAside
                    ) {
                        if isSetAside {
                            app.styleEditor.liftOverride(for: subject)
                        } else {
                            app.styleEditor.suspendForToday(directionID: direction.id)
                        }
                    }

                    LumiiChip(
                        direction.isPaused ? "unpause" : "pause",
                        tone: .neutral,
                        isSelected: direction.isPaused
                    ) {
                        app.styleEditor.setPaused(!direction.isPaused, forDirectionID: direction.id)
                    }
                }

                // Destructive, and never next to a routine control: it sits on
                // its own line, below the row of everyday chips.
                Button("remove \(direction.name)") {
                    app.styleEditor.removeDirection(id: direction.id)
                }
                .buttonStyle(.lumiiSecondary)
                .padding(.top, LumiiSpace.xxs)
            }
        }
    }

    /// Says when it comes back, and why it went, in the person's own words.
    private func setAsideSentence(for subject: OverrideSubject) -> String {
        guard let reason = app.styleEditor.reasonForSettingAside(subject) else {
            return "set aside for today. back by itself tomorrow."
        }
        return "set aside for today — \u{201C}\(reason)\u{201D}. back by itself tomorrow."
    }

    private var addADirection: some View {
        PaperSurface(elevation: .flat, fill: .sunken) {
            VStack(alignment: .leading, spacing: LumiiSpace.sm) {
                Text("add a direction")
                    .lumiiFont(.eyebrow)
                    .foregroundStyle(theme.textTertiary)

                LumiiSearchField("name it", text: $newDirectionName)

                TextField("what it means to you", text: $newDirectionDescription, axis: .vertical)
                    .lumiiFont(.body)
                    .foregroundStyle(theme.textPrimary)
                    .lineLimit(1...4)
                    .accessibilityIdentifier("Direction description")

                Button("add it") {
                    app.styleEditor.addDirection(
                        named: newDirectionName,
                        describedAs: newDirectionDescription
                    )
                    newDirectionName = ""
                    newDirectionDescription = ""
                }
                .buttonStyle(.lumiiPrimary)
                .disabled(newDirectionName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    // MARK: Fit rules

    private var fitRules: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.sm) {
            Text("what you know about fit")
                .lumiiFont(.eyebrow)
                .foregroundStyle(theme.textTertiary)

            if app.styleEditor.system.fitRules.isEmpty {
                emptyNote(
                    "nothing here yet.",
                    "these are opinions about clothes — where a waist sits, how long a top is. lumii holds no measurements and never asks for any."
                )
            } else {
                ForEach(app.styleEditor.system.fitRules) { rule in
                    fitRuleCard(rule)
                }
            }
        }
    }

    private func fitRuleCard(_ rule: FitRule) -> some View {
        let subject = OverrideSubject.fitRule(rule.id)
        let isSetAside = app.styleEditor.isSetAsideToday(subject)

        return PaperSurface(elevation: .resting) {
            VStack(alignment: .leading, spacing: LumiiSpace.xs) {
                Text("\u{201C}\(rule.wording.originalText)\u{201D}")
                    .lumiiFont(.body)
                    .foregroundStyle(theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                Text("\(rule.subject.displayName) · \(rule.stance.displayName)")
                    .lumiiFont(.caption)
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                if rule.isHardConstraint {
                    // Deliberately not offered a "not today". A hard constraint
                    // is not a mood.
                    Text("always applies. lumii will not set this one aside for a day.")
                        .lumiiFont(.caption)
                        .foregroundStyle(theme.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    if isSetAside {
                        Text(setAsideSentence(for: subject))
                            .lumiiFont(.caption)
                            .foregroundStyle(theme.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    LumiiChip(
                        isSetAside ? "bring it back" : "not today",
                        symbolName: isSetAside ? "arrow.uturn.backward" : "moon",
                        tone: isSetAside ? .accent : .neutral,
                        isSelected: isSetAside
                    ) {
                        if isSetAside {
                            app.styleEditor.liftOverride(for: subject)
                        } else {
                            app.styleEditor.suspendForToday(fitRuleID: rule.id)
                        }
                    }
                }

                Button("remove this rule") {
                    app.styleEditor.removeFitRule(id: rule.id)
                }
                .buttonStyle(.lumiiSecondary)
                .padding(.top, LumiiSpace.xxs)
            }
        }
    }

    private var addARule: some View {
        PaperSurface(elevation: .flat, fill: .sunken) {
            VStack(alignment: .leading, spacing: LumiiSpace.sm) {
                Text("add something about fit")
                    .lumiiFont(.eyebrow)
                    .foregroundStyle(theme.textTertiary)

                TextField("in your words", text: $newRuleWording, axis: .vertical)
                    .lumiiFont(.body)
                    .foregroundStyle(theme.textPrimary)
                    .lineLimit(1...4)
                    .accessibilityIdentifier("Fit rule wording")

                LumiiFlowLayout {
                    Menu(newRuleSubject.displayName) {
                        ForEach(FitSubject.allCases, id: \.self) { subject in
                            Button(subject.displayName) { newRuleSubject = subject }
                        }
                    }
                    .buttonStyle(.lumiiSecondary)

                    Menu(newRuleStance.displayName) {
                        Button(FitRuleStance.love.displayName) { newRuleStance = .love }
                        Button(FitRuleStance.usuallyAvoid.displayName) { newRuleStance = .usuallyAvoid }
                        Button(FitRuleStance.openToExperiment.displayName) { newRuleStance = .openToExperiment }
                    }
                    .buttonStyle(.lumiiSecondary)
                }

                Button("add it") {
                    app.styleEditor.addFitRule(
                        about: newRuleSubject,
                        saying: newRuleWording,
                        stance: newRuleStance
                    )
                    newRuleWording = ""
                }
                .buttonStyle(.lumiiPrimary)
                .disabled(newRuleWording.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    // MARK: Empty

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
}
