import SwiftUI
import UIKit

/// The system camera, restricted to one still photograph of a garment.
///
/// There is no custom capture UI here on purpose: `UIImagePickerController` is
/// the camera every other iPhone app uses (Jakob's Law), it is a single
/// well-understood permission, and it hands back one image with no live-frame
/// stream for anything to quietly analyse.
///
/// Nothing in this file — or anywhere downstream of it — detects faces, bodies,
/// poses, or people. The image goes straight to `GarmentVisionAnalyzer`, which
/// runs Apple's foreground-subject mask and colour clustering and nothing else.
struct GarmentCameraPicker: UIViewControllerRepresentable {

    /// Whether this device has a camera at all. False in the simulator, where
    /// the interface must say so plainly rather than offering a dead button.
    static var isAvailable: Bool {
        UIImagePickerController.isSourceTypeAvailable(.camera)
    }

    let onCapture: (CGImage) -> Void
    let onCancel: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onCapture: onCapture, onCancel: onCancel)
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let controller = UIImagePickerController()
        controller.sourceType = .camera
        controller.cameraCaptureMode = .photo
        controller.allowsEditing = false
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        private let onCapture: (CGImage) -> Void
        private let onCancel: () -> Void

        init(onCapture: @escaping (CGImage) -> Void, onCancel: @escaping () -> Void) {
            self.onCapture = onCapture
            self.onCancel = onCancel
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            guard let image = info[.originalImage] as? UIImage,
                  let cgImage = image.uprightCGImage
            else {
                onCancel()
                return
            }
            onCapture(cgImage)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onCancel()
        }
    }
}

extension UIImage {
    /// The image with its EXIF rotation baked in.
    ///
    /// `UIImage.cgImage` ignores `imageOrientation`, so a photo taken in
    /// portrait arrives sideways. That does not change a colour histogram, but
    /// it does change the preview the user sees and every mask coordinate, so
    /// it is fixed once, here, at the boundary.
    var uprightCGImage: CGImage? {
        guard imageOrientation != .up else { return cgImage }
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = scale
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        let redrawn = renderer.image { _ in
            draw(in: CGRect(origin: .zero, size: size))
        }
        return redrawn.cgImage
    }
}
