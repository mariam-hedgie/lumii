import Foundation

// MARK: - Category

/// The single primary shelf an item lives on.
///
/// A category is a filing decision, not a limit on what the item can do: what
/// an item can actually *do* in an outfit is its set of `GarmentRole`s.
public enum ClosetCategory: String, Sendable, CaseIterable, Codable, Hashable {
    case foundation
    case top
    case bottom
    case dress
    case layer
    case outerwear
    case shoes
    case accessory
    case practical

    public var displayName: String {
        switch self {
        case .foundation: "foundation"
        case .top: "top"
        case .bottom: "bottom"
        case .dress: "dress or one-piece"
        case .layer: "layer"
        case .outerwear: "outerwear"
        case .shoes: "shoes"
        case .accessory: "accessory"
        case .practical: "practical extra"
        }
    }

    /// The layer slot this category usually fills.
    public var defaultSlot: OutfitLayerSlot {
        switch self {
        case .foundation: .foundation
        case .top, .bottom, .dress: .mainGarment
        case .layer, .outerwear: .functionalLayer
        case .shoes: .footSystem
        case .accessory: .accessory
        case .practical: .practicalExtra
        }
    }

    /// The roles an item of this category can play unless the user says more.
    /// A starting point for capture, always editable.
    public var defaultRoles: Set<GarmentRole> {
        switch self {
        case .foundation: [.bra, .underwear]
        case .top: [.shirt, .baseLayer]
        case .bottom: [.trousers]
        case .dress: [.dress]
        case .layer: [.midLayer, .overshirt]
        case .outerwear: [.outerLayer]
        case .shoes: [.shoes]
        case .accessory: [.jewelry]
        case .practical: [.practicalExtra]
        }
    }
}

// MARK: - Roles

/// What a physical item can actually do in an outfit.
///
/// One button-down is a `shirt`, an `overshirt` and a `waistLayer`. One dress is
/// a `dress` and, under a sweater, a `skirtSubstitute`. Roles are a set because
/// a garment's usefulness is not a single label.
public enum GarmentRole: String, Sendable, CaseIterable, Codable, Hashable {
    // Foundation
    case bra
    case convertibleBra
    case stickOnBra
    case bralette
    case underwear
    case seamlessUnderwear
    case shapewear
    case slip
    case hosiery
    case baseLayer

    // Main garments
    case shirt
    case tee
    case cami
    case bodysuit
    case sweater
    case trousers
    case jeans
    case skirt
    case shorts
    case dress
    case jumpsuit
    case skirtSubstitute
    case swim
    case coverUp

    // Functional layers
    case undershirt
    case thermal
    case overshirt
    case waistLayer
    case midLayer
    case outerLayer
    case rainLayer

    // Foot system
    case socks
    case shoes
    case insole
    case blisterPrevention

    // Accessories
    case jewelry
    case belt
    case bag
    case scarf
    case hat
    case hairAccessory
    case glasses

    // Practical extras
    case umbrella
    case spareLayer
    case fashionTape
    case stainStrategy
    case practicalExtra

    public var slot: OutfitLayerSlot {
        switch self {
        case .bra, .convertibleBra, .stickOnBra, .bralette, .underwear,
             .seamlessUnderwear, .shapewear, .slip, .hosiery, .baseLayer:
            .foundation
        case .shirt, .tee, .cami, .bodysuit, .sweater, .trousers, .jeans,
             .skirt, .shorts, .dress, .jumpsuit, .skirtSubstitute, .swim, .coverUp:
            .mainGarment
        case .undershirt, .thermal, .overshirt, .waistLayer, .midLayer,
             .outerLayer, .rainLayer:
            .functionalLayer
        case .socks, .shoes, .insole, .blisterPrevention:
            .footSystem
        case .jewelry, .belt, .bag, .scarf, .hat, .hairAccessory, .glasses:
            .accessory
        case .umbrella, .spareLayer, .fashionTape, .stainStrategy, .practicalExtra:
            .practicalExtra
        }
    }

    public var displayName: String {
        switch self {
        case .convertibleBra: "convertible bra"
        case .stickOnBra: "stick-on bra"
        case .seamlessUnderwear: "seamless underwear"
        case .baseLayer: "base layer"
        case .skirtSubstitute: "skirt (worn as)"
        case .coverUp: "cover-up"
        case .waistLayer: "waist layer"
        case .midLayer: "mid layer"
        case .outerLayer: "outer layer"
        case .rainLayer: "rain layer"
        case .blisterPrevention: "blister prevention"
        case .hairAccessory: "hair accessory"
        case .spareLayer: "spare layer"
        case .fashionTape: "fashion tape"
        case .stainStrategy: "stain strategy"
        case .practicalExtra: "practical extra"
        default: rawValue
        }
    }

    /// Roles that can stand in for a bra when a neckline or back rules out the
    /// everyday one. Used by dependency resolution.
    public static let braSolutions: Set<GarmentRole> = [
        .convertibleBra, .stickOnBra, .bralette, .bodysuit, .slip, .cami
    ]
}

// MARK: - Measurable attribute scales

/// 0 (no warmth of its own) to 5 (a serious winter coat).
public enum WarmthLevel: Int, Sendable, CaseIterable, Codable, Hashable, Comparable {
    case none = 0
    case veryLight = 1
    case light = 2
    case moderate = 3
    case warm = 4
    case veryWarm = 5

    public init(clamping rawWarmth: Int) {
        self = WarmthLevel(rawValue: max(0, min(5, rawWarmth))) ?? .none
    }

    public static func < (lhs: WarmthLevel, rhs: WarmthLevel) -> Bool { lhs.rawValue < rhs.rawValue }
}

public enum Opacity: Int, Sendable, CaseIterable, Codable, Hashable, Comparable {
    case sheer = 0
    case semiSheer = 1
    case semiOpaque = 2
    case opaque = 3

    public static func < (lhs: Opacity, rhs: Opacity) -> Bool { lhs.rawValue < rhs.rawValue }

    /// Whether what is worn underneath is likely to read through.
    public var showsWhatIsUnderneath: Bool { self <= .semiSheer }
}

public enum StretchLevel: Int, Sendable, CaseIterable, Codable, Hashable, Comparable {
    case none = 0
    case slight = 1
    case moderate = 2
    case high = 3

    public static func < (lhs: StretchLevel, rhs: StretchLevel) -> Bool { lhs.rawValue < rhs.rawValue }
}

public enum GarmentWeight: Int, Sendable, CaseIterable, Codable, Hashable, Comparable {
    case featherweight = 0
    case light = 1
    case medium = 2
    case heavy = 3

    public static func < (lhs: GarmentWeight, rhs: GarmentWeight) -> Bool { lhs.rawValue < rhs.rawValue }
}

public enum FormalityLevel: Int, Sendable, CaseIterable, Codable, Hashable, Comparable {
    case loungewear = 0
    case casual = 1
    case smartCasual = 2
    case business = 3
    case formal = 4

    public static func < (lhs: FormalityLevel, rhs: FormalityLevel) -> Bool { lhs.rawValue < rhs.rawValue }
}

/// A colour as the user or Lumii would name it — never as a device-specific
/// colour value, because `Domain` knows nothing about rendering.
public struct GarmentColor: Sendable, Equatable, Codable, Hashable {
    /// The name in use: "dusty rose", not "pink", when the user said so.
    public let name: String
    /// sRGB hex without a leading `#`, when a value is known. Optional: a name
    /// alone is a perfectly honest answer.
    public let hex: String?
    /// True for the colour that reads first.
    public let isDominant: Bool

    public init(name: String, hex: String? = nil, isDominant: Bool = false) {
        self.name = name
        self.hex = hex
        self.isDominant = isDominant
    }
}

/// What the garment is made of, keeping the user's phrasing beside the parse.
public struct FabricDescription: Sendable, Equatable, Codable, Hashable {
    /// The main fibre, lowercased: "cotton", "merino", "polyester".
    public let primaryFiber: String?
    /// Other fibres present.
    public let blend: [String]
    /// The label text or the user's description, unaltered.
    public let sourceWording: UserWording?

    public init(primaryFiber: String? = nil, blend: [String] = [], sourceWording: UserWording? = nil) {
        self.primaryFiber = primaryFiber
        self.blend = blend
        self.sourceWording = sourceWording
    }
}

/// How to look after it. Every field optional — unknown is expected.
public struct CareInstructions: Sendable, Equatable, Codable, Hashable {
    public var machineWashable: Bool?
    public var handWashOnly: Bool?
    public var dryCleanOnly: Bool?
    public var tumbleDryable: Bool?
    public var ironable: Bool?
    /// Maximum wash temperature in celsius, when the label says one.
    public var maximumWashCelsius: Int?
    /// The label text or the user's note, unaltered.
    public var sourceWording: UserWording?

    public init(
        machineWashable: Bool? = nil,
        handWashOnly: Bool? = nil,
        dryCleanOnly: Bool? = nil,
        tumbleDryable: Bool? = nil,
        ironable: Bool? = nil,
        maximumWashCelsius: Int? = nil,
        sourceWording: UserWording? = nil
    ) {
        self.machineWashable = machineWashable
        self.handWashOnly = handWashOnly
        self.dryCleanOnly = dryCleanOnly
        self.tumbleDryable = tumbleDryable
        self.ironable = ironable
        self.maximumWashCelsius = maximumWashCelsius
        self.sourceWording = sourceWording
    }

    /// True when wearing it costs more effort to reset than a machine wash.
    public var isHighEffortToReset: Bool {
        dryCleanOnly == true || handWashOnly == true
    }
}

public enum GarmentCondition: String, Sendable, CaseIterable, Codable, Hashable {
    case new
    case excellent
    case good
    case worn
    case needsRepair
    case needsTailoring
    case damaged

    public var displayName: String {
        switch self {
        case .needsRepair: "needs repair"
        case .needsTailoring: "needs tailoring"
        default: rawValue.capitalized
        }
    }

    /// Whether the item can go out today as it is.
    public var isWearableAsIs: Bool {
        switch self {
        case .new, .excellent, .good, .worn: true
        case .needsRepair, .needsTailoring, .damaged: false
        }
    }
}

/// Where the item physically is.
public struct PhysicalLocation: Sendable, Equatable, Codable, Hashable {
    public enum Place: String, Sendable, CaseIterable, Codable, Hashable {
        case closet
        case drawer
        case shelf
        case laundryRoom
        case storage
        case luggage
        case otherHome
        case withSomeoneElse
        case elsewhere

        public var displayName: String {
            switch self {
            case .laundryRoom: "laundry room"
            case .otherHome: "another home"
            case .withSomeoneElse: "with someone else"
            default: rawValue.capitalized
            }
        }

        /// How to say "it is over there" without sounding like a database.
        public var awayPhrase: String {
            switch self {
            case .closet: "in the closet"
            case .drawer: "in a drawer"
            case .shelf: "on a shelf"
            case .laundryRoom: "in the laundry room"
            case .storage: "in storage"
            case .luggage: "in a suitcase"
            case .otherHome: "at another home"
            case .withSomeoneElse: "with someone else"
            case .elsewhere: "somewhere else"
            }
        }

        /// Whether the item can be reached while getting dressed at home.
        public var isReachableWhileDressing: Bool {
            switch self {
            case .closet, .drawer, .shelf, .laundryRoom: true
            case .storage, .luggage, .otherHome, .withSomeoneElse, .elsewhere: false
            }
        }
    }

    public var place: Place
    /// The user's own detail: "top drawer", "under-bed box", "mum's".
    public var detail: String

    public init(place: Place, detail: String = "") {
        self.place = place
        self.detail = detail
    }
}

// MARK: - Image references

/// A pointer to a local image file. `Domain` never carries image data.
///
/// The path is relative to the app's own local media directory, so the domain
/// stays free of file-system and platform assumptions and a record remains
/// portable across devices and platforms.
public struct LocalImageReference: Identifiable, Sendable, Equatable, Codable, Hashable {
    public enum Kind: String, Sendable, CaseIterable, Codable, Hashable {
        case front
        case back
        case side
        case detail
        case label
        case closure
        case lining
        case texture
        case defect
        case worn
    }

    public let id: UUID
    /// Relative path inside the app's local media directory. Never a remote URL.
    public let relativePath: String
    public let kind: Kind
    public let capturedAt: Date?

    public init(
        id: UUID = UUID(),
        relativePath: String,
        kind: Kind,
        capturedAt: Date? = nil
    ) {
        self.id = id
        self.relativePath = relativePath
        self.kind = kind
        self.capturedAt = capturedAt
    }
}
