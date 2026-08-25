import Foundation

// MARK: - Neckline and shoulder construction

/// How a garment is built at the neck and shoulder.
///
/// This exists so the engine can *detect* a foundation dependency rather than
/// waiting for someone to raise one by hand. It is a construction fact about
/// the garment, never a claim about the body wearing it.
public enum Neckline: String, Sendable, CaseIterable, Codable, Hashable {
    case crew
    case scoop
    case vNeck
    case deepV
    case squareNeck
    case boat
    case collared
    case wrap
    case cowl
    case turtleneck
    case halter
    case oneShoulder
    case strapless
    case spaghettiStrap
    case offShoulder
    case racerback

    public var displayName: String {
        switch self {
        case .vNeck: "V neckline"
        case .deepV: "deep V neckline"
        case .squareNeck: "square neckline"
        case .boat: "boat neckline"
        case .oneShoulder: "one-shoulder cut"
        case .spaghettiStrap: "spaghetti-strap cut"
        case .offShoulder: "off-shoulder cut"
        case .racerback: "racerback cut"
        case .turtleneck: "turtleneck"
        case .collared: "collar"
        default: "\(rawValue) neckline"
        }
    }

    /// Whether ordinary bra straps read on the shoulder in this construction.
    ///
    /// Deliberately narrow. A deep V exposes the centre of a bra, not its
    /// straps, and gets its own answer rather than being folded in here.
    public var exposesEverydayBraStraps: Bool {
        switch self {
        case .halter, .oneShoulder, .strapless, .spaghettiStrap, .offShoulder, .racerback:
            true
        case .crew, .scoop, .vNeck, .deepV, .squareNeck, .boat, .collared,
             .wrap, .cowl, .turtleneck:
            false
        }
    }

    /// Whether the neckline is one an adhesive or strapless solution suits.
    public var suitsAdhesiveSolution: Bool {
        switch self {
        case .strapless, .offShoulder, .halter, .oneShoulder: true
        default: false
        }
    }
}

/// How much of the back a garment leaves open.
public enum BackExposure: String, Sendable, CaseIterable, Codable, Hashable {
    case covered
    case low
    case open
    case racerback
    case keyhole

    public var displayName: String {
        switch self {
        case .covered: "closed back"
        case .low: "low back"
        case .open: "open back"
        case .racerback: "racerback"
        case .keyhole: "keyhole back"
        }
    }

    /// Whether an everyday bra band or straps read through the back.
    public var exposesBraBand: Bool {
        switch self {
        case .low, .open, .racerback: true
        case .covered, .keyhole: false
        }
    }
}

// MARK: - Foot construction

/// How a shoe is built, in the terms that decide whether it works for a day.
public enum FootConstruction: String, Sendable, CaseIterable, Codable, Hashable {
    case openSandal
    case flat
    case structuredClosed
    case boot
    case heeled
    case athletic

    public var displayName: String {
        switch self {
        case .openSandal: "open sandal"
        case .structuredClosed: "closed shoe"
        case .athletic: "trainer"
        default: rawValue
        }
    }

    /// Whether a full day in these realistically wants socks or hosiery.
    public var wantsFootLayerForALongDay: Bool {
        switch self {
        case .structuredClosed, .boot, .athletic: true
        case .openSandal, .flat, .heeled: false
        }
    }

    /// Whether these hold up to walking, stairs, and standing.
    public var isSteadyOnFoot: Bool {
        switch self {
        case .flat, .structuredClosed, .boot, .athletic: true
        case .openSandal, .heeled: false
        }
    }
}
