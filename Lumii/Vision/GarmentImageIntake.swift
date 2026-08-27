import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// MARK: - Failures

/// Everything that can honestly go wrong between "the user picked a file" and
/// "Lumii has pixels it can read".
///
/// Each case carries a message written for a person, not a log: a capture that
/// fails must say what happened and what to do next, never fail silently and
/// never blame the user.
public enum GarmentImageError: Error, Equatable, Sendable {
    case noData
    case unreadableFile
    case unsupportedType(String)
    case tooManyBytes(bytes: Int, limit: Int)
    case tooManyPixels(pixels: Int, limit: Int)
    case tooSmall(width: Int, height: Int, minimumEdge: Int)
    case decodeFailed

    public var userFacingMessage: String {
        switch self {
        case .noData:
            "that file was empty. try picking the photo again."
        case .unreadableFile:
            "lumii could not read that file as a photo."
        case .unsupportedType(let type):
            "lumii reads jpeg, png and heic photos. that one is \(type)."
        case .tooManyBytes(_, let limit):
            "that photo is larger than \(limit / (1024 * 1024))mb. a photo straight from the camera is usually well under that."
        case .tooManyPixels:
            "that photo has more pixels than lumii will open. a normal camera photo is fine."
        case .tooSmall(let width, let height, let minimumEdge):
            "that photo is only \(width)x\(height). lumii needs at least \(minimumEdge) pixels on each side to read colour."
        case .decodeFailed:
            "that photo could not be opened. it may be damaged."
        }
    }
}

// MARK: - Limits

/// The intake limits, in one place so they can be seen and argued with.
///
/// These exist for safety, not tidiness. Reading the pixel dimensions from the
/// file header *before* decoding is what stops a small file that claims to be
/// 60000x60000 from being turned into gigabytes of bitmap.
public struct GarmentImageLimits: Sendable, Equatable {
    public var maximumBytes: Int
    public var maximumPixels: Int
    public var minimumEdge: Int
    /// Allowlist, not a denylist. An unrecognised type is refused.
    public var allowedTypeIdentifiers: Set<String>

    public init(
        maximumBytes: Int = 40 * 1024 * 1024,
        maximumPixels: Int = 60_000_000,
        minimumEdge: Int = 64,
        allowedTypeIdentifiers: Set<String> = GarmentImageLimits.defaultAllowedTypes
    ) {
        self.maximumBytes = maximumBytes
        self.maximumPixels = maximumPixels
        self.minimumEdge = minimumEdge
        self.allowedTypeIdentifiers = allowedTypeIdentifiers
    }

    /// JPEG, PNG, HEIC/HEIF. Deliberately no PDF, no SVG, no GIF, no RAW:
    /// a garment photo is one of these three, and every extra format is extra
    /// parser surface for no user benefit.
    public static let defaultAllowedTypes: Set<String> = [
        UTType.jpeg.identifier,
        UTType.png.identifier,
        UTType.heic.identifier,
        UTType.heif.identifier,
        "public.heics",
        "public.heif-standard"
    ]

    public static let standard = GarmentImageLimits()
}

// MARK: - Intake

/// Turns file bytes into pixels Lumii is willing to analyse.
public enum GarmentImageIntake {

    /// Encodes a decoded image back to JPEG bytes, for filing.
    ///
    /// Only the camera path needs this. The library path already holds encoded
    /// bytes, and keeping the original is strictly better than re-encoding a
    /// decoded bitmap — it avoids a generation of loss for no gain.
    ///
    /// Returns nil rather than throwing: filing a photograph is an enhancement
    /// of capture, so a failure here has to be survivable by the caller
    /// carrying on without a picture.
    public static func encode(_ image: CGImage, quality: CGFloat = 0.85) -> Data? {
        let bytes = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            bytes, UTType.jpeg.identifier as CFString, 1, nil
        ) else { return nil }
        CGImageDestinationAddImage(
            destination, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary
        )
        guard CGImageDestinationFinalize(destination) else { return nil }
        return bytes as Data
    }

    /// The file extension for bytes Lumii has already accepted, so a stored
    /// file is named after what it actually is.
    public static func fileExtension(for data: Data) -> String {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let type = CGImageSourceGetType(source) as String?,
              let preferred = UTType(type)?.preferredFilenameExtension
        else { return "jpg" }
        return preferred
    }

    /// Validates and decodes. Order matters: byte count, then declared type,
    /// then header pixel dimensions, and only then an actual decode.
    public static func decode(
        _ data: Data,
        limits: GarmentImageLimits = .standard
    ) throws -> CGImage {
        guard !data.isEmpty else { throw GarmentImageError.noData }
        guard data.count <= limits.maximumBytes else {
            throw GarmentImageError.tooManyBytes(bytes: data.count, limit: limits.maximumBytes)
        }

        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            throw GarmentImageError.unreadableFile
        }
        guard let declaredType = CGImageSourceGetType(source) as String? else {
            throw GarmentImageError.unreadableFile
        }
        guard limits.allowedTypeIdentifiers.contains(declaredType) else {
            throw GarmentImageError.unsupportedType(declaredType)
        }

        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let width = properties?[kCGImagePropertyPixelWidth] as? Int
        let height = properties?[kCGImagePropertyPixelHeight] as? Int

        if let width, let height {
            guard width * height <= limits.maximumPixels else {
                throw GarmentImageError.tooManyPixels(pixels: width * height, limit: limits.maximumPixels)
            }
            guard min(width, height) >= limits.minimumEdge else {
                throw GarmentImageError.tooSmall(width: width, height: height, minimumEdge: limits.minimumEdge)
            }
        }

        guard let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw GarmentImageError.decodeFailed
        }

        // The header is a claim, not a fact. Re-check what actually decoded.
        guard image.width * image.height <= limits.maximumPixels else {
            throw GarmentImageError.tooManyPixels(pixels: image.width * image.height, limit: limits.maximumPixels)
        }
        guard min(image.width, image.height) >= limits.minimumEdge else {
            throw GarmentImageError.tooSmall(
                width: image.width,
                height: image.height,
                minimumEdge: limits.minimumEdge
            )
        }

        return image
    }
}

// MARK: - Raster

/// A decoded image as plain sRGB bytes, at a size Lumii chose.
///
/// Analysis never runs on the original: a 48-megapixel photo would cost a
/// second of work to tell you a jumper is navy. Everything downstream reads
/// this instead, so the cost of analysis does not depend on the camera.
public struct RasterImage: Sendable, Equatable {
    public let width: Int
    public let height: Int
    /// Row-major RGB, three bytes per pixel, sRGB, no alpha.
    public let rgb: [UInt8]

    public init(width: Int, height: Int, rgb: [UInt8]) {
        self.width = width
        self.height = height
        self.rgb = rgb
    }

    public var pixelCount: Int { width * height }

    public func color(atX x: Int, y: Int) -> RGBColor {
        let offset = (y * width + x) * 3
        return RGBColor(r8: rgb[offset], g8: rgb[offset + 1], b8: rgb[offset + 2])
    }

    /// Rec.709 luma on the gamma-encoded values, 0...255.
    ///
    /// Deliberately *not* linear luminance: clipping is a property of the
    /// stored encoding, and a pixel at 255 is unrecoverable whatever its
    /// linear value would have been.
    public var luminance: LuminancePlane {
        var values = [Double](repeating: 0, count: pixelCount)
        for index in 0..<pixelCount {
            let offset = index * 3
            values[index] =
                0.2126 * Double(rgb[offset])
                + 0.7152 * Double(rgb[offset + 1])
                + 0.0722 * Double(rgb[offset + 2])
        }
        return LuminancePlane(width: width, height: height, values: values)
    }

    /// Draws `image` into a plain sRGB buffer, shrinking it so the long edge is
    /// at most `maximumEdge`. Never enlarges: inventing pixels would invent
    /// sharpness the photo does not have.
    public static func make(from image: CGImage, maximumEdge: Int) -> RasterImage? {
        let sourceWidth = image.width
        let sourceHeight = image.height
        guard sourceWidth > 0, sourceHeight > 0, maximumEdge > 0 else { return nil }

        let longEdge = max(sourceWidth, sourceHeight)
        let scale = longEdge > maximumEdge ? Double(maximumEdge) / Double(longEdge) : 1
        let width = max(1, Int((Double(sourceWidth) * scale).rounded()))
        let height = max(1, Int((Double(sourceHeight) * scale).rounded()))

        let bytesPerRow = width * 4
        var buffer = [UInt8](repeating: 0, count: bytesPerRow * height)
        let bitmapInfo = CGImageAlphaInfo.noneSkipLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue

        let drew = buffer.withUnsafeMutableBytes { raw -> Bool in
            guard let base = raw.baseAddress,
                  let context = CGContext(
                      data: base,
                      width: width,
                      height: height,
                      bitsPerComponent: 8,
                      bytesPerRow: bytesPerRow,
                      space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                      bitmapInfo: bitmapInfo
                  )
            else { return false }
            context.interpolationQuality = .high
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drew else { return nil }

        var rgb = [UInt8](repeating: 0, count: width * height * 3)
        for index in 0..<(width * height) {
            rgb[index * 3] = buffer[index * 4]
            rgb[index * 3 + 1] = buffer[index * 4 + 1]
            rgb[index * 3 + 2] = buffer[index * 4 + 2]
        }
        return RasterImage(width: width, height: height, rgb: rgb)
    }
}

/// One channel of brightness, 0...255, row-major.
public struct LuminancePlane: Sendable, Equatable {
    public let width: Int
    public let height: Int
    public let values: [Double]

    public init(width: Int, height: Int, values: [Double]) {
        self.width = width
        self.height = height
        self.values = values
    }

    public var pixelCount: Int { width * height }

    public func value(atX x: Int, y: Int) -> Double { values[y * width + x] }
}
