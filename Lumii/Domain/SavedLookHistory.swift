import Foundation

/// Presentation-safe ordering for local saved looks. A saved date is a known
/// fact; this type never turns it into a claimed wear date.
public enum SavedLookHistory {
    public static func ordered(_ looks: [SavedOutfit]) -> [SavedOutfit] {
        looks.sorted { lhs, rhs in
            lhs.savedAt == rhs.savedAt ? lhs.id.uuidString > rhs.id.uuidString : lhs.savedAt > rhs.savedAt
        }
    }
}
