import Foundation

/// The phrase tables for reading an edit to a look that already exists.
///
/// Kept apart from `StyleLexicon` because the two answer different questions.
/// "warmer" in a fresh request is barely a signal; said to a look on screen it
/// is a complete instruction.
enum FollowUpLexicon {

    // MARK: Adjustments

    struct AdjustmentRule: Sendable {
        let phrase: String
        let axis: AdjustmentAxis
        let direction: AdjustmentDirection
    }

    /// Longest phrase first, so "less warm" is never read as "warm".
    static let adjustments: [AdjustmentRule] = {
        let table: [(AdjustmentAxis, AdjustmentDirection, [String])] = [
            (.warmth, .more, ["warmer", "more warm", "add a layer", "cosier", "cozier", "too cold", "need a coat", "bundle up"]),
            (.warmth, .less, ["lighter", "cooler", "less warm", "too warm", "too hot", "take a layer off", "lose a layer"]),
            (.formality, .more, ["dressier", "smarter", "more formal", "fancier", "dress it up", "more dressed up"]),
            (.formality, .less, ["more casual", "less formal", "dress it down", "more relaxed", "too formal", "too dressy"]),
            (.coverage, .more, ["more covered", "cover up", "more coverage", "longer", "less skin", "too revealing"]),
            (.coverage, .less, ["less covered", "shorter", "less coverage", "more skin", "too covered up"]),
            (.comfort, .more, ["comfier", "more comfortable", "softer", "more comfy"]),
            (.support, .more, ["more supportive", "more support", "more structured", "needs more support"]),
            (.boldness, .more, ["bolder", "less basic", "less boring", "more interesting", "more fun", "more exciting"]),
            (.boldness, .less, ["less bold", "tone it down", "more basic", "simpler", "plainer", "calmer", "too much"]),
            (.effort, .less, ["quicker", "faster", "less effort", "easier", "too fussy"]),
            (.effort, .more, ["more effort", "more polished", "more of a look"]),
            (.movement, .more, ["easier to move", "more freedom", "less restrictive", "more room", "freer"])
        ]
        return table
            .flatMap { axis, direction, phrases in
                phrases.map { AdjustmentRule(phrase: $0, axis: axis, direction: direction) }
            }
            .sorted { $0.phrase.count != $1.phrase.count ? $0.phrase.count > $1.phrase.count : $0.phrase < $1.phrase }
    }()

    // MARK: Questions

    struct InterrogationRule: Sendable {
        let phrase: String
        let kind: InterrogationKind
    }

    static let interrogations: [InterrogationRule] = {
        let table: [(InterrogationKind, [String])] = [
            (.failureModes, ["what fails", "what could go wrong", "what might go wrong", "what breaks", "what happens if", "if i sit", "when i sit", "will this hold up", "what would ruin this"]),
            (.dependencies, ["what bra", "which bra", "what do i wear under", "what goes under", "what underwear", "what do i need underneath", "whats underneath"]),
            (.weatherFit, ["warm enough", "will i be cold", "will i be warm", "too cold for", "will i freeze", "cold enough"]),
            (.reasoning, ["why this", "why that", "why these", "why did you", "why is", "why the", "explain this", "explain that"])
        ]
        return table
            .flatMap { kind, phrases in phrases.map { InterrogationRule(phrase: $0, kind: kind) } }
            .sorted { $0.phrase.count != $1.phrase.count ? $0.phrase.count > $1.phrase.count : $0.phrase < $1.phrase }
    }()

    /// Asking to see the same look under different conditions.
    static let reframeCues: [String] = [
        "what would it look like", "what does it look like", "show me with", "show me without",
        "same but with", "same but without", "what if i", "what if it"
    ].sorted { $0.count != $1.count ? $0.count > $1.count : $0 < $1 }

    // MARK: Garments

    /// A word for a piece of an outfit, and where it sits when the look on
    /// screen does not tell us otherwise.
    struct GarmentWord: Sendable {
        let word: String
        let slot: OutfitLayerSlot
        let role: GarmentRole
    }

    /// Longest word first, so "sports bra" resolves before "bra".
    static let garmentWords: [GarmentWord] = {
        let table: [(OutfitLayerSlot, GarmentRole, [String])] = [
            (.foundation, .bra, ["bra", "bralette", "sports bra"]),
            (.foundation, .shapewear, ["shapewear", "spanx"]),
            (.foundation, .hosiery, ["tights", "hosiery", "stockings"]),
            (.foundation, .slip, ["slip"]),
            (.foundation, .underwear, ["underwear", "knickers", "briefs"]),
            (.mainGarment, .trousers, ["trousers", "pants", "slacks"]),
            (.mainGarment, .jeans, ["jeans", "denim"]),
            (.mainGarment, .skirt, ["skirt"]),
            (.mainGarment, .shorts, ["shorts"]),
            (.mainGarment, .dress, ["dress"]),
            (.mainGarment, .jumpsuit, ["jumpsuit"]),
            (.mainGarment, .shirt, ["shirt", "blouse"]),
            (.mainGarment, .tee, ["tee", "t shirt", "tshirt"]),
            (.mainGarment, .sweater, ["sweater", "jumper", "knit"]),
            (.mainGarment, .cami, ["cami", "camisole", "vest top"]),
            (.mainGarment, .bodysuit, ["bodysuit"]),
            (.functionalLayer, .outerLayer, ["jacket", "coat", "blazer", "parka"]),
            (.functionalLayer, .midLayer, ["cardigan", "hoodie", "fleece"]),
            (.functionalLayer, .overshirt, ["overshirt", "shacket"]),
            (.functionalLayer, .thermal, ["thermal", "thermals"]),
            (.functionalLayer, .rainLayer, ["raincoat", "rain jacket"]),
            (.footSystem, .shoes, ["shoes", "boots", "heels", "sneakers", "trainers", "sandals", "flats", "loafers"]),
            (.footSystem, .socks, ["socks"]),
            (.accessory, .bag, ["bag", "handbag", "tote", "backpack"]),
            (.accessory, .belt, ["belt"]),
            (.accessory, .scarf, ["scarf"]),
            (.accessory, .hat, ["hat", "cap", "beanie"]),
            (.accessory, .jewelry, ["jewelry", "jewellery", "earrings", "necklace", "rings"]),
            (.practicalExtra, .rainLayer, ["umbrella"])
        ]
        return table
            .flatMap { slot, role, words in words.map { GarmentWord(word: $0, slot: slot, role: role) } }
            .sorted { $0.word.count != $1.word.count ? $0.word.count > $1.word.count : $0.word < $1.word }
    }()

    // MARK: What the words in front of a garment ask for

    static let pinCues: Set<String> = [
        "keep", "keeping", "same", "love", "like", "leave", "stay", "staying",
        "still", "obviously", "definitely"
    ]

    static let removalCues: Set<String> = [
        "lose", "without", "off", "drop", "ditch", "skip", "remove", "no",
        "not", "dont", "cant", "forget", "minus"
    ]

    static let replacementCues: Set<String> = [
        "different", "other", "another", "new", "swap", "change", "instead",
        "alternative", "else", "switch"
    ]

    /// The session constraints an adjustment introduces.
    ///
    /// Shared by both parsers: the on-device model and the rules parser must
    /// mean exactly the same thing by "warmer", or the fallback would quietly
    /// change the answer.
    static func constraints(
        for axis: AdjustmentAxis,
        direction: AdjustmentDirection,
        quote: String,
        inheriting understanding: StyleUnderstanding?
    ) -> [ExtractedConstraint] {
        let evidence = TextEvidence(
            quotedPhrase: quote,
            rationale: "you asked for \(direction.displayName) \(axis.displayName)"
        )
        func chip(_ value: ConstraintValue, _ confidence: Confidence = .medium) -> ExtractedConstraint {
            ExtractedConstraint(value: value, confidence: confidence, evidence: evidence)
        }

        switch (axis, direction) {
        case (.warmth, let direction):
            let current = understanding?.activeConstraints
                .compactMap { constraint -> WarmthNeed? in
                    if case .warmth(let need) = constraint.value { return need } else { return nil }
                }
                .first ?? .mild
            let next = direction == .more ? current.oneStepWarmer : current.oneStepCooler
            return [chip(.warmth(next), .high)]
        case (.formality, .more): return [chip(.intent(.preppyPolished))]
        case (.formality, .less): return [chip(.intent(.effortless))]
        case (.coverage, .more): return [chip(.coverage(.moreCoverage), .high)]
        case (.coverage, .less): return [chip(.coverage(.lessCoverage), .high)]
        case (.comfort, .more): return [chip(.comfort(.softFabricOnly)), chip(.comfort(.looseWaistband))]
        case (.comfort, .less): return []
        case (.support, .more): return [chip(.comfort(.supportive), .high)]
        case (.support, .less): return []
        case (.boldness, .more): return [chip(.intent(.experimental))]
        case (.boldness, .less): return [chip(.intent(.invisible))]
        case (.effort, .more): return [chip(.effortScope(.fullLook), .high)]
        case (.effort, .less): return [chip(.effortScope(.fastClothesAndShoes), .high)]
        case (.movement, .more): return [chip(.intent(.physicallyUnrestricted), .high)]
        case (.movement, .less): return []
        }
    }
}
