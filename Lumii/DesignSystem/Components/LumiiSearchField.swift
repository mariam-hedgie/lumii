import SwiftUI

/// A search field on Lumii's paper, not the system's.
///
/// This exists because the closet's filter field was a stock
/// `.textFieldStyle(.roundedBorder)`. In light mode that is merely generic; in
/// dark mode it renders **pure black** against the warm charcoal ground and
/// reads as a hole punched in the page — the one screen element that was still
/// borrowing iOS chrome instead of the Lumii ground.
///
/// The treatment is the one `SearchView` already uses for its own field, and
/// the composer dock uses for the prompt: a sunken pill with a hairline edge.
/// Two search fields in the same app should not be two different objects.
///
/// It is a filter field, not a submitting one — it narrows as you type, so
/// there is no submit affordance and no arrow. `SearchView`'s field is a
/// richer control (multi-line, with an explicit search action) and is left
/// alone deliberately; they now share a visual language without pretending to
/// share behaviour.
public struct LumiiSearchField: View {
    @Environment(\.lumiiTheme) private var theme

    private let prompt: String
    @Binding private var text: String

    public init(_ prompt: String, text: Binding<String>) {
        self.prompt = prompt
        self._text = text
    }

    public var body: some View {
        HStack(spacing: LumiiSpace.xs) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(theme.textTertiary)
                .accessibilityHidden(true)

            TextField(prompt, text: $text)
                .lumiiFont(.body)
                .foregroundStyle(theme.textPrimary)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(false)
                .submitLabel(.done)
                .accessibilityLabel(prompt)

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(theme.textTertiary)
                        // A 44pt target even though the glyph is tiny.
                        .frame(
                            width: LumiiSpace.minimumTouchTarget,
                            height: LumiiSpace.minimumTouchTarget
                        )
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("clear the search")
            }
        }
        .padding(.leading, LumiiSpace.sm)
        .padding(.trailing, LumiiSpace.xxs)
        .padding(.vertical, LumiiSpace.xxs)
        .frame(minHeight: LumiiSpace.minimumTouchTarget)
        .background {
            RoundedRectangle(cornerRadius: LumiiRadius.pill, style: .continuous)
                .fill(theme.sunken)
        }
        .overlay {
            RoundedRectangle(cornerRadius: LumiiRadius.pill, style: .continuous)
                .strokeBorder(theme.separator, lineWidth: 1)
        }
    }
}
