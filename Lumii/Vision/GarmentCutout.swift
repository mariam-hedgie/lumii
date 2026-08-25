import CoreGraphics
import Foundation

/// Renders the garment on its own.
///
/// The cutout is for the person, not for the analysis: colour extraction reads
/// the mask directly. What this produces is the picture a review card shows so
/// the user can see exactly what Lumii thought the garment was — which is the
/// only way they can tell that it got the wrong object.
public enum GarmentCutout {

    /// The garment with its background removed, cropped to the subject.
    ///
    /// Returns nil when the mask covers nothing, which is a real outcome rather
    /// than an error: there is simply no cutout to show.
    public static func render(image: CGImage, mask: SubjectMask, padding: Int = 8) -> CGImage? {
        guard mask.width > 0, mask.height > 0, image.width > 0, image.height > 0 else { return nil }
        guard let box = mask.boundingBox else { return nil }

        let scaleX = Double(image.width) / Double(mask.width)
        let scaleY = Double(image.height) / Double(mask.height)

        let padded = box.insetBy(dx: CGFloat(-padding), dy: CGFloat(-padding))
        let originX = max(0, Int((Double(padded.minX) * scaleX).rounded(.down)))
        let originY = max(0, Int((Double(padded.minY) * scaleY).rounded(.down)))
        let maxX = min(image.width, Int((Double(padded.maxX) * scaleX).rounded(.up)))
        let maxY = min(image.height, Int((Double(padded.maxY) * scaleY).rounded(.up)))
        let cropWidth = maxX - originX
        let cropHeight = maxY - originY
        guard cropWidth > 0, cropHeight > 0 else { return nil }

        guard let alphaMask = grayscaleImage(from: mask) else { return nil }

        let bytesPerRow = cropWidth * 4
        guard let context = CGContext(
            data: nil,
            width: cropWidth,
            height: cropHeight,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        ) else { return nil }

        context.interpolationQuality = .high
        context.clear(CGRect(x: 0, y: 0, width: cropWidth, height: cropHeight))

        // The mask grid and the photo share an orientation but not a scale, so
        // the mask is stretched over the whole photo and the photo is drawn
        // offset into the crop. Quartz's origin is bottom-left, so the crop's
        // top-left offset becomes this negative y.
        let flippedOriginY = image.height - maxY
        let drawRect = CGRect(
            x: -Double(originX),
            y: -Double(flippedOriginY),
            width: Double(image.width),
            height: Double(image.height)
        )

        context.saveGState()
        context.clip(to: drawRect, mask: alphaMask)
        context.draw(image, in: drawRect)
        context.restoreGState()

        return context.makeImage()
    }

    /// The mask as an 8-bit grey image, where 255 means "this is the garment".
    ///
    /// No flip: `clip(to:mask:)` maps a mask into its rectangle with the same
    /// orientation `draw(_:in:)` uses for an image, so a mask drawn into the
    /// same rectangle as the photo lines up with it row for row.
    static func grayscaleImage(from mask: SubjectMask) -> CGImage? {
        guard mask.width > 0, mask.height > 0 else { return nil }
        guard let provider = CGDataProvider(data: Data(mask.coverage) as CFData) else { return nil }
        return CGImage(
            width: mask.width,
            height: mask.height,
            bitsPerComponent: 8,
            bitsPerPixel: 8,
            bytesPerRow: mask.width,
            space: CGColorSpaceCreateDeviceGray(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: true,
            intent: .defaultIntent
        )
    }
}
