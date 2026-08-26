import SwiftUI

/// Lays subviews out left to right and wraps onto a new line when it runs out
/// of width.
///
/// Chips are the reason this exists: a row of tags must never squash its
/// members or break a two-word label across lines, and it must stay sane when
/// Dynamic Type doubles the text size.
public struct LumiiFlowLayout: Layout {
    public var spacing: CGFloat
    public var lineSpacing: CGFloat
    public var alignment: HorizontalAlignment

    public init(
        spacing: CGFloat = LumiiSpace.xs,
        lineSpacing: CGFloat = LumiiSpace.xs,
        alignment: HorizontalAlignment = .leading
    ) {
        self.spacing = spacing
        self.lineSpacing = lineSpacing
        self.alignment = alignment
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func rows(for sizes: [CGSize], maxWidth: CGFloat) -> [Row] {
        var rows: [Row] = []
        var current = Row()

        for (index, size) in sizes.enumerated() {
            let addedWidth = current.indices.isEmpty ? size.width : current.width + spacing + size.width
            if !current.indices.isEmpty && addedWidth > maxWidth {
                rows.append(current)
                current = Row(indices: [index], width: size.width, height: size.height)
            } else {
                current.indices.append(index)
                current.width = addedWidth
                current.height = max(current.height, size.height)
            }
        }
        if !current.indices.isEmpty { rows.append(current) }
        return rows
    }

    /// The size to lay each subview out at, given the width actually available.
    ///
    /// Subviews are measured unconstrained first, because that is what lets a
    /// chip hug its own text instead of stretching to fill the row — several
    /// Lumii controls carry `.frame(maxWidth: .infinity)` and would swell to
    /// the full width if they were simply offered it.
    ///
    /// A subview whose ideal width is wider than the row is then re-measured
    /// against the width that exists. Without this the layout places it at its
    /// ideal size and it hangs off the edge of the phone, which is what
    /// happened to the closet filters at AX5: a "not worn in a while" menu
    /// wanted 556pt on a 402pt screen. This layout exists to "stay sane when
    /// Dynamic Type doubles the text size" — that is this line.
    private func sizes(for subviews: Subviews, maxWidth: CGFloat) -> [CGSize] {
        subviews.map { subview in
            let ideal = subview.sizeThatFits(.unspecified)
            guard ideal.width > maxWidth else { return ideal }
            return subview.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
        }
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        let sizes = sizes(for: subviews, maxWidth: maxWidth)
        let laidOut = rows(for: sizes, maxWidth: maxWidth)
        let height = laidOut.reduce(0) { $0 + $1.height } + lineSpacing * CGFloat(max(laidOut.count - 1, 0))
        let width = laidOut.map(\.width).max() ?? 0
        return CGSize(width: min(width, maxWidth == .infinity ? width : maxWidth), height: height)
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = sizes(for: subviews, maxWidth: bounds.width)
        let laidOut = rows(for: sizes, maxWidth: bounds.width)
        var y = bounds.minY

        for row in laidOut {
            var x: CGFloat
            switch alignment {
            case .center: x = bounds.minX + (bounds.width - row.width) / 2
            case .trailing: x = bounds.maxX - row.width
            default: x = bounds.minX
            }
            for index in row.indices {
                let size = sizes[index]
                subviews[index].place(
                    at: CGPoint(x: x, y: y + (row.height - size.height) / 2),
                    proposal: ProposedViewSize(size)
                )
                x += size.width + spacing
            }
            y += row.height + lineSpacing
        }
    }
}
