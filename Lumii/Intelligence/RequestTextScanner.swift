import Foundation

/// A normalised view of the user's sentence that can still quote it.
///
/// Normalisation is one-directional and non-destructive: the original string is
/// held untouched, and every normalised character remembers which stretch of the
/// original it came from. That is what lets a chip say
/// "you wrote \u{201C}we're bowling\u{201D}" rather than
/// "you wrote \u{201C}were bowling\u{201D}".
struct RequestTextScanner {

    /// Lowercase, apostrophe-free, punctuation collapsed to single spaces.
    /// "I'm bloated, we're bowling." -> "im bloated were bowling"
    let normalized: [Character]
    /// The user's string, exactly as typed.
    let original: String

    private let starts: [String.Index]
    private let ends: [String.Index]
    /// Positions in `normalized` where the user's punctuation ended a clause.
    /// A negation cue does not reach across one: "not too dressy, quick" is a
    /// complaint about dressiness followed by a separate request for speed.
    private let clauseBreaks: Set<Int>
    /// Stretches already claimed by a longer phrase, so a shorter phrase inside
    /// one cannot fire a second time. This is what stops "hot" matching inside
    /// "look hot", and "stomach" inside "not thinking about my stomach".
    private var consumed: [Bool]

    init(_ text: String) {
        original = text
        var characters: [Character] = []
        var startIndices: [String.Index] = []
        var endIndices: [String.Index] = []

        var index = text.startIndex
        var pendingSeparatorStart: String.Index?
        var pendingSeparatorEnd: String.Index?
        var pendingSeparatorEndsClause = false
        var breaks: Set<Int> = []

        func flushSeparator() {
            guard let start = pendingSeparatorStart, let end = pendingSeparatorEnd else { return }
            // Never lead with a separator; runs collapse to exactly one space.
            if !characters.isEmpty {
                if pendingSeparatorEndsClause { breaks.insert(characters.count) }
                characters.append(" ")
                startIndices.append(start)
                endIndices.append(end)
            }
            pendingSeparatorStart = nil
            pendingSeparatorEnd = nil
            pendingSeparatorEndsClause = false
        }

        while index < text.endIndex {
            let character = text[index]
            let next = text.index(after: index)
            if character.isLetter || character.isNumber {
                flushSeparator()
                for lowered in character.lowercased() {
                    characters.append(lowered)
                    startIndices.append(index)
                    endIndices.append(next)
                }
            } else if character == "'" || character == "\u{2019}" || character == "\u{02BC}" {
                // Apostrophes are dropped rather than turned into a break, so
                // "don't" and "dont" are the same word to the lexicon.
                if characters.isEmpty { /* leading apostrophe: ignore */ }
            } else {
                if pendingSeparatorStart == nil { pendingSeparatorStart = index }
                pendingSeparatorEnd = next
                if Self.clauseEnders.contains(character) { pendingSeparatorEndsClause = true }
            }
            index = next
        }
        // A trailing separator is dropped: it carries no meaning.

        normalized = characters
        starts = startIndices
        ends = endIndices
        clauseBreaks = breaks
        consumed = Array(repeating: false, count: characters.count)
    }

    /// Punctuation the user uses to end one thought and start another.
    private static let clauseEnders: Set<Character> = [",", ".", ";", ":", "!", "?", "\n", "\u{2014}"]

    /// Words that start a new thought without punctuation. Treated as clause
    /// boundaries so "not too dressy but quick" does not read as a rejection
    /// of speed.
    private static let clauseConjunctions: Set<String> = ["but", "and", "then", "so", "because", "although", "plus"]

    var normalizedText: String { String(normalized) }
    var isEmpty: Bool { normalized.isEmpty }

    // MARK: Matching

    /// Word-boundary matches of `phrase`, skipping any stretch already claimed.
    func matches(of phrase: String) -> [Range<Int>] {
        let needle = Array(phrase)
        guard !needle.isEmpty, needle.count <= normalized.count else { return [] }
        var found: [Range<Int>] = []
        var start = 0
        while start + needle.count <= normalized.count {
            defer { start += 1 }
            guard normalized[start] == needle[0] else { continue }
            guard start == 0 || normalized[start - 1] == " " else { continue }
            let end = start + needle.count
            guard end == normalized.count || normalized[end] == " " else { continue }
            var isMatch = true
            for offset in 0..<needle.count where normalized[start + offset] != needle[offset] {
                isMatch = false
                break
            }
            guard isMatch else { continue }
            guard !(start..<end).contains(where: { consumed[$0] }) else { continue }
            found.append(start..<end)
        }
        return found
    }

    func containsUnconsumed(_ phrase: String) -> Bool { !matches(of: phrase).isEmpty }

    mutating func claim(_ range: Range<Int>) {
        for position in range { consumed[position] = true }
    }

    // MARK: Quoting

    /// The user's own words for a normalised range, punctuation and casing
    /// intact.
    func quote(_ range: Range<Int>) -> String {
        guard let lower = range.first, let upper = range.last,
              lower < starts.count, upper < ends.count else { return "" }
        return String(original[starts[lower]..<ends[upper]])
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: Context around a match

    /// The `count` normalised words immediately before a match, stopping at the
    /// start of the clause the match sits in.
    ///
    /// The clause boundary matters: cues read backwards from a phrase, and a
    /// cue belonging to the previous thought is not a cue about this one.
    func wordsBefore(_ range: Range<Int>, count: Int) -> [String] {
        guard let lower = range.first, lower > 0 else { return [] }
        var clauseStart = 0
        for position in clauseBreaks where position < lower {
            clauseStart = max(clauseStart, position + 1)
        }
        let prefix = String(normalized[clauseStart..<lower])
        var words = prefix.split(separator: " ").map(String.init)
        if let conjunction = words.lastIndex(where: Self.clauseConjunctions.contains) {
            words = Array(words[(conjunction + 1)...])
        }
        return Array(words.suffix(count))
    }

    /// The `count` normalised words immediately after a match.
    func wordsAfter(_ range: Range<Int>, count: Int) -> [String] {
        let upper = range.upperBound
        guard upper < normalized.count else { return [] }
        let suffix = String(normalized[upper..<normalized.count])
        let words = suffix.split(separator: " ").map(String.init)
        return Array(words.prefix(count))
    }

    /// Whether the words just before a match negate it ("not too dressy").
    func isNegated(_ range: Range<Int>, cues: Set<String>, lookBack: Int = 4) -> Bool {
        !wordsBefore(range, count: lookBack).filter(cues.contains).isEmpty
    }

    /// Whether the words just before a match hedge it ("I'll probably take photos").
    func hedgeWord(before range: Range<Int>, cues: Set<String>, lookBack: Int = 3) -> String? {
        wordsBefore(range, count: lookBack).last(where: cues.contains)
    }

    /// Where in the sentence a match sits, used to order sequential activities.
    func position(of range: Range<Int>) -> Int { range.lowerBound }
}
