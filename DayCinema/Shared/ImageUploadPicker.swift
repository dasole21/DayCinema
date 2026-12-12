import SwiftUI
import PhotosUI
#if os(iOS)
import UIKit
#endif

struct ImageUploadPicker: View {
    let onImage: (Data) throws -> Void
    let onError: (Error) -> Void
    var flatBackground = false
    @State private var photo: PhotosPickerItem?
    @State private var loading = false
    #if os(iOS)
    @State private var showingCamera = false
    @State private var cameraResult: Result<Data, Error>?
    #endif

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("이미지 직접 사용하기")
                    .font(.headline)
                    .foregroundStyle(ReelStyle.ink)
                Spacer()
                ContentRightsNotice(context: .image, showsSummary: false, compact: true)
            }
            #if os(iOS)
            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                Text("사진을 찍거나 보관함에서 선택해요.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                Text("보관함에서 사진을 선택해요.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            #else
            Text("보관함에서 사진을 선택해요.")
                .font(.footnote)
                .foregroundStyle(.secondary)
            #endif
            #if os(iOS)
            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                Button("카메라로 촬영", systemImage: "camera") {
                    showingCamera = true
                }
                .buttonStyle(ReelButtonStyle(secondary: true))
                .disabled(loading)
                .accessibilityIdentifier("upload-camera")
            }
            #endif
            PhotosPicker(selection: $photo, matching: .images) {
                Label("사진에서 선택", systemImage: "photo.on.rectangle")
            }
            .buttonStyle(ReelButtonStyle(secondary: true))
            .disabled(loading)
            .accessibilityIdentifier("upload-photo")
            if loading { ProgressView("이미지를 가져오는 중") }
        }
        .padding(18)
        .modifier(ReelGlassSurface(cornerRadius: 18, flat: flatBackground))
        #if os(iOS)
        .fullScreenCover(isPresented: $showingCamera, onDismiss: handleCameraResult) {
            CameraCaptureView { result in
                cameraResult = result
                showingCamera = false
            }
            .ignoresSafeArea()
        }
        #endif
        .task(id: photo) {
            guard let selectedPhoto = photo else { return }
            loading = true
            defer { loading = false }
            do {
                guard let data = try await selectedPhoto.loadTransferable(type: Data.self) else {
                    throw DayCinemaError.invalidImage
                }
                try Task.checkCancellation()
                guard selectedPhoto == photo else { return }
                try onImage(data)
                photo = nil
            } catch is CancellationError {} catch { onError(error) }
        }
    }

    #if os(iOS)
    private func handleCameraResult() {
        guard let result = cameraResult else { return }
        cameraResult = nil
        switch result {
        case .success(let data):
            do {
                try onImage(data)
            } catch {
                onError(error)
            }
        case .failure(let error):
            onError(error)
        }
    }
    #endif
}

#if os(iOS)
private struct CameraCaptureView: UIViewControllerRepresentable {
    let completion: (Result<Data, Error>) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator {
        Coordinator(completion: completion, dismiss: dismiss)
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let completion: (Result<Data, Error>) -> Void
        let dismiss: DismissAction

        init(completion: @escaping (Result<Data, Error>) -> Void, dismiss: DismissAction) {
            self.completion = completion
            self.dismiss = dismiss
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            dismiss()
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            guard let image = info[.originalImage] as? UIImage,
                let data = image.jpegData(compressionQuality: 0.95) else {
                completion(.failure(DayCinemaError.invalidImage))
                return
            }
            completion(.success(data))
        }
    }
}
#endif

