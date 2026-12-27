import AVFoundation
import SwiftUI
import UIKit

/// Takes one photo with the system camera and hands back JPEG data. Only offered when a camera exists. Without camera
/// permission it says so and links to Settings, where the system camera would show only a black screen.
struct CameraPicker: View {
    let onCapture: (Data) -> Void
    @Environment(\.dismiss) private var dismiss
    /// Nil until the user has answered the system's prompt.
    @State private var isAllowed: Bool?

    static var isAvailable: Bool {
        UIImagePickerController.isSourceTypeAvailable(.camera)
    }

    var body: some View {
        Group {
            switch isAllowed {
            case true?: SystemCamera(onCapture: onCapture)
            case false?: denied
            case nil: Color.black
            }
        }
        .task {
            // Asks the first time; afterwards this returns the earlier answer.
            isAllowed = await AVCaptureDevice.requestAccess(for: .video)
        }
    }

    private var denied: some View {
        ContentUnavailableView {
            Label("Cria can't use the camera", systemImage: "camera")
        } description: {
            Text("Allow camera access for Cria in Settings to take a photo. You can still choose one from your library.")
        } actions: {
            Button("Open Settings") { ExternalLink.openAppSettings() }
                .buttonStyle(.borderedProminent)
            Button("Cancel") { dismiss() }
                .frame(minHeight: 44)
        }
        .background(Color(.background))
    }
}

private struct SystemCamera: UIViewControllerRepresentable {
    let onCapture: (Data) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> CameraCoordinator {
        CameraCoordinator(onCapture: onCapture, onFinish: { dismiss() })
    }
}

final class CameraCoordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    private let onCapture: (Data) -> Void
    private let onFinish: () -> Void

    init(onCapture: @escaping (Data) -> Void, onFinish: @escaping () -> Void) {
        self.onCapture = onCapture
        self.onFinish = onFinish
    }

    func imagePickerController(
        _ picker: UIImagePickerController,
        didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
    ) {
        if let image = info[.originalImage] as? UIImage, let data = image.jpegData(compressionQuality: 0.85) {
            onCapture(data)
        }
        onFinish()
    }

    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        onFinish()
    }
}
