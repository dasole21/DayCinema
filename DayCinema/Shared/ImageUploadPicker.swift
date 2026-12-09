import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

struct ImageUploadPicker: View {
    let onImage: (Data) throws -> Void
    let onError: (Error) -> Void
    @State private var photo: PhotosPickerItem?
    @State private var importing = false
    @State private var loading = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("이미지 직접 사용하기")
                .font(.headline)
            Text("AI로 만들지 않고 선택한 이미지를 그대로 사용해요.")
                .font(.footnote)
                .foregroundStyle(.secondary)
            ContentRightsNotice(context: .image)
            PhotosPicker(selection: $photo, matching: .images) {
                Label("사진에서 선택", systemImage: "photo.on.rectangle")
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.bordered)
            .disabled(loading)
            .accessibilityIdentifier("upload-photo")
            Button("파일에서 선택", systemImage: "folder") { importing = true }
                .frame(maxWidth: .infinity, minHeight: 44)
                .disabled(loading)
                .accessibilityIdentifier("upload-file")
            if loading { ProgressView("이미지를 가져오는 중") }
        }
        .padding(18)
        .background(ReelStyle.surface, in: RoundedRectangle(cornerRadius: 18))
        .fileImporter(isPresented: $importing, allowedContentTypes: [.image]) { result in
            switch result {
            case .success(let url):
                loading = true
                Task {
                    defer { loading = false }
                    do {
                        let data = try await ImageUploadReader().read(url)
                        try Task.checkCancellation()
                        try onImage(data)
                    } catch { onError(error) }
                }
            case .failure(let error):
                let cocoa = error as NSError
                if cocoa.domain != NSCocoaErrorDomain || cocoa.code != CocoaError.userCancelled.rawValue {
                    onError(error)
                }
            }
        }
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
}

private actor ImageUploadReader {
    func read(_ url: URL) throws -> Data {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        return try Data(contentsOf: url)
    }
}
