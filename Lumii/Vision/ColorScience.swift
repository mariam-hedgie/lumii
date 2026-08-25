import Foundation

// MARK: - sRGB

/// A colour in sRGB, components in 0...1.
///
/// This is a *storage* representation. Nothing about it is perceptual: the
/// numeric distance between two sRGB triples has almost no relationship to how
/// different they look, which is why every comparison in Lumii happens in
/// `LabColor` instead.
public struct RGBColor: Sendable, Equatable, Hashable {
    public var red: Double
    public var green: Double
    public var blue: Double

    public init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    /// From 8-bit channel values.
    public init(r8: UInt8, g8: UInt8, b8: UInt8) {
        self.init(red: Double(r8) / 255, green: Double(g8) / 255, blue: Double(b8) / 255)
    }

    /// True when any channel falls outside the displayable range — the value
    /// exists in maths but not on a screen.
    public var isInGamut: Bool {
        let tolerance = 1e-6
        return [red, green, blue].allSatisfy { $0 >= -tolerance && $0 <= 1 + tolerance }
    }

    public var clampedToGamut: RGBColor {
        RGBColor(
            red: min(max(red, 0), 1),
            green: min(max(green, 0), 1),
            blue: min(max(blue, 0), 1)
        )
    }

    /// Six lowercase hex digits, no leading `#` — the form `GarmentColor` stores.
    public var hex: String {
        let clamped = clampedToGamut
        let r = Int((clamped.red * 255).rounded())
        let g = Int((clamped.green * 255).rounded())
        let b = Int((clamped.blue * 255).rounded())
        return String(format: "%02x%02x%02x", r, g, b)
    }

    /// Parses `"c08081"` or `"#C08081"`. Returns nil for anything else rather
    /// than guessing.
    public init?(hex: String) {
        var text = hex.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if text.hasPrefix("#") { text.removeFirst() }
        guard text.count == 6, let value = UInt32(text, radix: 16) else { return nil }
        self.init(
            r8: UInt8((value >> 16) & 0xFF),
            g8: UInt8((value >> 8) & 0xFF),
            b8: UInt8(value & 0xFF)
        )
    }

    /// Relative luminance (WCAG / CIE Y), 0...1. Not the same as Lab lightness:
    /// this is physical, `LabColor.lightness` is perceptual.
    public var relativeLuminance: Double {
        let linear = ColorScience.linearized(self)
        return 0.2126729 * linear.red + 0.7151522 * linear.green + 0.0721750 * linear.blue
    }
}

// MARK: - CIELAB

/// A colour in CIELAB (D65, 2° observer).
///
/// Lab is roughly perceptually uniform: equal numeric steps look like roughly
/// equal changes. That is the whole reason Lumii clusters, compares and names
/// colour here rather than in RGB — a navy and a slate that are close in RGB
/// are far apart in Lab, exactly as they are to the eye.
public struct LabColor: Sendable, Equatable, Hashable {
    /// 0 (black) to 100 (diffuse white).
    public var lightness: Double
    /// Green (negative) to red (positive).
    public var a: Double
    /// Blue (negative) to yellow (positive).
    public var b: Double

    public init(lightness: Double, a: Double, b: Double) {
        self.lightness = lightness
        self.a = a
        self.b = b
    }

    /// Distance from the neutral axis. Low chroma is what makes a colour read
    /// as *dusty* rather than *saturated*.
    public var chroma: Double { (a * a + b * b).squareRoot() }

    /// Hue angle in degrees, 0..<360. Undefined and reported as 0 for a
    /// neutral, which is correct: grey has no hue.
    public var hueDegrees: Double {
        guard chroma > 1e-9 else { return 0 }
        let degrees = atan2(b, a) * 180 / .pi
        return degrees < 0 ? degrees + 360 : degrees
    }

    public var lch: LCHColor { LCHColor(lightness: lightness, chroma: chroma, hueDegrees: hueDegrees) }
}

/// Lab in cylindrical form. Chroma and hue are the two axes a human colour name
/// actually turns on.
public struct LCHColor: Sendable, Equatable, Hashable {
    public var lightness: Double
    public var chroma: Double
    public var hueDegrees: Double

    public init(lightness: Double, chroma: Double, hueDegrees: Double) {
        self.lightness = lightness
        self.chroma = chroma
        self.hueDegrees = hueDegrees
    }

    public var lab: LabColor {
        let radians = hueDegrees * .pi / 180
        return LabColor(lightness: lightness, a: chroma * cos(radians), b: chroma * sin(radians))
    }
}

// MARK: - Conversions and difference

/// Colour-space maths. Pure functions, no image data, no platform types — so
/// all of it is testable without a photograph.
public enum ColorScience {

    // MARK: sRGB companding

    /// Removes the sRGB transfer function. Light mixes linearly; sRGB values do
    /// not, so averaging sRGB directly darkens and muddies a result.
    public static func linearized(_ color: RGBColor) -> RGBColor {
        RGBColor(
            red: linearizeChannel(color.red),
            green: linearizeChannel(color.green),
            blue: linearizeChannel(color.blue)
        )
    }

    public static func delinearized(_ color: RGBColor) -> RGBColor {
        RGBColor(
            red: delinearizeChannel(color.red),
            green: delinearizeChannel(color.green),
            blue: delinearizeChannel(color.blue)
        )
    }

    private static func linearizeChannel(_ value: Double) -> Double {
        let sign: Double = value < 0 ? -1 : 1
        let magnitude = abs(value)
        return magnitude <= 0.04045
            ? sign * magnitude / 12.92
            : sign * pow((magnitude + 0.055) / 1.055, 2.4)
    }

    private static func delinearizeChannel(_ value: Double) -> Double {
        let sign: Double = value < 0 ? -1 : 1
        let magnitude = abs(value)
        return magnitude <= 0.0031308
            ? sign * magnitude * 12.92
            : sign * (1.055 * pow(magnitude, 1 / 2.4) - 0.055)
    }

    // MARK: sRGB <-> Lab

    private static let whitePointX = 0.9504559270516716
    private static let whitePointY = 1.0
    private static let whitePointZ = 1.0890577507598784
    private static let epsilon = pow(6.0 / 29.0, 3.0)
    private static let kappa = pow(29.0 / 6.0, 2.0) / 3.0

    public static func lab(from color: RGBColor) -> LabColor {
        let linear = linearized(color)
        let x = 0.4124564 * linear.red + 0.3575761 * linear.green + 0.1804375 * linear.blue
        let y = 0.2126729 * linear.red + 0.7151522 * linear.green + 0.0721750 * linear.blue
        let z = 0.0193339 * linear.red + 0.1191920 * linear.green + 0.9503041 * linear.blue

        let fx = labF(x / whitePointX)
        let fy = labF(y / whitePointY)
        let fz = labF(z / whitePointZ)

        return LabColor(lightness: 116 * fy - 16, a: 500 * (fx - fy), b: 200 * (fy - fz))
    }

    public static func rgb(from lab: LabColor) -> RGBColor {
        let fy = (lab.lightness + 16) / 116
        let fx = fy + lab.a / 500
        let fz = fy - lab.b / 200

        let x = labFInverse(fx) * whitePointX
        let y = labFInverse(fy) * whitePointY
        let z = labFInverse(fz) * whitePointZ

        let linear = RGBColor(
            red: 3.2404542 * x - 1.5371385 * y - 0.4985314 * z,
            green: -0.9692660 * x + 1.8760108 * y + 0.0415560 * z,
            blue: 0.0556434 * x - 0.2040259 * y + 1.0572252 * z
        )
        return delinearized(linear)
    }

    private static func labF(_ t: Double) -> Double {
        t > epsilon ? cbrt(t) : kappa * t + 4.0 / 29.0
    }

    private static func labFInverse(_ t: Double) -> Double {
        let cubed = t * t * t
        return cubed > epsilon ? cubed : (t - 4.0 / 29.0) / kappa
    }

    // MARK: Difference

    /// CIE76 ΔE*ab — plain Euclidean distance in Lab.
    ///
    /// Rules of thumb, which the tests pin: 0 means identical, roughly 2 is the
    /// smallest difference a person notices side by side, and anything past 10
    /// is a difference nobody would argue about. Lumii uses this as its default
    /// because it weights a chroma difference at full strength, and chroma is
    /// precisely what separates *dusty rose* from *pink*.
    public static func deltaE(_ first: LabColor, _ second: LabColor) -> Double {
        let dL = first.lightness - second.lightness
        let da = first.a - second.a
        let db = first.b - second.b
        return (dL * dL + da * da + db * db).squareRoot()
    }

    /// CIEDE2000 — the modern, better-behaved difference metric.
    ///
    /// It corrects CIE76's known weaknesses (it over-reports differences in
    /// saturated colours and in the blue region). Lumii offers it for anywhere
    /// a genuinely perceptual "are these the same colour" judgement is wanted;
    /// note its just-noticeable threshold sits nearer 1 than 2.
    public static func deltaE2000(
        _ first: LabColor,
        _ second: LabColor,
        lightnessWeight kL: Double = 1,
        chromaWeight kC: Double = 1,
        hueWeight kH: Double = 1
    ) -> Double {
        let c1 = first.chroma
        let c2 = second.chroma
        let meanC = (c1 + c2) / 2
        let meanC7 = pow(meanC, 7)
        let g = 0.5 * (1 - (meanC7 / (meanC7 + pow(25.0, 7))).squareRoot())

        let a1 = (1 + g) * first.a
        let a2 = (1 + g) * second.a
        let c1p = (a1 * a1 + first.b * first.b).squareRoot()
        let c2p = (a2 * a2 + second.b * second.b).squareRoot()

        func hue(_ a: Double, _ b: Double, _ c: Double) -> Double {
            guard c > 1e-12 else { return 0 }
            let degrees = atan2(b, a) * 180 / .pi
            return degrees < 0 ? degrees + 360 : degrees
        }
        let h1p = hue(a1, first.b, c1p)
        let h2p = hue(a2, second.b, c2p)

        let dLp = second.lightness - first.lightness
        let dCp = c2p - c1p

        var dhp: Double
        if c1p * c2p < 1e-12 {
            dhp = 0
        } else if abs(h2p - h1p) <= 180 {
            dhp = h2p - h1p
        } else if h2p - h1p > 180 {
            dhp = h2p - h1p - 360
        } else {
            dhp = h2p - h1p + 360
        }
        let dHp = 2 * (c1p * c2p).squareRoot() * sin(dhp * .pi / 360)

        let meanLp = (first.lightness + second.lightness) / 2
        let meanCp = (c1p + c2p) / 2

        var meanHp: Double
        if c1p * c2p < 1e-12 {
            meanHp = h1p + h2p
        } else if abs(h1p - h2p) <= 180 {
            meanHp = (h1p + h2p) / 2
        } else if h1p + h2p < 360 {
            meanHp = (h1p + h2p + 360) / 2
        } else {
            meanHp = (h1p + h2p - 360) / 2
        }

        let radians = { (degrees: Double) in degrees * .pi / 180 }
        let t = 1
            - 0.17 * cos(radians(meanHp - 30))
            + 0.24 * cos(radians(2 * meanHp))
            + 0.32 * cos(radians(3 * meanHp + 6))
            - 0.20 * cos(radians(4 * meanHp - 63))

        let deltaTheta = 30 * exp(-pow((meanHp - 275) / 25, 2))
        let meanCp7 = pow(meanCp, 7)
        let rC = 2 * (meanCp7 / (meanCp7 + pow(25.0, 7))).squareRoot()
        let rT = -rC * sin(radians(2 * deltaTheta))

        let squaredMeanL = pow(meanLp - 50, 2)
        let sL = 1 + (0.015 * squaredMeanL) / (20 + squaredMeanL).squareRoot()
        let sC = 1 + 0.045 * meanCp
        let sH = 1 + 0.015 * meanCp * t

        let termL = dLp / (kL * sL)
        let termC = dCp / (kC * sC)
        let termH = dHp / (kH * sH)

        return (termL * termL + termC * termC + termH * termH + rT * termC * termH).squareRoot()
    }

    /// Whether two colours are close enough that a person would call them the
    /// same. The threshold sits just above the just-noticeable difference.
    public static func areIndistinguishable(_ first: LabColor, _ second: LabColor, tolerance: Double = 2.3) -> Bool {
        deltaE(first, second) <= tolerance
    }
}
