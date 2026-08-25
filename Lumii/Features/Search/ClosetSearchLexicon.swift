import Foundation

// MARK: - Words, with the user's spelling kept

/// One word of the query, lowercased for matching and kept verbatim for quoting.
///
/// Search never shows the normalised form back to the user: a chip says
/// "you wrote \u{201C}isn't black\u{201D}", not "isnt black".
struct SearchToken: Equatable {
    let normalized: String
    let original: String
}

enum SearchTokenizer {
    /// Splits on anything that is not a letter or a number, dropping
    /// apostrophes inside a word so "isn't" and "isnt" are the same token.
    static func tokens(of text: String) -> [SearchToken] {
        var tokens: [SearchToken] = []
        var normalized = ""
        var original = ""

        func flush() {
            if !normalized.isEmpty {
                tokens.append(SearchToken(normalized: normalized, original: original))
            }
            normalized.removeAll()
            original.removeAll()
        }

        for character in text {
            if character.isLetter || character.isNumber {
                normalized.append(contentsOf: character.lowercased())
                original.append(character)
            } else if character == "'" || character == "\u{2019}" || character == "\u{02BC}" {
                original.append(character)
            } else {
                flush()
            }
        }
        flush()
        return tokens
    }
}

// MARK: - The search vocabulary

/// The garment vocabulary Search reads directly, without the language model.
///
/// This exists because `StyleIntelligence` reads *the day* — occasion, movement,
/// warmth, how the user feels — and deliberately says nothing about colours,
/// categories or laundry state. Those are the ordinary, fast, predictable half
/// of search, and they must work with no model at all.
public enum ClosetSearchLexicon {

    /// What one pass over a sentence produced.
    public struct Reading: Sendable, Equatable {
        public var facets: [SearchFacet]
        /// Words no rule claimed, in the user's own spelling and order.
        public var unclaimedWords: [String]
    }

    // MARK: Vocabulary

    /// Colour words Lumii will match against a recorded colour or a name.
    /// Ordinary wardrobe colour language, not a paint chart.
    public static let colourTerms: [String] = [
        "black", "white", "ivory", "cream", "bone", "beige", "sand", "stone", "taupe",
        "grey", "gray", "charcoal", "silver", "navy", "blue", "indigo", "teal",
        "green", "olive", "sage", "khaki", "forest", "red", "burgundy", "wine",
        "rust", "terracotta", "orange", "peach", "pink", "rose", "blush", "purple",
        "plum", "lilac", "lavender", "brown", "chocolate", "tan", "camel", "caramel",
        "yellow", "mustard", "ochre", "gold", "bronze", "copper"
    ]

    static let multiWordColours: [String: String] = [
        "off white": "off-white",
        "navy blue": "navy",
        "dusty rose": "dusty rose",
        "dusty pink": "dusty pink",
        "light blue": "light blue",
        "dark green": "dark green",
        "hot pink": "hot pink"
    ]

    static let categoryTerms: [String: ClosetCategory] = [
        "top": .top, "tops": .top,
        "bottom": .bottom, "bottoms": .bottom,
        "layer": .layer, "layers": .layer,
        "outerwear": .outerwear,
        "shoes": .shoes, "footwear": .shoes,
        "accessory": .accessory, "accessories": .accessory,
        "foundation": .foundation, "foundations": .foundation,
        "underwear": .foundation
    ]

    /// Garment words that map to a role the user actually assigned. Anything
    /// more specific than a role — "boots", "loafers", "trainers" — is left
    /// alone on purpose, so it can fall through to a name search and match the
    /// piece the user actually named rather than widening to every shoe.
    static let roleTerms: [String: GarmentRole] = [
        "jeans": .jeans,
        "trousers": .trousers, "pants": .trousers, "slacks": .trousers,
        "skirt": .skirt, "skirts": .skirt,
        "shorts": .shorts,
        "dress": .dress, "dresses": .dress,
        "jumpsuit": .jumpsuit,
        "tee": .tee, "tees": .tee, "tshirt": .tee,
        "shirt": .shirt, "shirts": .shirt, "blouse": .shirt,
        "cami": .cami, "camisole": .cami,
        "bodysuit": .bodysuit,
        "sweater": .sweater, "sweaters": .sweater, "jumper": .sweater, "knit": .sweater,
        "cardigan": .midLayer, "cardigans": .midLayer, "jacket": .midLayer, "jackets": .midLayer,
        "coat": .outerLayer, "coats": .outerLayer,
        "socks": .socks, "sock": .socks,
        "bra": .bra, "bras": .bra,
        "scarf": .scarf, "hat": .hat, "belt": .belt, "bag": .bag,
        "tights": .hosiery, "hosiery": .hosiery
    ]

    static let multiWordTerms: [String: SearchFacetValue] = [
        "t shirt": .role(.tee),
        "button down": .role(.shirt),
        "base layer": .role(.baseLayer),
        "mid layer": .role(.midLayer),
        "outer layer": .role(.outerLayer),
        "rain layer": .role(.rainLayer),
        "in the laundry": .availability(.laundry),
        "in the wash": .availability(.laundry),
        "in the hamper": .availability(.laundry),
        "at the tailor": .availability(.tailoring),
        "in storage": .availability(.stored),
        "worn but fine": .availability(.wornButRewearable),
        "worn once": .availability(.wornButRewearable),
        "ready to wear": .wearableToday,
        "wearable today": .wearableToday,
        "can wear today": .wearableToday,
        "wear today": .wearableToday,
        "i can wear": .wearableToday
    ]

    static let availabilityTerms: [String: Availability] = [
        "clean": .clean,
        "laundry": .laundry,
        "washing": .laundry,
        "drying": .drying,
        "tailoring": .tailoring,
        "repair": .repair,
        "lent": .lent,
        "packed": .packed,
        "stored": .stored,
        "storage": .stored,
        "listed": .listed,
        "donated": .donated,
        "lost": .lost,
        "missing": .lost
    ]

    /// Cues that flip the next term into an exclusion.
    static let negationCues: Set<String> = [
        "not", "no", "isnt", "arent", "wasnt", "without", "except", "avoid",
        "avoiding", "nothing", "none", "dont", "doesnt", "skip", "minus", "non",
        "anything", "other", "than", "besides", "but"
    ]

    /// Cues that only negate when they sit directly in front of the term, so
    /// "anything but black" negates and "anything black" does not.
    static let weakNegationCues: Set<String> = ["anything", "other", "than", "but", "besides"]

    /// Ordinary sentence scaffolding. Left out of "Lumii could not read this",
    /// because reporting "the" as unreadable is noise, not honesty.
    static let stopWords: Set<String> = [
        "i", "im", "me", "my", "mine", "we", "you", "your", "a", "an", "the",
        "some", "something", "somethings", "thing", "things", "that", "this",
        "those", "these", "is", "are", "am", "be", "was", "were", "do", "does",
        "did", "have", "has", "had", "in", "on", "at", "for", "to", "of", "with",
        "and", "or", "so", "it", "its", "as", "if", "up", "out", "from", "by",
        "can", "could", "would", "should", "will", "want", "wants", "need",
        "needs", "looking", "look", "find", "show", "showing", "give", "get",
        "wear", "wearing", "worn", "put", "please", "piece", "pieces", "item",
        "items", "clothes", "clothing", "closet", "wardrobe", "anything",
        "everything", "all", "any", "one", "ones", "there", "here", "what",
        "which", "who", "when", "how", "much", "very", "really", "just", "still",
        "about", "into", "over", "under", "than", "then", "them", "they",
        "but", "other", "besides"
    ]

    // MARK: Reading

    /// Reads a query into filters, leaving every word it did not claim behind
    /// so nothing can be silently dropped.
    public static func read(_ text: String) -> Reading {
        let tokens = SearchTokenizer.tokens(of: text)
        guard !tokens.isEmpty else { return Reading(facets: [], unclaimedWords: []) }

        var claimed = [Bool](repeating: false, count: tokens.count)
        var facets: [SearchFacet] = []

        func quoted(from start: Int, to end: Int) -> String {
            tokens[start..<end].map(\.original).joined(separator: " ")
        }

        /// Looks back for a negation cue and claims it, so "not" is never left
        /// behind as an unread word.
        func negation(before start: Int) -> (isExcluded: Bool, quoteStart: Int) {
            var index = start - 1
            var quoteStart = start
            var isExcluded = false
            var steps = 0
            while index >= 0, steps < 2 {
                let word = tokens[index].normalized
                let isDirect = index == start - 1
                if negationCues.contains(word), isDirect || !weakNegationCues.contains(word) {
                    isExcluded = true
                    claimed[index] = true
                    quoteStart = index
                    index -= 1
                    steps += 1
                    continue
                }
                break
            }
            return (isExcluded, quoteStart)
        }

        func add(_ value: SearchFacetValue, from start: Int, to end: Int) {
            let (isExcluded, quoteStart) = negation(before: start)
            for index in start..<end { claimed[index] = true }
            facets.append(
                SearchFacet(
                    value: value,
                    isExcluded: isExcluded,
                    origin: .readFromText(quoted: quoted(from: quoteStart, to: end))
                )
            )
        }

        // Longest phrases first, so "in the laundry" is never read as "laundry".
        for length in stride(from: 3, through: 1, by: -1) {
            var start = 0
            while start + length <= tokens.count {
                defer { start += 1 }
                guard !claimed[start..<(start + length)].contains(true) else { continue }
                let phrase = tokens[start..<(start + length)].map(\.normalized).joined(separator: " ")

                if let value = multiWordTerms[phrase] {
                    add(value, from: start, to: start + length)
                } else if let colour = multiWordColours[phrase] {
                    add(.colour(colour), from: start, to: start + length)
                } else if length == 1 {
                    if let availability = availabilityTerms[phrase] {
                        add(.availability(availability), from: start, to: start + 1)
                    } else if let category = categoryTerms[phrase] {
                        add(.category(category), from: start, to: start + 1)
                    } else if let role = roleTerms[phrase] {
                        add(.role(role), from: start, to: start + 1)
                    } else if colourTerms.contains(phrase) {
                        add(.colour(phrase), from: start, to: start + 1)
                    }
                }
            }
        }

        let unclaimed = tokens.enumerated()
            .filter { !claimed[$0.offset] && !stopWords.contains($0.element.normalized) }
            .map(\.element.original)

        return Reading(facets: facets, unclaimedWords: unclaimed)
    }

    /// Whether a piece of text names any colour Lumii knows. Used to tell
    /// "this is not black" apart from "Lumii has no idea what colour this is",
    /// which are different answers and must not be collapsed.
    public static func mentionsAColour(_ text: String) -> Bool {
        let words = Set(SearchTokenizer.tokens(of: text).map(\.normalized))
        if !words.isDisjoint(with: Set(colourTerms)) { return true }
        let normalized = SearchTokenizer.tokens(of: text).map(\.normalized).joined(separator: " ")
        return multiWordColours.keys.contains { normalized.contains($0) }
    }
}
