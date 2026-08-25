import Foundation

/// The small, deterministic vocabulary the reference reader works from.
///
/// It lives in `Domain` on purpose: reading "cream cardigan over a slip dress"
/// into two garment ideas is not an intelligence feature, it is the floor the
/// feature stands on. The on-device model can add to this reading; nothing here
/// depends on the model being available.
public enum ReferenceVocabulary {

    /// Words that carry no styling meaning on their own.
    public static let stopWords: Set<String> = [
        "the", "and", "with", "over", "under", "onto", "into", "that", "this",
        "then", "from", "for", "but", "her", "his", "its", "are", "was", "were",
        "very", "just", "some", "kind", "sort", "look", "looks", "wearing",
        "worn", "wear", "outfit", "outfits", "style", "styled", "styling",
        "something", "someone", "she", "they", "them", "all", "top"
    ]

    /// Colour names Lumii can recognise in a sentence.
    public static let colourWords: Set<String> = [
        "black", "white", "cream", "ivory", "bone", "ecru", "oatmeal", "beige",
        "tan", "camel", "brown", "chocolate", "taupe", "grey", "gray",
        "charcoal", "navy", "blue", "denim", "indigo", "green", "olive", "sage",
        "forest", "khaki", "red", "burgundy", "wine", "rust", "terracotta",
        "orange", "pink", "rose", "blush", "purple", "lilac", "lavender",
        "yellow", "mustard", "gold", "silver"
    ]

    /// Words about how a shape sits on the body.
    public static let proportionWords: Set<String> = [
        "cropped", "oversized", "longline", "fitted", "boxy", "wide", "slim",
        "high-waisted", "highwaisted", "tucked", "half-tuck", "flowing",
        "column", "voluminous", "straight", "relaxed"
    ]

    /// Words about the energy of a look rather than its construction.
    public static let moodWords: Set<String> = [
        "quiet", "loud", "soft", "sharp", "polished", "undone", "effortless",
        "easy", "crisp", "elegant", "minimal", "romantic", "sporty", "sleek",
        "cosy", "cozy", "playful", "serious", "warm", "cool"
    ]

    /// Phrases that describe how colours sit together.
    public static let colourRelationshipWords: Set<String> = [
        "tonal", "monochrome", "matching", "contrast", "contrasting", "clashing", "neutral", "neutrals"
    ]

    /// Words that say one thing is worn over another.
    public static let layeringConnectives: [String] = [" over ", " under ", " on top of ", " beneath ", " layered "]

    /// Garment nouns and the role each one plays. Singular keys; the reader
    /// also tries the singular form of a plural word.
    public static let roleNouns: [String: GarmentRole] = [
        "tee": .tee, "t-shirt": .tee, "tshirt": .tee,
        "shirt": .shirt, "blouse": .shirt, "button-down": .shirt, "buttondown": .shirt,
        "cami": .cami, "camisole": .cami, "tank": .cami,
        "bodysuit": .bodysuit,
        "sweater": .sweater, "jumper": .sweater, "knit": .sweater, "pullover": .sweater,
        "trouser": .trousers, "trousers": .trousers, "pant": .trousers, "pants": .trousers, "chino": .trousers,
        "jean": .jeans, "jeans": .jeans,
        "skirt": .skirt,
        "short": .shorts, "shorts": .shorts,
        "dress": .dress, "gown": .dress, "slipdress": .dress,
        "jumpsuit": .jumpsuit, "boilersuit": .jumpsuit,
        "cardigan": .midLayer, "overshirt": .overshirt, "shacket": .overshirt,
        "vest": .midLayer, "waistcoat": .midLayer,
        "blazer": .outerLayer, "jacket": .outerLayer, "coat": .outerLayer, "trench": .outerLayer, "parka": .outerLayer,
        "raincoat": .rainLayer, "anorak": .rainLayer,
        "boot": .shoes, "boots": .shoes, "shoe": .shoes, "shoes": .shoes,
        "loafer": .shoes, "loafers": .shoes, "trainer": .shoes, "trainers": .shoes,
        "sneaker": .shoes, "sneakers": .shoes, "heel": .shoes, "heels": .shoes,
        "sandal": .shoes, "sandals": .shoes, "flat": .shoes, "flats": .shoes,
        "sock": .socks, "socks": .socks, "tights": .hosiery, "hosiery": .hosiery,
        "slip": .slip, "bralette": .bralette,
        "belt": .belt, "bag": .bag, "tote": .bag, "purse": .bag,
        "scarf": .scarf, "hat": .hat, "cap": .hat, "sunglasses": .glasses,
        "necklace": .jewelry, "earrings": .jewelry, "jewellery": .jewelry, "jewelry": .jewelry
    ]

    /// The role a single word names, if it names one.
    public static func role(forWord word: String) -> GarmentRole? {
        let lowered = word.lowercased()
        if let role = roleNouns[lowered] { return role }
        if lowered.hasSuffix("s"), let role = roleNouns[String(lowered.dropLast())] { return role }
        return nil
    }
}

/// Reads a reference the user described in their own words into editable
/// styling ideas.
///
/// Two rules hold throughout:
///
/// 1. **The user's sentence is never touched.** It stays verbatim in
///    `StyleReference.note`; everything this produces is a separate, derived
///    reading carrying `DerivedProvenance.textInferred` and its confidence.
/// 2. **Nothing here is a claim about a garment.** An ingredient is Lumii's
///    translation of a description, editable and refusable.
public struct ReferenceReading: Sendable {

    public init() {}

    /// Editable styling ideas read out of a typed description.
    ///
    /// Returns an empty array for an empty or meaningless sentence — a real,
    /// honest answer, and the reason the caller must handle "nothing read".
    public func ingredients(from text: String, at date: Date = Date()) -> [StylingIngredient] {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        let lowered = trimmed.lowercased()
        let isLayered = ReferenceVocabulary.layeringConnectives.contains { lowered.contains($0) }

        var ingredients: [StylingIngredient] = []
        var claimedRoles: Set<GarmentRole> = []

        for clause in clauses(of: trimmed) {
            let words = words(in: clause)
            guard let match = words.compactMap({ word -> (String, GarmentRole)? in
                ReferenceVocabulary.role(forWord: word).map { (word, $0) }
            }).first else { continue }

            guard !claimedRoles.contains(match.1) else { continue }
            claimedRoles.insert(match.1)

            let hasColour = words.contains { ReferenceVocabulary.colourWords.contains($0) }
            let confidence: Confidence = hasColour || words.count > 1 ? .high : .medium
            ingredients.append(
                StylingIngredient(
                    kind: isLayered && ingredients.count > 0 ? .layering : .silhouette,
                    description: .derived(clause, from: .textInferred, confidence: confidence),
                    role: match.1
                )
            )
        }

        let allWords = words(in: trimmed)
        let colours = orderedMatches(of: ReferenceVocabulary.colourWords, in: allWords)
        let relationshipWords = orderedMatches(of: ReferenceVocabulary.colourRelationshipWords, in: allWords)

        if colours.count >= 2 || !relationshipWords.isEmpty {
            let phrase: String
            if colours.count >= 2 {
                phrase = colours.joined(separator: " with ")
            } else {
                phrase = relationshipWords.joined(separator: ", ")
            }
            ingredients.append(
                StylingIngredient(
                    kind: .colorRelationship,
                    description: .derived(phrase, from: .textInferred, confidence: colours.count >= 2 ? .high : .medium)
                )
            )
        }

        let proportions = orderedMatches(of: ReferenceVocabulary.proportionWords, in: allWords)
        if !proportions.isEmpty {
            ingredients.append(
                StylingIngredient(
                    kind: .proportion,
                    description: .derived(proportions.joined(separator: ", "), from: .textInferred, confidence: .medium)
                )
            )
        }

        let moods = orderedMatches(of: ReferenceVocabulary.moodWords, in: allWords)
        if !moods.isEmpty {
            ingredients.append(
                StylingIngredient(
                    kind: .mood,
                    description: .derived(moods.joined(separator: ", "), from: .textInferred, confidence: .low)
                )
            )
        }

        return ingredients
    }

    /// A reference built from a typed description, with the user's wording kept
    /// verbatim and Lumii's reading held separately beside it.
    public func reference(
        describedAs text: String,
        sourceType: ReferenceSourceType = .textDescription,
        localSourceReference: LocalImageReference? = nil,
        addedAt: Date = Date()
    ) -> StyleReference {
        StyleReference(
            sourceType: sourceType,
            localSourceReference: localSourceReference,
            note: text,
            ingredients: ingredients(from: text, at: addedAt),
            addedAt: addedAt
        )
    }

    // MARK: Splitting

    /// Breaks a sentence into the phrases that each describe one thing.
    func clauses(of text: String) -> [String] {
        var working = [text]
        for separator in [",", ";", ".", " over ", " under ", " on top of ", " beneath ", " with ", " and ", " plus "] {
            working = working.flatMap { $0.components(separatedBy: separator) }
        }
        return working
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private func words(in text: String) -> [String] {
        text
            .lowercased()
            .split(whereSeparator: { !$0.isLetter && $0 != "-" })
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "-")) }
            .filter { !$0.isEmpty }
    }

    /// The listed words that appear, in the order the sentence used them, with
    /// no repeats.
    private func orderedMatches(of vocabulary: Set<String>, in words: [String]) -> [String] {
        var seen: Set<String> = []
        var result: [String] = []
        for word in words where vocabulary.contains(word) && !seen.contains(word) {
            seen.insert(word)
            result.append(word)
        }
        return result
    }
}
