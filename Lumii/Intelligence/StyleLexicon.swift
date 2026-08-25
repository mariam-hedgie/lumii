import Foundation

// MARK: - What a phrase licenses

/// The reading one phrase makes available.
///
/// Deliberately not "a constraint": several phrases produce more than one
/// constraint ("bloated" implies a waistband wish as well as a body state),
/// some produce an activity with its own physical demands, and some produce
/// only a question.
enum RuleOutcome: Sendable {
    /// One or more constraints, each becoming its own editable chip.
    case constraints([ConstraintValue])
    /// A constraint Lumii leans towards, with the readings it could not rule
    /// out travelling alongside it.
    case leaning(ConstraintValue, alternatives: [ConstraintValue])
    /// Something the user said they would be doing.
    case activity(ActivityProfile)
    /// A word with more than one live meaning. Becomes a question, never a
    /// constraint.
    case ambiguity(question: String, candidates: [ConstraintValue])
    /// A stretch of time, resolved against the moment the request was made.
    case timeSpan(TimeSpanRule)
}

/// What an activity physically asks of what you are wearing.
struct ActivityProfile: Sendable {
    let movement: [MovementDemand]
    let comfort: [ComfortPriority]
    /// Plain language for "why did bowling put 'reaching' on the list?".
    let rationale: String

    init(movement: [MovementDemand] = [], comfort: [ComfortPriority] = [], rationale: String) {
        self.movement = movement
        self.comfort = comfort
        self.rationale = rationale
    }
}

/// How a negation cue just before the phrase changes its reading.
enum NegationBehaviour: Sendable {
    /// "not too dressy" — the reading becomes something to avoid.
    case excludes
    /// The phrase already carries its own negation ("nothing tight"), so a cue
    /// in front of it is part of the phrase rather than a reversal of it.
    case ignore
}

/// One phrase and the reading it licenses.
struct LexicalRule: Sendable {
    let phrase: String
    let outcome: RuleOutcome
    let confidence: Confidence
    /// Why this rule fired, in the words a chip would use.
    let rationale: String
    let negation: NegationBehaviour

    init(
        _ phrase: String,
        _ outcome: RuleOutcome,
        confidence: Confidence = .medium,
        rationale: String,
        negation: NegationBehaviour = .excludes
    ) {
        self.phrase = phrase
        self.outcome = outcome
        self.confidence = confidence
        self.rationale = rationale
        self.negation = negation
    }
}

// MARK: - Time spans

/// A stretch of time named in words, which only becomes a `TimeWindow` once it
/// is resolved against the moment the request was made.
enum TimeSpanRule: Sendable, Equatable, Hashable {
    case allDay
    case hours(Double)
    case partOfDay(startHour: Int, endHour: Int)
    case untilLate

    func resolve(in moment: RequestMoment) -> TimeWindow {
        switch self {
        case .allDay:
            TimeWindow(start: moment.today(atHour: 8), end: moment.today(atHour: 22))
        case .hours(let count):
            TimeWindow(start: moment.now, end: moment.now.addingTimeInterval(count * 3600))
        case .partOfDay(let startHour, let endHour):
            TimeWindow(start: moment.today(atHour: startHour), end: moment.today(atHour: endHour))
        case .untilLate:
            TimeWindow(start: moment.now, end: moment.today(atHour: 24))
        }
    }
}

// MARK: - Cue words

enum StyleCues {
    /// Words that turn the phrase after them into something to avoid.
    static let negation: Set<String> = [
        "not", "no", "dont", "doesnt", "didnt", "cant", "cannot", "wont",
        "without", "avoid", "avoiding", "nothing", "never", "skip", "skipping",
        "rather", "isnt", "arent", "less"
    ]

    /// Words that make the phrase after them a maybe rather than a fact.
    static let hedge: Set<String> = [
        "probably", "maybe", "might", "possibly", "perhaps", "likely",
        "may", "could", "guess", "think", "if", "prob", "sort", "kind"
    ]

    /// Words that mean the speaker is talking about themselves rather than the
    /// weather. "I'm freezing" is a body state; "it's freezing" is a forecast.
    static let firstPerson: Set<String> = ["im", "i", "ive", "feeling", "feel", "my", "me", "am"]

    /// Words that mean the speaker is talking about the day outside.
    static let weatherSubject: Set<String> = ["its", "it", "outside", "out", "weather", "today", "forecast", "supposed"]
}

// MARK: - The lexicon

/// The phrase table the deterministic parser reads with.
///
/// Every entry carries the plain-language reason it exists, because that reason
/// is what a chip shows when the user asks "why is this here?". A rule with no
/// defensible reason should not be in the table.
enum StyleLexicon {

    /// Every rule, longest phrase first, so a long phrase always claims its
    /// words before a shorter one inside it can fire.
    static let all: [LexicalRule] = {
        var rules: [LexicalRule] = []
        rules += bodyFocus
        rules += bodyState
        rules += comfort
        rules += coverage
        rules += warmth
        rules += movement
        rules += activities
        rules += occasions
        rules += intents
        rules += effortScope
        rules += timeSpans
        rules += ambiguities
        return rules.sorted {
            $0.phrase.count != $1.phrase.count ? $0.phrase.count > $1.phrase.count : $0.phrase < $1.phrase
        }
    }()

    // MARK: "not thinking about my ..."

    /// The single most load-bearing family of phrases in the product.
    ///
    /// "I don't want to be thinking about my stomach" is not a request for less
    /// coverage and it is not a negation of anything — it is a request for
    /// clothes that stay where they are put. Matching the whole phrase is also
    /// what stops the bare word "stomach" firing a second, contradictory rule.
    static let bodyFocus: [LexicalRule] = {
        let templates = [
            "not be thinking about my",
            "not thinking about my",
            "not think about my",
            "not have to think about my",
            "dont want to think about my",
            "dont have to think about my",
            "dont want to be thinking about my",
            "without thinking about my",
            "not be worrying about my",
            "not worrying about my",
            "not worry about my",
            "not fussing with my",
            "not have to fuss with my",
            "not pulling at my",
            "not tugging at my",
            "not adjusting my",
            "forget about my",
            "not conscious of my"
        ]
        let parts: [(words: [String], outcome: [ConstraintValue], rationale: String)] = [
            (
                ["stomach", "belly", "tummy", "midsection", "middle", "waist", "bloat"],
                [.coverage(.coverStomach), .comfort(.noTightBand), .comfort(.looseWaistband)],
                "clothes that sit still over the middle are what stops you thinking about it"
            ),
            (
                ["arms", "upper arms"],
                [.coverage(.coverArms)],
                "you asked not to be thinking about your arms"
            ),
            (
                ["legs", "thighs"],
                [.coverage(.coverLegs), .comfort(.noTightBand)],
                "you asked not to be thinking about your legs"
            ),
            (
                ["back", "bra", "straps"],
                [.coverage(.coverBack), .comfort(.supportive)],
                "a foundation that stays put is what stops you checking it"
            ),
            (
                ["body", "myself", "outfit", "clothes"],
                [.comfort(.noTightBand), .intent(.physicallyUnrestricted)],
                "you asked for something you can stop managing"
            )
        ]
        var rules: [LexicalRule] = []
        for template in templates {
            for part in parts {
                for word in part.words {
                    rules.append(
                        LexicalRule(
                            "\(template) \(word)",
                            .constraints(part.outcome),
                            confidence: .medium,
                            rationale: part.rationale,
                            negation: .ignore
                        )
                    )
                }
            }
        }
        return rules
    }()

    // MARK: Body state

    /// How the user says their own body feels. Lumii never infers one of these
    /// from anything other than the user's own words.
    static let bodyState: [LexicalRule] = [
        LexicalRule("bloated", .constraints([.bodyState(.bloated), .comfort(.looseWaistband)]),
                    confidence: .high,
                    rationale: "bloating usually means a waistband you can forget about", negation: .ignore),
        LexicalRule("so bloated", .constraints([.bodyState(.bloated), .comfort(.looseWaistband), .comfort(.noTightBand)]),
                    confidence: .high,
                    rationale: "bloating usually means a waistband you can forget about", negation: .ignore),
        LexicalRule("puffy", .constraints([.bodyState(.swollen), .comfort(.looseWaistband)]),
                    confidence: .medium, rationale: "you said you're puffy today", negation: .ignore),
        LexicalRule("swollen", .constraints([.bodyState(.swollen), .comfort(.noTightBand)]),
                    confidence: .high, rationale: "you said you're swollen today", negation: .ignore),
        LexicalRule("tender", .constraints([.bodyState(.tender), .comfort(.softFabricOnly)]),
                    confidence: .high, rationale: "tenderness means soft fabric first", negation: .ignore),
        LexicalRule("sore", .constraints([.bodyState(.tender)]),
                    confidence: .medium, rationale: "you said you're sore today", negation: .ignore),
        LexicalRule("cramps", .constraints([.bodyState(.tender), .comfort(.looseWaistband)]),
                    confidence: .medium, rationale: "cramps usually mean nothing pressing on the middle", negation: .ignore),
        LexicalRule("cramping", .constraints([.bodyState(.tender), .comfort(.looseWaistband)]),
                    confidence: .medium, rationale: "cramps usually mean nothing pressing on the middle", negation: .ignore),
        LexicalRule("on my period", .constraints([.bodyState(.tender), .comfort(.looseWaistband)]),
                    confidence: .low,
                    rationale: "Lumii is guessing at what that means for clothes — say if it's wrong", negation: .ignore),
        LexicalRule("tired", .constraints([.bodyState(.tired)]),
                    confidence: .high, rationale: "you said you're tired", negation: .ignore),
        LexicalRule("exhausted", .constraints([.bodyState(.tired), .effortScope(.fastClothesAndShoes)]),
                    confidence: .high, rationale: "exhausted days are not full-look days", negation: .ignore),
        LexicalRule("knackered", .constraints([.bodyState(.tired), .effortScope(.fastClothesAndShoes)]),
                    confidence: .medium, rationale: "you said you're worn out", negation: .ignore),
        LexicalRule("running hot", .constraints([.bodyState(.runningHot), .comfort(.breathable)]),
                    confidence: .high, rationale: "you said your body is running hot", negation: .ignore),
        LexicalRule("overheating", .constraints([.bodyState(.runningHot), .comfort(.breathable)]),
                    confidence: .high, rationale: "you said you overheat", negation: .ignore),
        LexicalRule("always cold", .constraints([.bodyState(.runningCold)]),
                    confidence: .high, rationale: "you said you run cold", negation: .ignore),
        LexicalRule("run cold", .constraints([.bodyState(.runningCold)]),
                    confidence: .high, rationale: "you said you run cold", negation: .ignore),
        LexicalRule("sore feet", .constraints([.bodyState(.soreFeet), .comfort(.shoesForDistance)]),
                    confidence: .high, rationale: "sore feet decide the shoes before anything else", negation: .ignore),
        LexicalRule("my feet hurt", .constraints([.bodyState(.soreFeet), .comfort(.shoesForDistance)]),
                    confidence: .high, rationale: "sore feet decide the shoes before anything else", negation: .ignore),
        LexicalRule("blisters", .constraints([.bodyState(.soreFeet), .comfort(.shoesForDistance)]),
                    confidence: .high, rationale: "blisters rule out anything that rubs", negation: .ignore),
        LexicalRule("held in", .constraints([.bodyState(.wantingCompression), .comfort(.supportive)]),
                    confidence: .medium, rationale: "you asked to feel held in", negation: .ignore),
        LexicalRule("compression", .constraints([.bodyState(.wantingCompression)]),
                    confidence: .medium, rationale: "you mentioned compression", negation: .excludes),
        LexicalRule("nothing tight", .constraints([.bodyState(.avoidingCompression), .comfort(.noTightBand)]),
                    confidence: .high, rationale: "you asked for nothing tight", negation: .ignore),
        LexicalRule("not too tight", .constraints([.bodyState(.avoidingCompression), .comfort(.noTightBand)]),
                    confidence: .high, rationale: "you asked for nothing tight", negation: .ignore),
        LexicalRule("nothing restrictive", .constraints([.bodyState(.avoidingCompression), .intent(.physicallyUnrestricted)]),
                    confidence: .high, rationale: "you asked for nothing restrictive", negation: .ignore),
        LexicalRule("sensory", .constraints([.bodyState(.sensorySensitive), .comfort(.noItch), .comfort(.softFabricOnly)]),
                    confidence: .medium, rationale: "you mentioned sensory sensitivity", negation: .ignore),
        LexicalRule("everything itches", .constraints([.bodyState(.sensorySensitive), .comfort(.noItch)]),
                    confidence: .high, rationale: "you said everything itches today", negation: .ignore),
        LexicalRule("cant stand seams", .constraints([.bodyState(.sensorySensitive), .comfort(.softFabricOnly)]),
                    confidence: .high, rationale: "you said seams bother you", negation: .ignore)
    ]

    // MARK: Comfort

    static let comfort: [LexicalRule] = [
        LexicalRule("loose waistband", .constraints([.comfort(.looseWaistband)]),
                    confidence: .high, rationale: "you asked for a loose waistband", negation: .ignore),
        LexicalRule("elastic waist", .constraints([.comfort(.looseWaistband)]),
                    confidence: .high, rationale: "you asked for an elastic waist", negation: .ignore),
        LexicalRule("stretchy", .constraints([.comfort(.looseWaistband), .comfort(.softFabricOnly)]),
                    confidence: .medium, rationale: "you asked for something with give", negation: .excludes),
        LexicalRule("no tight waistband", .constraints([.comfort(.noTightBand), .comfort(.looseWaistband)]),
                    confidence: .high, rationale: "you ruled out a tight waistband", negation: .ignore),
        LexicalRule("itchy", .constraints([.comfort(.noItch)]),
                    confidence: .high, rationale: "you ruled out anything itchy", negation: .ignore),
        LexicalRule("scratchy", .constraints([.comfort(.noItch)]),
                    confidence: .high, rationale: "you ruled out anything scratchy", negation: .ignore),
        LexicalRule("soft", .constraints([.comfort(.softFabricOnly)]),
                    confidence: .medium, rationale: "you asked for soft fabric", negation: .excludes),
        LexicalRule("comfy", .constraints([.comfort(.softFabricOnly)]),
                    confidence: .low,
                    rationale: "\u{201C}comfy\u{201D} can mean several things — soft fabric is Lumii's first guess", negation: .excludes),
        LexicalRule("comfortable", .constraints([.comfort(.softFabricOnly)]),
                    confidence: .low,
                    rationale: "\u{201C}comfortable\u{201D} can mean several things — soft fabric is Lumii's first guess", negation: .excludes),
        LexicalRule("breathable", .constraints([.comfort(.breathable)]),
                    confidence: .high, rationale: "you asked for something breathable", negation: .excludes),
        LexicalRule("sweaty", .constraints([.comfort(.breathable)]),
                    confidence: .high, rationale: "you expect to be warm in it", negation: .ignore),
        LexicalRule("sweat", .constraints([.comfort(.breathable)]),
                    confidence: .medium, rationale: "you expect to be warm in it", negation: .ignore),
        LexicalRule("supportive", .constraints([.comfort(.supportive)]),
                    confidence: .high, rationale: "you asked for support", negation: .excludes),
        LexicalRule("support", .constraints([.comfort(.supportive)]),
                    confidence: .medium, rationale: "you mentioned support", negation: .excludes),
        LexicalRule("sports bra", .constraints([.comfort(.supportive)]),
                    confidence: .high, rationale: "you named a supportive foundation", negation: .excludes),
        LexicalRule("bathroom", .constraints([.comfort(.easyBathroomAccess)]),
                    confidence: .medium, rationale: "getting in and out matters today", negation: .ignore),
        LexicalRule("loo", .constraints([.comfort(.easyBathroomAccess)]),
                    confidence: .medium, rationale: "getting in and out matters today", negation: .ignore),
        LexicalRule("no tape", .constraints([.comfort(.noAdhesive)]),
                    confidence: .high, rationale: "you ruled out adhesives", negation: .ignore),
        LexicalRule("no stick on", .constraints([.comfort(.noAdhesive)]),
                    confidence: .high, rationale: "you ruled out adhesives", negation: .ignore),
        LexicalRule("lots of walking", .constraints([.comfort(.shoesForDistance), .movement(.walking)]),
                    confidence: .high, rationale: "distance decides the shoes", negation: .ignore),
        LexicalRule("a lot of walking", .constraints([.comfort(.shoesForDistance), .movement(.walking)]),
                    confidence: .high, rationale: "distance decides the shoes", negation: .ignore),
        LexicalRule("walking a lot", .constraints([.comfort(.shoesForDistance), .movement(.walking)]),
                    confidence: .high, rationale: "distance decides the shoes", negation: .ignore),
        LexicalRule("walk a lot", .constraints([.comfort(.shoesForDistance), .movement(.walking)]),
                    confidence: .high, rationale: "distance decides the shoes", negation: .ignore),
        LexicalRule("on my feet", .constraints([.comfort(.shoesForDistance), .movement(.standingLong)]),
                    confidence: .high, rationale: "time on your feet decides the shoes", negation: .ignore)
    ]

    // MARK: Coverage

    static let coverage: [LexicalRule] = [
        LexicalRule("covered up", .constraints([.coverage(.moreCoverage)]),
                    confidence: .high, rationale: "you asked to be covered up"),
        LexicalRule("more covered", .constraints([.coverage(.moreCoverage)]),
                    confidence: .high, rationale: "you asked to be more covered"),
        LexicalRule("modest", .constraints([.coverage(.moreCoverage)]),
                    confidence: .medium, rationale: "you asked for something modest"),
        LexicalRule("cover my stomach", .constraints([.coverage(.coverStomach)]),
                    confidence: .high, rationale: "you asked for your stomach covered", negation: .ignore),
        LexicalRule("cover my arms", .constraints([.coverage(.coverArms)]),
                    confidence: .high, rationale: "you asked for your arms covered", negation: .ignore),
        LexicalRule("sleeves", .constraints([.coverage(.coverArms)]),
                    confidence: .medium, rationale: "you asked for sleeves"),
        LexicalRule("cover my legs", .constraints([.coverage(.coverLegs)]),
                    confidence: .high, rationale: "you asked for your legs covered", negation: .ignore),
        LexicalRule("cover my back", .constraints([.coverage(.coverBack)]),
                    confidence: .high, rationale: "you asked for your back covered", negation: .ignore),
        LexicalRule("show some skin", .constraints([.coverage(.lessCoverage)]),
                    confidence: .high, rationale: "you asked to show a bit more"),
        LexicalRule("showing some skin", .constraints([.coverage(.lessCoverage)]),
                    confidence: .high, rationale: "you asked to show a bit more"),
        LexicalRule("less covered", .constraints([.coverage(.lessCoverage)]),
                    confidence: .high, rationale: "you asked to be less covered", negation: .ignore)
    ]

    // MARK: Warmth

    /// Weather readings only. Nothing here fires on a bare "hot" or "cold" —
    /// those go through the ambiguity table, because whether the user means the
    /// day or their own body cannot be settled from the word alone.
    static let warmth: [LexicalRule] = [
        LexicalRule("freezing out", .constraints([.warmth(.cold)]), confidence: .high, rationale: "you said it's freezing outside"),
        LexicalRule("freezing outside", .constraints([.warmth(.cold)]), confidence: .high, rationale: "you said it's freezing outside"),
        LexicalRule("its freezing", .constraints([.warmth(.cold)]), confidence: .high, rationale: "you said it's freezing outside"),
        LexicalRule("snowing", .constraints([.warmth(.cold)]), confidence: .high, rationale: "snow decides the outer layer"),
        LexicalRule("cold out", .constraints([.warmth(.cold)]), confidence: .high, rationale: "you said it's cold outside"),
        LexicalRule("cold outside", .constraints([.warmth(.cold)]), confidence: .high, rationale: "you said it's cold outside"),
        LexicalRule("chilly", .constraints([.warmth(.cool)]), confidence: .high, rationale: "you said it's chilly"),
        LexicalRule("crisp out", .constraints([.warmth(.cool)]), confidence: .medium, rationale: "you said it's crisp out"),
        LexicalRule("mild", .constraints([.warmth(.mild)]), confidence: .medium, rationale: "you said it's mild"),
        LexicalRule("warm out", .constraints([.warmth(.warm)]), confidence: .high, rationale: "you said it's warm outside"),
        LexicalRule("warm outside", .constraints([.warmth(.warm)]), confidence: .high, rationale: "you said it's warm outside"),
        LexicalRule("boiling", .constraints([.warmth(.hot), .comfort(.breathable)]), confidence: .high, rationale: "you said it's boiling"),
        LexicalRule("sweltering", .constraints([.warmth(.hot), .comfort(.breathable)]), confidence: .high, rationale: "you said it's sweltering"),
        LexicalRule("heatwave", .constraints([.warmth(.hot), .comfort(.breathable)]), confidence: .high, rationale: "you said it's a heatwave"),
        LexicalRule("humid", .constraints([.warmth(.hot), .comfort(.breathable)]), confidence: .high, rationale: "humidity decides the fabric"),
        LexicalRule("hot out", .constraints([.warmth(.hot), .comfort(.breathable)]), confidence: .high, rationale: "you said it's hot outside"),
        LexicalRule("hot outside", .constraints([.warmth(.hot), .comfort(.breathable)]), confidence: .high, rationale: "you said it's hot outside"),
        LexicalRule("cools down later", .constraints([.warmth(.variableNeedsLayers)]), confidence: .high, rationale: "a day that changes needs a layer you can take off"),
        LexicalRule("cold later", .constraints([.warmth(.variableNeedsLayers)]), confidence: .high, rationale: "a day that changes needs a layer you can take off"),
        LexicalRule("cools off", .constraints([.warmth(.variableNeedsLayers)]), confidence: .high, rationale: "a day that changes needs a layer you can take off"),
        LexicalRule("layers", .constraints([.warmth(.variableNeedsLayers)]), confidence: .medium, rationale: "you asked for layers"),
        LexicalRule("indoors and outdoors", .constraints([.warmth(.variableNeedsLayers)]), confidence: .high, rationale: "in and out of buildings means a removable layer")
    ]

    // MARK: Movement stated outright

    static let movement: [LexicalRule] = [
        LexicalRule("sitting down", .constraints([.movement(.sitting)]), confidence: .high, rationale: "you said you'll be sitting"),
        LexicalRule("sat down", .constraints([.movement(.sitting)]), confidence: .high, rationale: "you said you'll be sitting"),
        LexicalRule("standing around", .constraints([.movement(.standingLong)]), confidence: .high, rationale: "you said you'll be standing"),
        LexicalRule("standing up", .constraints([.movement(.standingLong)]), confidence: .medium, rationale: "you said you'll be standing"),
        LexicalRule("walking", .constraints([.movement(.walking)]), confidence: .high, rationale: "you said you'll be walking"),
        LexicalRule("stairs", .constraints([.movement(.stairs)]), confidence: .high, rationale: "you mentioned stairs"),
        LexicalRule("reaching", .constraints([.movement(.reaching)]), confidence: .high, rationale: "you said you'll be reaching"),
        LexicalRule("bending", .constraints([.movement(.bending)]), confidence: .high, rationale: "you said you'll be bending"),
        LexicalRule("bending over", .constraints([.movement(.bending)]), confidence: .high, rationale: "you said you'll be bending over"),
        LexicalRule("crouching", .constraints([.movement(.bending)]), confidence: .high, rationale: "you said you'll be crouching"),
        LexicalRule("dancing", .constraints([.movement(.dancing), .comfort(.breathable)]), confidence: .high, rationale: "dancing decides how much give the clothes need"),
        LexicalRule("driving", .constraints([.movement(.driving), .movement(.sitting)]), confidence: .high, rationale: "you said you'll be driving"),
        LexicalRule("cycling", .constraints([.movement(.cycling), .comfort(.breathable)]), confidence: .high, rationale: "you said you'll be cycling"),
        LexicalRule("biking", .constraints([.movement(.cycling), .comfort(.breathable)]), confidence: .high, rationale: "you said you'll be cycling"),
        LexicalRule("carrying", .constraints([.movement(.carryingThings)]), confidence: .medium, rationale: "you said you'll be carrying things"),
        LexicalRule("move freely", .constraints([.intent(.physicallyUnrestricted), .movement(.reaching)]), confidence: .high, rationale: "you asked to be able to move"),
        LexicalRule("able to move", .constraints([.intent(.physicallyUnrestricted)]), confidence: .high, rationale: "you asked to be able to move")
    ]

    // MARK: Activities

    /// Things the user said they would be doing, with what each one physically
    /// asks of the clothes.
    static let activities: [LexicalRule] = [
        LexicalRule("bowling", .activity(ActivityProfile(
            movement: [.reaching, .bending, .standingLong, .walking],
            comfort: [],
            rationale: "bowling means swinging an arm forward and bending low, in front of people"
        )), confidence: .high, rationale: "you said you're bowling", negation: .ignore),
        LexicalRule("dessert", .activity(ActivityProfile(
            movement: [.sittingAfterEating],
            comfort: [.looseWaistband],
            rationale: "sitting down after eating is where waistbands are felt"
        )), confidence: .high, rationale: "you said you're getting dessert", negation: .ignore),
        LexicalRule("dinner", .activity(ActivityProfile(
            movement: [.sittingAfterEating],
            comfort: [.looseWaistband],
            rationale: "sitting down after eating is where waistbands are felt"
        )), confidence: .high, rationale: "you said you're going to dinner", negation: .ignore),
        LexicalRule("lunch", .activity(ActivityProfile(
            movement: [.sittingAfterEating],
            comfort: [.looseWaistband],
            rationale: "sitting down after eating is where waistbands are felt"
        )), confidence: .high, rationale: "you said you're going to lunch", negation: .ignore),
        LexicalRule("brunch", .activity(ActivityProfile(
            movement: [.sittingAfterEating],
            comfort: [.looseWaistband],
            rationale: "sitting down after eating is where waistbands are felt"
        )), confidence: .high, rationale: "you said you're going to brunch", negation: .ignore),
        LexicalRule("drinks", .activity(ActivityProfile(
            movement: [.standingLong],
            comfort: [.easyBathroomAccess],
            rationale: "drinks usually means standing, and going to the bathroom more than once"
        )), confidence: .medium, rationale: "you said you're getting drinks", negation: .ignore),
        LexicalRule("concert", .activity(ActivityProfile(
            movement: [.standingLong, .dancing],
            comfort: [.shoesForDistance, .breathable],
            rationale: "a concert is hours upright in a warm room"
        )), confidence: .high, rationale: "you said you're going to a concert", negation: .ignore),
        LexicalRule("gig", .activity(ActivityProfile(
            movement: [.standingLong, .dancing],
            comfort: [.shoesForDistance, .breathable],
            rationale: "a gig is hours upright in a warm room"
        )), confidence: .medium, rationale: "you said you're going to a gig", negation: .ignore),
        LexicalRule("museum", .activity(ActivityProfile(
            movement: [.walking, .standingLong],
            comfort: [.shoesForDistance],
            rationale: "museums are slow standing and a lot of floor"
        )), confidence: .high, rationale: "you said you're going to a museum", negation: .ignore),
        LexicalRule("hiking", .activity(ActivityProfile(
            movement: [.walking, .stairs, .sports],
            comfort: [.shoesForDistance, .breathable],
            rationale: "hiking decides the shoes and the fabric before anything else"
        )), confidence: .high, rationale: "you said you're hiking", negation: .ignore),
        LexicalRule("gym", .activity(ActivityProfile(
            movement: [.sports],
            comfort: [.breathable, .supportive],
            rationale: "training needs support and something that breathes"
        )), confidence: .high, rationale: "you said you're going to the gym", negation: .ignore),
        LexicalRule("workout", .activity(ActivityProfile(
            movement: [.sports],
            comfort: [.breathable, .supportive],
            rationale: "training needs support and something that breathes"
        )), confidence: .high, rationale: "you said you're working out", negation: .ignore),
        LexicalRule("shopping", .activity(ActivityProfile(
            movement: [.walking, .carryingThings],
            comfort: [.shoesForDistance],
            rationale: "shopping is distance on foot with your hands full"
        )), confidence: .high, rationale: "you said you're going shopping", negation: .ignore),
        LexicalRule("flight", .activity(ActivityProfile(
            movement: [.sitting, .carryingThings],
            comfort: [.breathable, .easyBathroomAccess, .looseWaistband],
            rationale: "a flight is hours seated in changing temperatures"
        )), confidence: .high, rationale: "you said you're flying", negation: .ignore),
        LexicalRule("flying", .activity(ActivityProfile(
            movement: [.sitting, .carryingThings],
            comfort: [.breathable, .easyBathroomAccess, .looseWaistband],
            rationale: "a flight is hours seated in changing temperatures"
        )), confidence: .high, rationale: "you said you're flying", negation: .ignore),
        LexicalRule("picnic", .activity(ActivityProfile(
            movement: [.sitting, .bending],
            comfort: [],
            rationale: "a picnic means sitting on the ground and getting up again"
        )), confidence: .high, rationale: "you said you're going to a picnic", negation: .ignore),
        LexicalRule("playground", .activity(ActivityProfile(
            movement: [.bending, .carryingThings, .sitting],
            comfort: [],
            rationale: "a playground is bending, lifting and sitting on things"
        )), confidence: .high, rationale: "you said you're at a playground", negation: .ignore),
        LexicalRule("presentation", .activity(ActivityProfile(
            movement: [.standingLong, .reaching],
            comfort: [.breathable],
            rationale: "presenting means being looked at from the front for a while"
        )), confidence: .high, rationale: "you said you're presenting", negation: .ignore),
        LexicalRule("commute", .activity(ActivityProfile(
            movement: [.walking, .standingLong, .stairs],
            comfort: [.shoesForDistance],
            rationale: "a commute is the walking nobody counts"
        )), confidence: .medium, rationale: "you mentioned commuting", negation: .ignore)
    ]

    // MARK: Occasions

    static let occasions: [LexicalRule] = [
        LexicalRule("wedding", .constraints([.occasion("wedding"), .effortScope(.fullLook)]),
                    confidence: .high, rationale: "you named the occasion"),
        LexicalRule("funeral", .constraints([.occasion("funeral"), .coverage(.moreCoverage)]),
                    confidence: .high, rationale: "you named the occasion"),
        LexicalRule("interview", .constraints([.occasion("interview"), .intent(.workAppropriate)]),
                    confidence: .high, rationale: "you named the occasion"),
        LexicalRule("first date", .constraints([.occasion("first date")]),
                    confidence: .high, rationale: "you named the occasion"),
        LexicalRule("date night", .constraints([.occasion("date night")]),
                    confidence: .high, rationale: "you named the occasion"),
        LexicalRule("graduation", .constraints([.occasion("graduation")]),
                    confidence: .high, rationale: "you named the occasion"),
        LexicalRule("baby shower", .constraints([.occasion("baby shower")]),
                    confidence: .high, rationale: "you named the occasion"),
        LexicalRule("birthday", .constraints([.occasion("birthday")]),
                    confidence: .high, rationale: "you named the occasion"),
        LexicalRule("christening", .constraints([.occasion("christening"), .coverage(.moreCoverage)]),
                    confidence: .high, rationale: "you named the occasion"),
        LexicalRule("church", .constraints([.occasion("church"), .coverage(.moreCoverage)]),
                    confidence: .high, rationale: "you named the occasion"),
        LexicalRule("work", .constraints([.occasion("work"), .intent(.workAppropriate)]),
                    confidence: .medium, rationale: "you said this is for work"),
        LexicalRule("the office", .constraints([.occasion("the office"), .intent(.workAppropriate)]),
                    confidence: .high, rationale: "you said this is for the office"),
        LexicalRule("meeting", .constraints([.occasion("meeting"), .intent(.workAppropriate), .movement(.sitting)]),
                    confidence: .medium, rationale: "you named the occasion"),
        LexicalRule("party", .constraints([.occasion("party")]),
                    confidence: .high, rationale: "you named the occasion"),
        LexicalRule("festival", .constraints([.occasion("festival"), .movement(.standingLong), .comfort(.shoesForDistance)]),
                    confidence: .high, rationale: "you named the occasion"),
        LexicalRule("reunion", .constraints([.occasion("reunion")]),
                    confidence: .high, rationale: "you named the occasion"),
        LexicalRule("appointment", .constraints([.occasion("appointment")]),
                    confidence: .medium, rationale: "you named the occasion")
    ]

    // MARK: Intent

    static let intents: [LexicalRule] = [
        // "look hot" — the cue word "look" is what makes this a wish about how
        // she comes across rather than a claim about the temperature. It is
        // still carried with the readings Lumii could not fully rule out.
        LexicalRule("look hot", .leaning(.intent(.aLittleHot), alternatives: [.warmth(.hot), .bodyState(.runningHot)]),
                    confidence: .medium,
                    rationale: "\u{201C}look\u{201D} makes this a wish about how you come across, not the weather"),
        LexicalRule("looking hot", .leaning(.intent(.aLittleHot), alternatives: [.warmth(.hot), .bodyState(.runningHot)]),
                    confidence: .medium,
                    rationale: "\u{201C}looking\u{201D} makes this a wish about how you come across, not the weather"),
        LexicalRule("feel hot", .leaning(.intent(.aLittleHot), alternatives: [.bodyState(.runningHot), .warmth(.hot)]),
                    confidence: .low,
                    rationale: "\u{201C}feel hot\u{201D} could be how you want to come across or how warm you are"),
        LexicalRule("sexy", .constraints([.intent(.aLittleHot)]), confidence: .high, rationale: "you said how you want to look"),
        LexicalRule("look good", .constraints([.intent(.aLittleHot)]), confidence: .medium, rationale: "you said how you want to look"),
        LexicalRule("turn heads", .constraints([.intent(.aLittleHot)]), confidence: .high, rationale: "you said how you want to look"),
        LexicalRule("effortless", .constraints([.intent(.effortless)]), confidence: .high, rationale: "you said how you want it to read"),
        LexicalRule("thrown together", .constraints([.intent(.effortless)]), confidence: .high, rationale: "you said how you want it to read"),
        LexicalRule("feminine", .constraints([.intent(.softFeminine)]), confidence: .high, rationale: "you said how you want it to read"),
        LexicalRule("girly", .constraints([.intent(.softFeminine)]), confidence: .medium, rationale: "you said how you want it to read"),
        LexicalRule("pretty", .constraints([.intent(.softFeminine)]), confidence: .low, rationale: "\u{201C}pretty\u{201D} is Lumii's softest guess — change it if it's wrong"),
        LexicalRule("preppy", .constraints([.intent(.preppyPolished)]), confidence: .high, rationale: "you said how you want it to read"),
        LexicalRule("polished", .constraints([.intent(.preppyPolished)]), confidence: .high, rationale: "you said how you want it to read"),
        LexicalRule("put together", .constraints([.intent(.preppyPolished)]), confidence: .high, rationale: "you said how you want it to read"),
        LexicalRule("smart", .constraints([.intent(.preppyPolished)]), confidence: .medium, rationale: "you said how you want it to read"),
        LexicalRule("dressy", .constraints([.intent(.preppyPolished), .effortScope(.fullLook)]), confidence: .medium, rationale: "you said how dressed up this should be"),
        LexicalRule("formal", .constraints([.intent(.preppyPolished), .effortScope(.fullLook)]), confidence: .medium, rationale: "you said how dressed up this should be"),
        LexicalRule("professional", .constraints([.intent(.workAppropriate)]), confidence: .high, rationale: "you said how you want it to read"),
        LexicalRule("work appropriate", .constraints([.intent(.workAppropriate)]), confidence: .high, rationale: "you said how you want it to read"),
        LexicalRule("taken seriously", .constraints([.intent(.authoritative)]), confidence: .high, rationale: "you said how you want to be read by other people"),
        LexicalRule("authoritative", .constraints([.intent(.authoritative)]), confidence: .high, rationale: "you said how you want to be read by other people"),
        LexicalRule("in charge", .constraints([.intent(.authoritative)]), confidence: .medium, rationale: "you said how you want to be read by other people"),
        LexicalRule("blend in", .constraints([.intent(.invisible)]), confidence: .high, rationale: "you asked not to stand out"),
        LexicalRule("not stand out", .constraints([.intent(.invisible)]), confidence: .high, rationale: "you asked not to stand out", negation: .ignore),
        LexicalRule("under the radar", .constraints([.intent(.invisible)]), confidence: .high, rationale: "you asked not to stand out"),
        LexicalRule("playful", .constraints([.intent(.playful)]), confidence: .high, rationale: "you said how you want it to read"),
        LexicalRule("colourful", .constraints([.intent(.playful)]), confidence: .medium, rationale: "you said how you want it to read"),
        LexicalRule("colorful", .constraints([.intent(.playful)]), confidence: .medium, rationale: "you said how you want it to read"),
        LexicalRule("lazy", .constraints([.intent(.lowEffort)]), confidence: .medium, rationale: "you said how much you want to do"),
        LexicalRule("experimental", .constraints([.intent(.experimental)]), confidence: .high, rationale: "you asked to try something"),
        LexicalRule("try something new", .constraints([.intent(.experimental)]), confidence: .high, rationale: "you asked to try something"),
        LexicalRule("take photos", .constraints([.intent(.photoReady)]), confidence: .high, rationale: "photos change what reads well at a distance and in a flash"),
        LexicalRule("taking photos", .constraints([.intent(.photoReady)]), confidence: .high, rationale: "photos change what reads well at a distance and in a flash"),
        LexicalRule("take pictures", .constraints([.intent(.photoReady)]), confidence: .high, rationale: "photos change what reads well at a distance and in a flash"),
        LexicalRule("taking pictures", .constraints([.intent(.photoReady)]), confidence: .high, rationale: "photos change what reads well at a distance and in a flash"),
        LexicalRule("photos", .constraints([.intent(.photoReady)]), confidence: .medium, rationale: "photos change what reads well at a distance and in a flash"),
        LexicalRule("pictures", .constraints([.intent(.photoReady)]), confidence: .medium, rationale: "photos change what reads well at a distance and in a flash"),
        LexicalRule("photographed", .constraints([.intent(.photoReady)]), confidence: .high, rationale: "photos change what reads well at a distance and in a flash"),
        LexicalRule("photoshoot", .constraints([.intent(.photoReady), .effortScope(.fullLook)]), confidence: .high, rationale: "photos change what reads well at a distance and in a flash")
    ]

    // MARK: Effort and scope

    static let effortScope: [LexicalRule] = [
        LexicalRule("in a hurry", .constraints([.effortScope(.fastClothesAndShoes)]), confidence: .high, rationale: "you said how much time you have"),
        LexicalRule("running late", .constraints([.effortScope(.fastClothesAndShoes)]), confidence: .high, rationale: "you said how much time you have"),
        LexicalRule("no time", .constraints([.effortScope(.fastClothesAndShoes)]), confidence: .high, rationale: "you said how much time you have", negation: .ignore),
        LexicalRule("five minutes", .constraints([.effortScope(.fastClothesAndShoes)]), confidence: .high, rationale: "you said how much time you have"),
        LexicalRule("ten minutes", .constraints([.effortScope(.fastClothesAndShoes)]), confidence: .high, rationale: "you said how much time you have"),
        LexicalRule("quick", .constraints([.effortScope(.fastClothesAndShoes)]), confidence: .medium, rationale: "you said how much time you have"),
        LexicalRule("throw on", .constraints([.effortScope(.fastClothesAndShoes), .intent(.lowEffort)]), confidence: .high, rationale: "you said how much you want to do"),
        LexicalRule("grab and go", .constraints([.effortScope(.fastClothesAndShoes), .intent(.lowEffort)]), confidence: .high, rationale: "you said how much you want to do"),
        LexicalRule("low effort", .constraints([.effortScope(.fastClothesAndShoes), .intent(.lowEffort)]), confidence: .high, rationale: "you said how much you want to do"),
        LexicalRule("cant be bothered", .constraints([.effortScope(.fastClothesAndShoes), .intent(.lowEffort)]), confidence: .high, rationale: "you said how much you want to do", negation: .ignore),
        LexicalRule("full look", .constraints([.effortScope(.fullLook)]), confidence: .high, rationale: "you asked for the whole thing"),
        LexicalRule("go all out", .constraints([.effortScope(.fullLook)]), confidence: .high, rationale: "you asked for the whole thing"),
        LexicalRule("the works", .constraints([.effortScope(.fullLook)]), confidence: .high, rationale: "you asked for the whole thing"),
        LexicalRule("make an effort", .constraints([.effortScope(.fullLook)]), confidence: .high, rationale: "you asked for the whole thing"),
        LexicalRule("dress up", .constraints([.effortScope(.fullLook)]), confidence: .medium, rationale: "you asked to dress up"),
        LexicalRule("dressed up", .constraints([.effortScope(.fullLook)]), confidence: .medium, rationale: "you asked to dress up"),
        LexicalRule("accessories", .constraints([.effortScope(.fullLook)]), confidence: .medium, rationale: "accessories mean the full look, not just clothes and shoes")
    ]

    // MARK: Time spans

    static let timeSpans: [LexicalRule] = [
        LexicalRule("all day", .timeSpan(.allDay), confidence: .high, rationale: "a long day is where outfits actually fail"),
        LexicalRule("all day long", .timeSpan(.allDay), confidence: .high, rationale: "a long day is where outfits actually fail"),
        LexicalRule("the whole day", .timeSpan(.allDay), confidence: .high, rationale: "a long day is where outfits actually fail"),
        LexicalRule("whole day", .timeSpan(.allDay), confidence: .high, rationale: "a long day is where outfits actually fail"),
        LexicalRule("an hour", .timeSpan(.hours(1)), confidence: .medium, rationale: "you said how long you'll be out"),
        LexicalRule("one hour", .timeSpan(.hours(1)), confidence: .high, rationale: "you said how long you'll be out"),
        LexicalRule("two hours", .timeSpan(.hours(2)), confidence: .high, rationale: "you said how long you'll be out"),
        LexicalRule("2 hours", .timeSpan(.hours(2)), confidence: .high, rationale: "you said how long you'll be out"),
        LexicalRule("three hours", .timeSpan(.hours(3)), confidence: .high, rationale: "you said how long you'll be out"),
        LexicalRule("3 hours", .timeSpan(.hours(3)), confidence: .high, rationale: "you said how long you'll be out"),
        LexicalRule("four hours", .timeSpan(.hours(4)), confidence: .high, rationale: "you said how long you'll be out"),
        LexicalRule("4 hours", .timeSpan(.hours(4)), confidence: .high, rationale: "you said how long you'll be out"),
        LexicalRule("a couple of hours", .timeSpan(.hours(3)), confidence: .medium, rationale: "you said roughly how long you'll be out"),
        LexicalRule("a couple hours", .timeSpan(.hours(3)), confidence: .medium, rationale: "you said roughly how long you'll be out"),
        LexicalRule("a few hours", .timeSpan(.hours(4)), confidence: .medium, rationale: "you said roughly how long you'll be out"),
        LexicalRule("this morning", .timeSpan(.partOfDay(startHour: 8, endHour: 12)), confidence: .high, rationale: "you said when"),
        LexicalRule("this afternoon", .timeSpan(.partOfDay(startHour: 12, endHour: 17)), confidence: .high, rationale: "you said when"),
        LexicalRule("this evening", .timeSpan(.partOfDay(startHour: 18, endHour: 23)), confidence: .high, rationale: "you said when"),
        LexicalRule("tonight", .timeSpan(.partOfDay(startHour: 18, endHour: 23)), confidence: .high, rationale: "you said when"),
        LexicalRule("out late", .timeSpan(.untilLate), confidence: .high, rationale: "you said you'll be out late"),
        LexicalRule("until late", .timeSpan(.untilLate), confidence: .high, rationale: "you said you'll be out late")
    ]

    // MARK: Words Lumii refuses to resolve

    /// Words with more than one live meaning and no cue to settle it.
    ///
    /// These never become constraints. They become questions, which is the only
    /// honest thing to do with a word that could mean three different things.
    static let ambiguities: [LexicalRule] = [
        LexicalRule("hot", .ambiguity(
            question: "When you said \u{201C}hot\u{201D} \u{2014} did you mean the weather, how you're feeling, or how you want to look?",
            candidates: [.warmth(.hot), .bodyState(.runningHot), .intent(.aLittleHot)]
        ), confidence: .low, rationale: "\u{201C}hot\u{201D} has three meanings here and none of them is safe to assume", negation: .ignore),
        LexicalRule("cold", .ambiguity(
            question: "When you said \u{201C}cold\u{201D} \u{2014} did you mean the weather, or that you're feeling cold?",
            candidates: [.warmth(.cold), .bodyState(.runningCold)]
        ), confidence: .low, rationale: "\u{201C}cold\u{201D} could be the day or your own body", negation: .ignore),
        LexicalRule("freezing", .ambiguity(
            question: "When you said \u{201C}freezing\u{201D} \u{2014} did you mean the weather, or that you're feeling cold?",
            candidates: [.warmth(.cold), .bodyState(.runningCold)]
        ), confidence: .low, rationale: "\u{201C}freezing\u{201D} could be the day or your own body", negation: .ignore),
        LexicalRule("casual", .ambiguity(
            question: "When you said \u{201C}casual\u{201D} \u{2014} did you mean less effort, or a more relaxed look?",
            candidates: [.effortScope(.fastClothesAndShoes), .intent(.effortless)]
        ), confidence: .low, rationale: "\u{201C}casual\u{201D} can mean the effort or the look", negation: .ignore),
        LexicalRule("basic", .ambiguity(
            question: "When you said \u{201C}basic\u{201D} \u{2014} did you want something plain, or something less plain?",
            candidates: [.intent(.invisible), .intent(.experimental)]
        ), confidence: .low, rationale: "\u{201C}basic\u{201D} is used both ways", negation: .ignore)
    ]
}
