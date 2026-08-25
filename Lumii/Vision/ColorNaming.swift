import Foundation

/// The broad word a colour belongs under, once the specific name is chosen.
///
/// The name is what Lumii shows ("dusty rose"); the family is what search and
/// outfit reasoning group by ("pink"). Keeping both means the product can honour
/// "dusty rose rather than pink" without losing the ability to answer "show me
/// everything pink".
public enum ColorFamily: String, Sendable, CaseIterable, Codable, Hashable {
    case black
    case white
    case grey
    case brown
    case red
    case pink
    case orange
    case yellow
    case green
    case teal
    case blue
    case purple

    public var displayName: String { rawValue }
}

/// How saturated the colour reads, relative to a pure version of its hue.
///
/// This is the axis that separates a dusty rose from a pink: same hue, much
/// less chroma. Reporting it explicitly is what lets a review card say
/// "a muted pink" instead of flattening the two together.
public enum ColorIntensity: String, Sendable, CaseIterable, Codable, Hashable {
    /// Essentially no hue at all.
    case neutral
    /// Visibly coloured but soft, dusty, greyed.
    case muted
    /// An everyday, unremarkable saturation.
    case moderate
    /// Strong, clean, obviously saturated.
    case vivid

    public var displayName: String { rawValue }
}

/// How light the colour is, on the perceptual scale.
public enum ColorValue: String, Sendable, CaseIterable, Codable, Hashable {
    case veryDark
    case dark
    case medium
    case light
    case veryLight

    public var displayName: String {
        switch self {
        case .veryDark: "very dark"
        case .dark: "dark"
        case .medium: "medium"
        case .light: "light"
        case .veryLight: "very light"
        }
    }
}

/// A named colour with everything needed to explain the name honestly.
public struct ColorNameReading: Sendable, Equatable, Hashable {
    /// The name Lumii will show: "dusty rose", "navy", "oatmeal".
    public let name: String
    public let family: ColorFamily
    public let intensity: ColorIntensity
    public let value: ColorValue
    /// ΔE from the sample to the reference colour that produced the name.
    /// A large distance is a weak name and must lower confidence.
    public let distanceToReference: Double
    /// The colour the name actually refers to, so a UI can show the swatch it
    /// matched against rather than implying an exact identity.
    public let referenceHex: String

    public init(
        name: String,
        family: ColorFamily,
        intensity: ColorIntensity,
        value: ColorValue,
        distanceToReference: Double,
        referenceHex: String
    ) {
        self.name = name
        self.family = family
        self.intensity = intensity
        self.value = value
        self.distanceToReference = distanceToReference
        self.referenceHex = referenceHex
    }

    /// True when the sample sits close enough to its reference that the name is
    /// worth stating without hedging.
    public var isCloseMatch: Bool { distanceToReference <= 12 }

    /// "a muted pink", "a vivid blue", "a very dark neutral" — the sentence
    /// fragment a review card can put beside the name.
    public var qualifiedFamilyPhrase: String {
        switch intensity {
        case .neutral: "a \(value.displayName) neutral"
        case .muted: "a muted \(family.displayName)"
        case .moderate: "a \(family.displayName)"
        case .vivid: "a vivid \(family.displayName)"
        }
    }
}

// MARK: - Naming

/// Turns a measured Lab colour into the word a person would use for it.
///
/// The method is nearest-reference in CIELAB. Every reference below is a real
/// colour with a real name; the sample takes the name of whichever it is
/// perceptually closest to. Because the search happens in Lab and CIE76 weights
/// chroma at full strength, a greyed-down red lands on *dusty rose* while a
/// clean bright one lands on *pink* — which is the distinction the product docs
/// ask for by name.
public enum ColorNaming {

    /// One named colour Lumii can match against.
    public struct Reference: Sendable, Equatable, Hashable {
        public let name: String
        public let hex: String
        public let family: ColorFamily
        public let lab: LabColor

        init(_ name: String, _ hex: String, _ family: ColorFamily) {
            self.name = name
            self.hex = hex
            self.family = family
            self.lab = ColorScience.lab(from: RGBColor(hex: hex) ?? RGBColor(red: 0, green: 0, blue: 0))
        }
    }

    /// The reference vocabulary.
    ///
    /// Deliberately a wardrobe vocabulary, not a web-colour list: it carries
    /// navy, oatmeal, camel, sage and dusty rose because those are the words
    /// people use about clothes, and omits `papayawhip` because nobody has ever
    /// described a jumper that way.
    public static let references: [Reference] = [
        // Neutrals
        Reference("black", "000000", .black),
        Reference("charcoal", "36393b", .black),
        Reference("slate grey", "6e7b8b", .grey),
        Reference("grey", "808080", .grey),
        Reference("heather grey", "a9a9a9", .grey),
        Reference("silver", "c0c0c0", .grey),
        Reference("light grey", "d8d8d8", .grey),
        Reference("off-white", "f2efe9", .white),
        Reference("white", "ffffff", .white),
        Reference("ivory", "fdf6e3", .white),
        Reference("cream", "fdf3d0", .white),
        Reference("bone", "e4dcc9", .white),
        Reference("beige", "e8dcc0", .brown),
        Reference("oatmeal", "d9cfbb", .brown),
        Reference("greige", "b8ada0", .brown),
        Reference("stone", "a49e94", .grey),
        Reference("taupe", "8b8178", .brown),

        // Browns
        Reference("sand", "e0cda9", .brown),
        Reference("khaki", "c3b091", .brown),
        Reference("tan", "d2b48c", .brown),
        Reference("camel", "c19a6b", .brown),
        Reference("caramel", "af6f2a", .brown),
        Reference("brown", "6f4e37", .brown),
        Reference("chocolate", "3d2b1f", .brown),
        Reference("rust", "b7410e", .orange),
        Reference("terracotta", "c46a4e", .orange),

        // Reds
        Reference("red", "c8102e", .red),
        Reference("scarlet", "e8452e", .red),
        Reference("brick", "8f3a2e", .red),
        Reference("wine", "722f37", .red),
        Reference("burgundy", "6d2135", .red),

        // Pinks
        Reference("pink", "ffc0cb", .pink),
        Reference("hot pink", "ff69b4", .pink),
        Reference("fuchsia", "e0218a", .pink),
        Reference("magenta", "c2185b", .pink),
        Reference("blush", "e8b4b8", .pink),
        Reference("dusty rose", "c08081", .pink),
        Reference("rose", "d47a86", .pink),
        Reference("mauve", "b784a7", .purple),

        // Oranges and yellows
        Reference("orange", "e8730c", .orange),
        Reference("apricot", "f0a868", .orange),
        Reference("peach", "ffcba4", .orange),
        Reference("coral", "fa7268", .orange),
        Reference("salmon", "f08080", .orange),
        Reference("amber", "ffbf00", .yellow),
        Reference("mustard", "d4a017", .yellow),
        Reference("gold", "c9a227", .yellow),
        Reference("yellow", "f5d800", .yellow),
        Reference("butter yellow", "f7edac", .yellow),

        // Greens
        Reference("olive", "78733f", .green),
        Reference("sage", "9caf88", .green),
        Reference("forest green", "1f4d2b", .green),
        Reference("green", "3f9142", .green),
        Reference("emerald", "20895a", .green),
        Reference("mint", "a8e6cf", .green),

        // Teals and blues
        Reference("teal", "137a7f", .teal),
        Reference("turquoise", "40c4b4", .teal),
        Reference("sky blue", "87ceeb", .blue),
        Reference("powder blue", "b8d8e3", .blue),
        Reference("denim blue", "4a6e9c", .blue),
        Reference("blue", "2a5db0", .blue),
        Reference("navy", "1f2a44", .blue),
        Reference("periwinkle", "8f9fe0", .blue),

        // Purples
        Reference("lavender", "c5b4e3", .purple),
        Reference("lilac", "c8a2c8", .purple),
        Reference("violet", "7f4fbf", .purple),
        Reference("purple", "6a3d9a", .purple),
        Reference("plum", "6f2f52", .purple),
        Reference("aubergine", "3d1f33", .purple)
    ]

    /// Names a measured colour.
    public static func name(for lab: LabColor) -> ColorNameReading {
        var bestReference = references[0]
        var bestDistance = Double.greatestFiniteMagnitude

        for reference in references {
            let distance = ColorScience.deltaE(lab, reference.lab)
            if distance < bestDistance {
                bestDistance = distance
                bestReference = reference
            }
        }

        return ColorNameReading(
            name: bestReference.name,
            family: bestReference.family,
            intensity: intensity(for: lab),
            value: value(for: lab),
            distanceToReference: bestDistance,
            referenceHex: bestReference.hex
        )
    }

    public static func name(for color: RGBColor) -> ColorNameReading {
        name(for: ColorScience.lab(from: color))
    }

    /// How saturated the colour reads.
    ///
    /// The thresholds move with lightness on purpose: a chroma of 20 is a
    /// strong colour at L=30 and a soft one at L=85, because the gamut simply
    /// holds less chroma at the dark end. A fixed cut-off would call every dark
    /// colour vivid and every pale one muted.
    public static func intensity(for lab: LabColor) -> ColorIntensity {
        let chroma = lab.chroma
        if chroma < 5 { return .neutral }
        // A small absolute chroma is soft however dark or light it is. Without
        // this floor a cream — nine units of chroma at L 93 — would be called
        // moderate simply because very little chroma is available up there.
        if chroma < 12 { return .muted }

        // Roughly the most chroma that is available at this lightness.
        let lightness = min(max(lab.lightness, 0), 100)
        let headroom = max(20.0, 130 * sin(.pi * lightness / 100))
        let saturation = chroma / headroom

        if saturation < 0.28 { return .muted }
        if saturation < 0.62 { return .moderate }
        return .vivid
    }

    public static func value(for lab: LabColor) -> ColorValue {
        switch lab.lightness {
        case ..<18: .veryDark
        case ..<38: .dark
        case ..<63: .medium
        case ..<85: .light
        default: .veryLight
        }
    }

    /// Builds the Domain colour value. `Domain` stores a name and an optional
    /// hex and nothing else — no Lab, no confidence, no device colour — so this
    /// is the only place the two vocabularies meet.
    public static func garmentColor(for lab: LabColor, isDominant: Bool) -> GarmentColor {
        let reading = name(for: lab)
        return GarmentColor(
            name: reading.name,
            hex: ColorScience.rgb(from: lab).hex,
            isDominant: isDominant
        )
    }
}
