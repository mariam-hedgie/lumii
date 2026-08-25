import SwiftUI

/// Which stock a `PaperSurface` is printed on.
public enum LumiiPaperFill: Sendable, Hashable, CaseIterable {
    /// Lifted paper — the default for anything with a shadow.
    case raised
    /// A panel flush with the page.
    case surface
    /// A recessed well: inputs, empty garment slots.
    case sunken
}

/// A sheet of paper on the page.
///
/// Not a "card" in the dashboard sense: it is warm stock with a cut edge and a
/// soft, offset shadow, so a garment sitting on it reads as an object someone
/// laid down rather than a database row in a rectangle.
public struct PaperSurface<Content: View>: View {
    @Environment(\.lumiiTheme) private var theme

    private let elevation: LumiiElevation
    private let cornerRadius: CGFloat
    private let padding: CGFloat
    private let fill: LumiiPaperFill
    private let content: Content

    public typealias PaperFill = LumiiPaperFill

    public init(
        elevation: LumiiElevation = .resting,
        fill: LumiiPaperFill = .raised,
        cornerRadius: CGFloat = LumiiRadius.lg,
        padding: CGFloat = LumiiSpace.md,
        @ViewBuilder content: () -> Content
    ) {
        self.elevation = elevation
        self.fill = fill
        self.cornerRadius = cornerRadius
        self.padding = padding
        self.content = content()
    }

    private var background: Color {
        switch fill {
        case .raised: theme.raised
        case .surface: theme.surface
        case .sunken: theme.sunken
        }
    }

    public var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(background)
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(theme.paperEdge, lineWidth: 1)
            }
            .lumiiElevation(elevation)
    }
}

public extension View {
    /// Wraps an existing view in Lumii paper without changing its layout role.
    func paperSurface(
        elevation: LumiiElevation = .resting,
        fill: LumiiPaperFill = .raised,
        cornerRadius: CGFloat = LumiiRadius.lg,
        padding: CGFloat = LumiiSpace.md
    ) -> some View {
        PaperSurface(
            elevation: elevation,
            fill: fill,
            cornerRadius: cornerRadius,
            padding: padding
        ) {
            self
        }
    }
}
