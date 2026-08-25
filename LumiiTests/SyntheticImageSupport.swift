import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
@testable import Lumii

/// Images made of arithmetic.
///
/// Deliberately no photograph fixtures anywhere in this repository: a garment
/// photo is the user's, and a repo of them is exactly the kind of quiet data
/// collection this product exists not to do. Everything the vision pipeline is
/// tested against is generated here, in memory, from a function of x and y.
enum SyntheticImage {

    // MARK: Buffers

    /// Row-major RGB bytes.
    struct Buffer {
        var width: Int
        var height: Int
        var rgb: [UInt8]

        init(width: Int, height: Int, pixel: (Int, Int) -> (UInt8, UInt8, UInt8)) {
            self.width = width
            self.height = height
            var bytes = [UInt8](repeating: 0, count: width * height * 3)
            for y in 0..<height {
                for x in 0..<width {
                    let (r, g, b) = pixel(x, y)
                    let offset = (y * width + x) * 3
                    bytes[offset] = r
                    bytes[offset + 1] = g
                    bytes[offset + 2] = b
                }
            }
            rgb = bytes
        }

        init(width: Int, height: Int, rgb: [UInt8]) {
            self.width = width
            self.height = height
            self.rgb = rgb
        }

        /// Separable box blur, repeated. Three passes approximate a Gaussian
        /// closely enough to stand in for an out-of-focus lens.
        func blurred(radius: Int, passes: Int = 3) -> Buffer {
            var current = rgb
            for _ in 0..<passes {
                current = Self.boxPass(current, width: width, height: height, radius: radius, horizontal: true)
                current = Self.boxPass(current, width: width, height: height, radius: radius, horizontal: false)
            }
            return Buffer(width: width, height: height, rgb: current)
        }

        private static func boxPass(
            _ source: [UInt8],
            width: Int,
            height: Int,
            radius: Int,
            horizontal: Bool
        ) -> [UInt8] {
            var result = [UInt8](repeating: 0, count: source.count)
            for y in 0..<height {
                for x in 0..<width {
                    var totals = [0, 0, 0]
                    var count = 0
                    for offset in -radius...radius {
                        let sx = horizontal ? min(max(x + offset, 0), width - 1) : x
                        let sy = horizontal ? y : min(max(y + offset, 0), height - 1)
                        let index = (sy * width + sx) * 3
                        totals[0] += Int(source[index])
                        totals[1] += Int(source[index + 1])
                        totals[2] += Int(source[index + 2])
                        count += 1
                    }
                    let index = (y * width + x) * 3
                    result[index] = UInt8(totals[0] / count)
                    result[index + 1] = UInt8(totals[1] / count)
                    result[index + 2] = UInt8(totals[2] / count)
                }
            }
            return result
        }

        /// Scales every channel towards black, as underexposure does.
        func darkened(by factor: Double) -> Buffer {
            Buffer(width: width, height: height, rgb: rgb.map { UInt8(min(255, max(0, Double($0) * factor))) })
        }

        var cgImage: CGImage? {
            var rgba = [UInt8](repeating: 255, count: width * height * 4)
            for index in 0..<(width * height) {
                rgba[index * 4] = rgb[index * 3]
                rgba[index * 4 + 1] = rgb[index * 3 + 1]
                rgba[index * 4 + 2] = rgb[index * 3 + 2]
            }
            guard let provider = CGDataProvider(data: Data(rgba) as CFData) else { return nil }
            return CGImage(
                width: width,
                height: height,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: width * 4,
                space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue),
                provider: provider,
                decode: nil,
                shouldInterpolate: false,
                intent: .defaultIntent
            )
        }

        var raster: RasterImage { RasterImage(width: width, height: height, rgb: rgb) }

        var luminance: LuminancePlane { raster.luminance }
    }

    // MARK: Patterns

    static func solid(_ hex: String, width: Int = 128, height: Int = 128) -> Buffer {
        let color = bytes(hex)
        return Buffer(width: width, height: height) { _, _ in color }
    }

    /// A flat colour with a little sensor-like noise, so it is not perfectly
    /// uniform — real captures never are.
    static func noisySolid(_ hex: String, amplitude: Int = 3, width: Int = 128, height: Int = 128) -> Buffer {
        let color = bytes(hex)
        var generator = ColorClustering.SeededGenerator(seed: 42)
        return Buffer(width: width, height: height) { _, _ in
            func jitter(_ value: UInt8) -> UInt8 {
                let delta = Int.random(in: -amplitude...amplitude, using: &generator)
                return UInt8(min(255, max(0, Int(value) + delta)))
            }
            return (jitter(color.0), jitter(color.1), jitter(color.2))
        }
    }

    /// Vertical stripes: the standard "is it patterned" case.
    static func stripes(
        _ first: String,
        _ second: String,
        stripeWidth: Int = 8,
        width: Int = 128,
        height: Int = 128
    ) -> Buffer {
        let a = bytes(first)
        let b = bytes(second)
        return Buffer(width: width, height: height) { x, _ in
            (x / stripeWidth) % 2 == 0 ? a : b
        }
    }

    /// A garment colour with a small patch of another — navy with white
    /// buttons, the case an average gets wrong.
    static func patch(
        base: String,
        patch patchHex: String,
        patchFraction: Double = 0.2,
        width: Int = 128,
        height: Int = 128
    ) -> Buffer {
        let baseColor = bytes(base)
        let patchColor = bytes(patchHex)
        let cutoff = Int(Double(width) * (1 - patchFraction))
        return Buffer(width: width, height: height) { x, _ in
            x >= cutoff ? patchColor : baseColor
        }
    }

    /// A subject on a contrasting background, for masked-extraction tests.
    static func subject(
        _ subjectHex: String,
        onBackground backgroundHex: String,
        inset: Int = 24,
        width: Int = 128,
        height: Int = 128
    ) -> Buffer {
        let subject = bytes(subjectHex)
        let background = bytes(backgroundHex)
        return Buffer(width: width, height: height) { x, y in
            (x >= inset && x < width - inset && y >= inset && y < height - inset) ? subject : background
        }
    }

    static func bytes(_ hex: String) -> (UInt8, UInt8, UInt8) {
        guard let color = RGBColor(hex: hex) else { return (0, 0, 0) }
        return (
            UInt8((color.red * 255).rounded()),
            UInt8((color.green * 255).rounded()),
            UInt8((color.blue * 255).rounded())
        )
    }

    // MARK: Encoding

    static func data(from image: CGImage, type: UTType) -> Data? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            data as CFMutableData,
            type.identifier as CFString,
            1,
            nil
        ) else { return nil }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return data as Data
    }
}
