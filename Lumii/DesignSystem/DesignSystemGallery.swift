import SwiftUI

/// Every token and component in the Lumii design system, on one scrollable
/// screen, rendered live with the current appearance and accent.
///
/// This is a review surface, not a feature: change the accent or appearance at
/// the top and the whole page — including the contrast numbers, which are
/// computed by `ContrastAudit`, not typed in — updates with it.
public struct DesignSystemGallery: View {

    @State private var controller: LumiiThemeController
    @State private var motionDemo: LumiiMotion?
    @State private var isChipSelected = true
    @State private var showsAllChecks = false

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// - Parameter controller: pass `LumiiThemeController.ephemeral()` to review
    ///   without changing the saved preference.
    public init(controller: LumiiThemeController = LumiiThemeController()) {
        _controller = State(initialValue: controller)
    }

    private var theme: LumiiTheme { controller.theme }
    private var scheme: LumiiScheme { LumiiScheme(colorScheme) }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: LumiiSpace.section) {
                masthead
                appearanceSection
                colourSection
                accentSection
                typographySection
                layoutSection
                motionSection
                componentSection
                uncertaintySection
                auditSection
                colophon
            }
            .padding(.horizontal, LumiiSpace.screenMargin)
            .padding(.top, LumiiSpace.lg)
            .padding(.bottom, LumiiSpace.section)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(theme.ground.ignoresSafeArea())
        .lumiiTheme(controller)
    }

    // MARK: Masthead

    private var masthead: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.sm) {
            Text("warm editorial")
                .lumiiFont(.eyebrow)
                .foregroundStyle(theme.accentInk)
            Text("the lumii\ndesign system")
                .lumiiFont(.display)
                .foregroundStyle(theme.textPrimary)
            Text("ivory paper, deep warm ink, one accent you choose. garments are the visual event; the interface is the page they sit on.")
                .lumiiFont(.body)
                .foregroundStyle(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Appearance

    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.md) {
            SectionHeader(title: "appearance", note: "light, dark, or follow the device. saved to userdefaults.")
            LumiiFlowLayout() {
                ForEach(LumiiAppearance.allCases) { option in
                    LumiiChip(
                        option.displayName,
                        symbolName: option.symbolName,
                        isSelected: controller.appearance == option
                    ) {
                        controller.appearance = option
                    }
                }
            }
            Text("now showing: \(scheme.label)\(controller.appearance == .system ? " (from the device)" : "")")
                .lumiiFont(.caption)
                .foregroundStyle(theme.textTertiary)
        }
    }

    // MARK: Colour

    private var colourSection: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.md) {
            SectionHeader(
                title: "colour",
                note: "semantic tokens only. ratios are computed live against the \(scheme.label.lowercased()) ground."
            )

            SwatchGroup(title: "grounds", scheme: scheme, rows: [
                SwatchRow(name: "ground", token: LumiiPalette.ground, role: .ground),
                SwatchRow(name: "surface", token: LumiiPalette.surface, role: .ground),
                SwatchRow(name: "raised", token: LumiiPalette.raised, role: .ground),
                SwatchRow(name: "sunken", token: LumiiPalette.sunken, role: .ground)
            ])

            SwatchGroup(title: "ink", scheme: scheme, rows: [
                SwatchRow(name: "textprimary", token: LumiiPalette.textPrimary, role: .text),
                SwatchRow(name: "textsecondary", token: LumiiPalette.textSecondary, role: .text),
                SwatchRow(name: "texttertiary", token: LumiiPalette.textTertiary, role: .text)
            ])

            SwatchGroup(title: "lines", scheme: scheme, rows: [
                SwatchRow(name: "separator", token: LumiiPalette.separator, role: .line),
                SwatchRow(name: "paperedge", token: LumiiPalette.paperEdge, role: .line)
            ])

            SwatchGroup(title: "states", scheme: scheme, rows: [
                SwatchRow(name: "success", token: LumiiPalette.success, role: .text),
                SwatchRow(name: "caution", token: LumiiPalette.caution, role: .text),
                SwatchRow(name: "unknown", token: LumiiPalette.unknown, role: .text)
            ])

            PaperSurface(elevation: .flat, fill: .surface) {
                VStack(alignment: .leading, spacing: LumiiSpace.xs) {
                    Text("why “unknown” has its own colour")
                        .lumiiFont(.headline)
                        .foregroundStyle(theme.textPrimary)
                    Text("lumii says “i'm not sure” often, and that has to look calm rather than broken. the unknown token is a cool slate — legibly not the terracotta accent, not success, not caution — so uncertainty reads as honesty instead of an error.")
                        .lumiiFont(.callout)
                        .foregroundStyle(theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    // MARK: Accent

    private var accentSection: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.md) {
            SectionHeader(
                title: "accent",
                note: "each accent is authored twice — deeper for paper, lighter for charcoal — so both clear wcag aa."
            )
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 104), spacing: LumiiSpace.xs)],
                spacing: LumiiSpace.xs
            ) {
                ForEach(LumiiAccent.allCases) { accent in
                    AccentSwatch(
                        accent: accent,
                        scheme: scheme,
                        isSelected: controller.accent == accent
                    ) {
                        controller.accent = accent
                    }
                }
            }
            Text("\(controller.accent.displayName) · fill \(controller.accent.palette.fill.value(for: scheme).hexString) at \(ratioText(controller.accent.palette.fill, on: LumiiPalette.ground)) on ground (needs 3:1 as a surface) · ink \(controller.accent.palette.ink.value(for: scheme).hexString) at \(ratioText(controller.accent.palette.ink, on: LumiiPalette.ground)) (needs 4.5:1 as text) · \(ratioText(controller.accent.palette.onFill, on: controller.accent.palette.fill)) for text on the fill.")
                .lumiiFont(.caption)
                .foregroundStyle(theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func ratioText(_ a: LumiiColorToken, on b: LumiiColorToken) -> String {
        String(format: "%.2f:1", ContrastAudit.contrastRatio(a.value(for: scheme), b.value(for: scheme)))
    }

    // MARK: Typography

    private var typographySection: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.md) {
            SectionHeader(
                title: "type",
                note: "one rounded family at every size, set in lowercase. every size scales with dynamic type."
            )
            VStack(alignment: .leading, spacing: LumiiSpace.lg) {
                ForEach(LumiiTypeStyle.allCases) { style in
                    VStack(alignment: .leading, spacing: LumiiSpace.xxs) {
                        Text(style.displayName.uppercased())
                            .lumiiFont(.eyebrow)
                            .foregroundStyle(theme.textTertiary)
                        Text(specimen(for: style))
                            .lumiiFont(style)
                            .foregroundStyle(style == .caption || style == .eyebrow ? theme.textSecondary : theme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(style.specification)
                            .lumiiFont(.caption)
                            .foregroundStyle(theme.textTertiary)
                    }
                }
            }
        }
    }

    private func specimen(for style: LumiiTypeStyle) -> String {
        switch style {
        case .display: "what are we getting dressed for?"
        case .title: "here's the move"
        case .headline: "the cream cardigan, over the slip dress"
        case .body: "a fitted base keeps the shape intentional, and the cardigan is the layer you'll actually want once it drops after seven."
        case .callout: "bring the cardigan — cooler after 7."
        case .caption: "read from your photo. likely, not confirmed."
        case .eyebrow: "today · 24 august"
        }
    }

    // MARK: Layout

    private var layoutSection: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.md) {
            SectionHeader(title: "space, radius, depth", note: "one small scale each. depth is paper, not panels.")

            VStack(alignment: .leading, spacing: LumiiSpace.xs) {
                ForEach(spacingScale, id: \.0) { name, value in
                    HStack(spacing: LumiiSpace.sm) {
                        Text(name)
                            .lumiiFont(.caption)
                            .foregroundStyle(theme.textTertiary)
                            .frame(width: 64, alignment: .leading)
                        Rectangle()
                            .fill(theme.accentFill)
                            .frame(width: value, height: 8)
                            .clipShape(Capsule())
                        Text("\(Int(value))")
                            .lumiiFont(.caption)
                            .foregroundStyle(theme.textTertiary)
                        Spacer(minLength: 0)
                    }
                }
            }

            HStack(spacing: LumiiSpace.xs) {
                ForEach(radiusScale, id: \.0) { name, value in
                    VStack(spacing: LumiiSpace.xxs) {
                        RoundedRectangle(cornerRadius: min(value, 30), style: .continuous)
                            .fill(theme.raised)
                            .overlay {
                                RoundedRectangle(cornerRadius: min(value, 30), style: .continuous)
                                    .strokeBorder(theme.paperEdge, lineWidth: 1)
                            }
                            .frame(height: 60)
                        Text(name)
                            .lumiiFont(.caption)
                            .foregroundStyle(theme.textTertiary)
                    }
                }
            }

            VStack(spacing: LumiiSpace.sm) {
                ForEach(LumiiElevation.all) { elevation in
                    PaperSurface(elevation: elevation) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(elevation.name)
                                    .lumiiFont(.headline)
                                    .foregroundStyle(theme.textPrimary)
                                Text(elevationUsage(elevation))
                                    .lumiiFont(.caption)
                                    .foregroundStyle(theme.textTertiary)
                            }
                            Spacer(minLength: 0)
                        }
                    }
                }
            }
        }
    }

    private var spacingScale: [(String, CGFloat)] {
        [
            ("hair", LumiiSpace.hair), ("xxs", LumiiSpace.xxs), ("xs", LumiiSpace.xs),
            ("sm", LumiiSpace.sm), ("md", LumiiSpace.md), ("lg", LumiiSpace.lg),
            ("xl", LumiiSpace.xl), ("xxl", LumiiSpace.xxl), ("section", LumiiSpace.section)
        ]
    }

    private var radiusScale: [(String, CGFloat)] {
        [("xs", LumiiRadius.xs), ("sm", LumiiRadius.sm), ("md", LumiiRadius.md), ("lg", LumiiRadius.lg), ("xl", LumiiRadius.xl)]
    }

    private func elevationUsage(_ elevation: LumiiElevation) -> String {
        switch elevation.id {
        case "flat": "flush with the page — separation by hairline"
        case "resting": "a garment card laid on the page"
        case "lifted": "picked up: dragged, previewed, swapped"
        default: "quick strip, inspector, sheet"
        }
    }

    // MARK: Motion

    private var motionSection: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.md) {
            SectionHeader(
                title: "motion",
                note: "tap a token to see it. nothing here delays a decision."
            )
            PaperSurface(elevation: .flat, fill: .sunken, padding: LumiiSpace.md) {
                VStack(alignment: .leading, spacing: LumiiSpace.sm) {
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: LumiiRadius.sm, style: .continuous)
                            .fill(theme.accentFill)
                            .frame(width: 56, height: 56)
                            .lumiiElevation(motionDemo == nil ? .resting : .lifted)
                            .offset(x: motionDemo == nil ? 0 : 120)
                            .rotationEffect(.degrees(motionDemo == nil ? 0 : 4))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(height: 64)

                    LumiiFlowLayout() {
                        ForEach(LumiiMotion.allCases) { token in
                            LumiiChip(
                                token.displayName,
                                tone: motionDemo == token ? .accent : .neutral
                            ) {
                                withAnimation(token.animation(reduceMotion: reduceMotion)) {
                                    motionDemo = motionDemo == token ? nil : token
                                }
                            }
                        }
                    }
                }
            }
            VStack(alignment: .leading, spacing: LumiiSpace.xxs) {
                ForEach(LumiiMotion.allCases) { token in
                    HStack(alignment: .firstTextBaseline, spacing: LumiiSpace.xs) {
                        Text(token.displayName)
                            .lumiiFont(.callout)
                            .foregroundStyle(theme.textPrimary)
                            .frame(width: 90, alignment: .leading)
                        Text("\(String(format: "%.2fs", token.duration)) · \(token.curveName)")
                            .lumiiFont(.caption)
                            .foregroundStyle(theme.textTertiary)
                        Spacer(minLength: 0)
                    }
                }
            }
            Text(reduceMotion
                 ? "reduce motion is on: springs and travel are replaced by a short cross-fade."
                 : "reduce motion is off. with it on, every token above becomes a ≤0.2s cross-fade.")
                .lumiiFont(.caption)
                .foregroundStyle(reduceMotion ? theme.caution : theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Components

    private var componentSection: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.md) {
            SectionHeader(title: "components", note: "built only from the tokens above.")

            VStack(spacing: LumiiSpace.xs) {
                Button("keep this look") {}
                    .buttonStyle(.lumiiPrimary)
                Button("change a piece") {}
                    .buttonStyle(.lumiiSecondary)
                Button("not available yet") {}
                    .buttonStyle(.lumiiPrimary)
                    .disabled(true)
            }

            PaperSurface(elevation: .resting) {
                VStack(alignment: .leading, spacing: LumiiSpace.sm) {
                    Text("paper surface · resting")
                        .lumiiFont(.eyebrow)
                        .foregroundStyle(theme.textTertiary)
                    Text("Cream cardigan")
                        .lumiiFont(.title)
                        .foregroundStyle(theme.textPrimary)
                    Text("wool blend, mid weight. worn twice since washing.")
                        .lumiiFont(.callout)
                        .foregroundStyle(theme.textSecondary)
                    chipRow
                }
            }
        }
    }

    private var chipRow: some View {
        LumiiFlowLayout() {
            LumiiChip("clean", symbolName: "checkmark", tone: .success)
            LumiiChip("dry clean", symbolName: "exclamationmark", tone: .caution)
            LumiiChip("fabric unknown", symbolName: "circle.dotted", tone: .unknown)
            LumiiChip("selected", tone: .neutral, isSelected: isChipSelected) {
                isChipSelected.toggle()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Uncertainty

    private var uncertaintySection: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.md) {
            SectionHeader(
                title: "uncertainty",
                note: "a claim, how sure lumii is, and where it came from. inferences are dotted — never set as fact."
            )
            PaperSurface {
                VStack(alignment: .leading, spacing: LumiiSpace.md) {
                    UncertaintyLabel(
                        label: "your note",
                        claim: "linty, so casual only; less comfy after dinner.",
                        confidence: .stated,
                        source: .youTold
                    )
                    Divider().overlay(theme.separator)
                    UncertaintyLabel(
                        label: "fabric",
                        claim: "cotton jersey",
                        confidence: .likely,
                        source: .photoAnalysis
                    )
                    Divider().overlay(theme.separator)
                    UncertaintyLabel(
                        label: "warmth",
                        claim: "warm enough on its own down to about 15°",
                        confidence: .possible,
                        source: .rule("from its weight and layer role")
                    )
                    Divider().overlay(theme.separator)
                    UncertaintyLabel(
                        label: "fit when sitting",
                        claim: "not known yet",
                        confidence: .unknown,
                        source: .nothingYet(needs: "tell lumii after you wear it")
                    )
                }
            }
            PaperSurface(elevation: .overlay, cornerRadius: LumiiRadius.xl) {
                VStack(alignment: .leading, spacing: LumiiSpace.xs) {
                    Text("inline · quick strip")
                        .lumiiFont(.eyebrow)
                        .foregroundStyle(theme.textTertiary)
                    UncertaintyLabel(
                        label: "colour",
                        claim: "bone, not white",
                        confidence: .likely,
                        source: .photoAnalysis,
                        layout: .inline
                    )
                    UncertaintyLabel(
                        label: "bra",
                        claim: "not known yet",
                        confidence: .unknown,
                        source: .nothingYet(needs: "the neckline hasn't been measured"),
                        layout: .inline
                    )
                }
            }
        }
    }

    // MARK: Audit

    private var auditSection: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.md) {
            SectionHeader(
                title: "contrast audit",
                note: "computed by contrastaudit and asserted in designsystemcontrasttests."
            )
            let checks = ContrastAudit.allChecks
            let failures = ContrastAudit.failures
            PaperSurface(fill: failures.isEmpty ? .raised : .surface) {
                VStack(alignment: .leading, spacing: LumiiSpace.xs) {
                    HStack(spacing: LumiiSpace.xs) {
                        Image(systemName: failures.isEmpty ? "checkmark.seal" : "exclamationmark.triangle")
                            .foregroundStyle(failures.isEmpty ? theme.success : theme.caution)
                            .accessibilityHidden(true)
                        Text(failures.isEmpty
                             ? "\(checks.count) pairings pass"
                             : "\(failures.count) of \(checks.count) pairings fail")
                            .lumiiFont(.headline)
                            .foregroundStyle(theme.textPrimary)
                    }
                    Text("light and dark, every ground, every accent, plus text on filled accents. minimum for body text is 4.5:1.")
                        .lumiiFont(.caption)
                        .foregroundStyle(theme.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                    ForEach(failures) { check in
                        CheckRow(check: check)
                    }
                }
            }
            Button(showsAllChecks ? "hide the full audit" : "show all \(checks.count) checks") {
                withAnimation(LumiiMotion.standard.animation(reduceMotion: reduceMotion)) {
                    showsAllChecks.toggle()
                }
            }
            .buttonStyle(.lumiiSecondary)

            if showsAllChecks {
                VStack(alignment: .leading, spacing: LumiiSpace.hair) {
                    ForEach(checks.filter { $0.scheme == scheme }) { check in
                        CheckRow(check: check)
                    }
                }
            }
        }
    }

    private var colophon: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.xxs) {
            Rectangle()
                .fill(theme.separator)
                .frame(height: 1)
            Text("lumii design system · warm editorial · tokens only, no raw hex at call sites")
                .lumiiFont(.caption)
                .foregroundStyle(theme.textTertiary)
                .padding(.top, LumiiSpace.xs)
        }
    }
}

// MARK: - Pieces

private struct SectionHeader: View {
    @Environment(\.lumiiTheme) private var theme
    let title: String
    let note: String

    var body: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.xxs) {
            Text(title)
                .lumiiFont(.title)
                .foregroundStyle(theme.textPrimary)
            Text(note)
                .lumiiFont(.callout)
                .foregroundStyle(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Rectangle()
                .fill(theme.accentFill)
                .frame(width: 40, height: 2)
                .padding(.top, LumiiSpace.xxs)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct SwatchRow: Identifiable {
    enum Role { case ground, text, line }
    let name: String
    let token: LumiiColorToken
    let role: Role
    var id: String { name }
}

private struct SwatchGroup: View {
    @Environment(\.lumiiTheme) private var theme
    let title: String
    let scheme: LumiiScheme
    let rows: [SwatchRow]

    var body: some View {
        VStack(alignment: .leading, spacing: LumiiSpace.xs) {
            Text(title.uppercased())
                .lumiiFont(.eyebrow)
                .foregroundStyle(theme.textTertiary)
            VStack(spacing: 1) {
                ForEach(rows) { row in
                    swatch(row)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: LumiiRadius.sm, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: LumiiRadius.sm, style: .continuous)
                    .strokeBorder(theme.paperEdge, lineWidth: 1)
            }
        }
    }

    private func swatch(_ row: SwatchRow) -> some View {
        let value = row.token.value(for: scheme)
        let ground = LumiiPalette.ground.value(for: scheme)
        let ratio = ContrastAudit.contrastRatio(value, ground)
        let requirement: ContrastAudit.Requirement = row.role == .text ? .normalText : .nonText

        return HStack(spacing: LumiiSpace.sm) {
            RoundedRectangle(cornerRadius: LumiiRadius.xs, style: .continuous)
                .fill(value.color)
                .frame(width: 44, height: 34)
                .overlay {
                    RoundedRectangle(cornerRadius: LumiiRadius.xs, style: .continuous)
                        .strokeBorder(theme.separator, lineWidth: 1)
                }
            VStack(alignment: .leading, spacing: 1) {
                Text(row.name)
                    .lumiiFont(.callout)
                    .foregroundStyle(theme.textPrimary)
                Text(value.hexString)
                    .lumiiFont(.caption)
                    .foregroundStyle(theme.textTertiary)
            }
            Spacer(minLength: 0)
            if row.role != .ground {
                RatioBadge(ratio: ratio, requirement: requirement)
            }
        }
        .padding(.horizontal, LumiiSpace.sm)
        .padding(.vertical, LumiiSpace.xs)
        .background(theme.surface)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(row.name), \(value.hexString)\(row.role == .ground ? "" : ", contrast \(String(format: "%.2f", ratio)) to 1 against the ground")")
    }
}

private struct RatioBadge: View {
    @Environment(\.lumiiTheme) private var theme
    let ratio: Double
    let requirement: ContrastAudit.Requirement

    private var passes: Bool { ratio >= requirement.minimumRatio }

    var body: some View {
        Text(String(format: "%.2f:1", ratio))
            .lumiiFont(.caption)
            .foregroundStyle(passes ? theme.success : theme.caution)
            .padding(.horizontal, LumiiSpace.xs)
            .padding(.vertical, 2)
            .background {
                Capsule().fill(passes ? theme.successWash : theme.cautionWash)
            }
            .accessibilityHidden(true)
    }
}

private struct AccentSwatch: View {
    @Environment(\.lumiiTheme) private var theme
    let accent: LumiiAccent
    let scheme: LumiiScheme
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: LumiiSpace.xxs) {
                ZStack {
                    RoundedRectangle(cornerRadius: LumiiRadius.sm, style: .continuous)
                        .fill(accent.palette.fill.color)
                        .frame(height: 44)
                    if isSelected {
                        Image(systemName: "checkmark")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(accent.palette.onFill.color)
                    }
                }
                Text(accent.displayName)
                    .lumiiFont(.caption)
                    .foregroundStyle(theme.textPrimary)
                Text(String(
                    format: "%.2f:1",
                    ContrastAudit.contrastRatio(
                        accent.palette.fill.value(for: scheme),
                        LumiiPalette.ground.value(for: scheme)
                    )
                ))
                .lumiiFont(.caption)
                .foregroundStyle(theme.textTertiary)
            }
            .padding(LumiiSpace.xs)
            .background {
                RoundedRectangle(cornerRadius: LumiiRadius.md, style: .continuous)
                    .fill(isSelected ? theme.surface : Color.clear)
            }
            .overlay {
                RoundedRectangle(cornerRadius: LumiiRadius.md, style: .continuous)
                    .strokeBorder(isSelected ? theme.textPrimary.opacity(0.35) : theme.separator, lineWidth: 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: LumiiRadius.md, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accent.displayName)
        .accessibilityHint(accent.accessibilityDescription)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

private struct CheckRow: View {
    @Environment(\.lumiiTheme) private var theme
    let check: ContrastAudit.Check

    var body: some View {
        HStack(spacing: LumiiSpace.xs) {
            Text("\(check.foregroundName) on \(check.backgroundName)")
                .lumiiFont(.caption)
                .foregroundStyle(check.passes ? theme.textSecondary : theme.caution)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: LumiiSpace.xs)
            Text(check.requirement.label)
                .lumiiFont(.caption)
                .foregroundStyle(theme.textTertiary)
            RatioBadge(ratio: check.ratio, requirement: check.requirement)
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview("gallery — system") {
    DesignSystemGallery(controller: .ephemeral())
}

#Preview("gallery — dark, lilac") {
    DesignSystemGallery(controller: .ephemeral(appearance: .dark, accent: .lilac))
}
