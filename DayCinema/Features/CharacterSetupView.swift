import SwiftUI
import ImagePlayground
import PhotosUI
import UniformTypeIdentifiers

struct CharacterSetupView: View {
    let store: DayCinemaStore
    var editingCharacterID: UUID? = nil
    @Environment(\.dismiss) private var dismiss
    @Environment(\.supportsImagePlayground) private var supportsGeneration
    @State private var generation: ImageGenerationInput?
    @State private var confirmingExit = false
    @State private var generationError: String?

    private var profile: Binding<CharacterProfile> {
        Binding(
            get: { store.characterDraft(for: editingCharacterID)?.profile ?? .empty },
            set: { value in
                store.perform { try store.editCharacter(characterID: editingCharacterID) { $0.profile = value } }
            })
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 24) {
                    ReelSectionHeading(
                        eyebrow: "THE MAIN CHARACTER", title: editingCharacterID == nil ? "이야기의 주인공은, 나" : "주인공 편집")
                    Text(
                        editingCharacterID == nil
                            ? (supportsGeneration
                                ? "사진을 참고하거나 원하는 모습으로 만들어 보세요.\n저장한 주인공을 장면마다 선택할 수 있어요."
                                : "사진을 선택해 주인공을 만들 수 있어요.")
                            : "이름·외형·이미지를 수정할 수 있어요. 기존 일기와 장면의 주인공은 그대로 유지돼요."
                    )
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineSpacing(4)
                    if let draft = store.characterDraft(for: editingCharacterID) {
                        ReelField(title: "주인공의 이름", placeholder: "어떻게 부를까요?", text: profile.name, identifier: "character-name")
                        if !supportsGeneration { GenerationUnavailableNotice() }
                        if draft.candidate != nil || draft.baseImageFile != nil {
                            Text(
                                draft.candidate == nil && draft.baseImageFile != nil
                                    ? "저장된 이미지를 유지해요."
                                    : draft.candidate?.origin == .uploaded
                                        ? "선택한 이미지를 주인공의 기준 이미지로 보관해요." : "아래 외형이나 참고 이미지를 바꾸면 새로 생성해야 해요."
                            )
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        }
                        ImageUploadPicker(
                            onImage: { data in
                                try store.stageUploadedCharacterImage(
                                    data, draftID: draft.id, characterID: editingCharacterID)
                            }, onError: { store.errorMessage = $0.localizedDescription })
                        if supportsGeneration {
                            Text("AI로 새롭게 만들고 싶다면")
                                .font(.headline)
                            CharacterReferencePhotos(store: store, editingCharacterID: editingCharacterID)
                        }
                        if supportsGeneration {
                            CharacterProfileFields(profile: profile)
                            Button(draft.candidate == nil ? "주인공 이미지 만들기" : "다른 모습으로 다시 만들기", systemImage: "sparkles") {
                                do {
                                    generation = try store.characterInput(characterID: editingCharacterID)
                                } catch {
                                    generationError = error.localizedDescription
                                }
                            }
                            .buttonStyle(ReelButtonStyle(secondary: draft.candidate != nil))
                            .disabled(!store.importingReferences.isEmpty)
                        }
                        if editingCharacterID != nil && supportsGeneration {
                            Text("기존 이미지를 유지한 채 저장할 수 있어요. 외형을 바꿨다면 이미지를 다시 만들거나 직접 선택해 주세요.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        if supportsGeneration {
                            Text("참고 이미지는 외형을 안내하는 데 사용돼요. 완전히 같은 얼굴이나 체형이 보장되지는 않아요.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        if draft.candidate != nil || draft.baseImageFile != nil || draft.referenceFile != nil {
                            CharacterPreview(draft: draft, directory: store.imagesDirectory)
                        }
                    }
                }
                .padding(24)
                .frame(maxWidth: 650)
            }
            .scrollDismissesKeyboard(.interactively)
            .accessibilityIdentifier("character-setup-scroll")
            .frame(maxWidth: .infinity)
            .background(ReelStyle.paper)
            .navigationTitle(editingCharacterID == nil ? "나의 주인공" : "주인공 편집")
            .safeAreaInset(edge: .top) { ReelErrorBanner(store: store) }
            .safeAreaInset(edge: .bottom) {
                if let draft = store.characterDraft(for: editingCharacterID) {
                    Button(editingCharacterID == nil ? "이 주인공으로 시작하기" : "변경사항 저장", systemImage: "checkmark") {
                        store.perform {
                            try store.confirmCharacter(characterID: editingCharacterID)
                            dismiss()
                        }
                    }
                    .buttonStyle(ReelButtonStyle())
                    .disabled((draft.candidate == nil && draft.baseImageFile == nil) || !store.importingReferences.isEmpty)
                    .accessibilityIdentifier(editingCharacterID == nil ? "character-save" : "character-save-toolbar")
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .frame(maxWidth: 650)
                    .frame(maxWidth: .infinity)
                    .background(ReelStyle.paper)
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("닫기") { confirmingExit = true } }
            }
            .confirmInteractiveExit { confirmingExit = true }
            .alert(editingCharacterID == nil ? "주인공 만들기를 나갈까요?" : "주인공 편집을 나갈까요?", isPresented: $confirmingExit) {
                Button("계속 작성", role: .cancel) {}
                Button("나가기") { dismiss() }
            } message: {
                Text("입력한 내용은 저장돼요. 나중에 이어서 만들 수 있어요.")
            }
            .alert("이미지 생성 안내", isPresented: Binding(
                get: { generationError != nil },
                set: { if !$0 { generationError = nil } }
            )) {
                Button("확인", role: .cancel) { generationError = nil }
            } message: {
                Text(generationError ?? "")
            }
            .modifier(
                GenerationPresenter(
                    input: $generation, directory: store.imagesDirectory,
                    onImage: { url, input in
                        try store.stageCharacterImage(url, input: input, characterID: editingCharacterID)
                    }, onError: { generationError = $0.localizedDescription }))
        }
    }
}

private struct CharacterPreview: View {
    let draft: CharacterDraft
    let directory: URL
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ReelImage(
                url: (draft.candidate?.filename ?? draft.baseImageFile ?? draft.referenceFile)
                    .map { directory.appending(path: $0) }
            )
            .frame(
                height: draft.candidate == nil && draft.baseImageFile == nil && draft.referenceFile == nil ? 170 : 290
            )
            .clipShape(RoundedRectangle(cornerRadius: 28))
            HStack {
                Text(
                    draft.candidate?.origin == .uploaded
                        ? "직접 선택한 주인공"
                        : draft.candidate != nil
                            ? "새로 만든 주인공"
                            : draft.baseImageFile != nil
                                ? "저장된 주인공 이미지" : draft.referenceFile != nil ? "선택한 참고 이미지" : "어떤 모습의 주인공일까요?"
                )
                .font(.footnote)
                .foregroundStyle(.secondary)
                Spacer()
                Image(systemName: "sparkles")
                    .foregroundStyle(ReelStyle.accent)
            }
        }
    }
}

struct CharacterProfileFields: View {
    @Binding var profile: CharacterProfile
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            ReelField(title: "머리와 헤어스타일", placeholder: "예: 검은색 단발", text: $profile.hair)
            ReelField(title: "기억할 만한 특징", placeholder: "예: 둥근 안경, 주근깨", text: $profile.accessories)
            ReelField(title: "기본 의상", placeholder: "예: 크림색 니트와 청바지", text: $profile.outfit)
            DisclosureGroup("외형 자세히 설정") {
                VStack(spacing: 18) {
                    ReelField(title: "성별 표현", placeholder: "지정하지 않아도 괜찮아요", text: $profile.gender)
                    ReelField(title: "연령대", placeholder: "예: 30대", text: $profile.age)
                    ReelField(title: "키", placeholder: "예: 168cm, 큰 편", text: $profile.height)
                    ReelField(title: "체형", placeholder: "원하는 체형을 적어 주세요", text: $profile.build)
                    ReelField(title: "피부", placeholder: "피부색 또는 특징", text: $profile.skin)
                    ReelField(title: "얼굴과 인상", placeholder: "얼굴형, 눈, 인상", text: $profile.face, multiline: true)
                }
                .padding(.top, 16)
            }
            .padding(16)
            .background(ReelStyle.surface, in: RoundedRectangle(cornerRadius: 16))
        }
    }
}

private struct CharacterReferencePhotos: View {
    let store: DayCinemaStore
    var editingCharacterID: UUID? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ReelSectionHeading(eyebrow: "A PHOTO OF YOU", title: "참고 사진 한 장")
            Text("원하는 사진 한 장을 선택해 주세요. 선택한 사진을 주인공 이미지 생성에 참고해요.")
                .font(.footnote)
                .foregroundStyle(.secondary)
            ContentRightsNotice(context: .image)
            ReferencePhotoSlot(store: store, editingCharacterID: editingCharacterID)
            Text("사진 없이 외형 설명만으로도 주인공을 만들 수 있어요.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

private struct ReferencePhotoSlot: View {
    let store: DayCinemaStore
    var editingCharacterID: UUID? = nil
    private let angle: ReferenceAngle = .front
    @State private var photo: PhotosPickerItem?
    @State private var importing = false
    @State private var loading = false

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ReelImage(url: store.characterDraft(for: editingCharacterID)?.file(for: angle).map(store.imageURL))
                .frame(width: 94, height: 128)
                .clipShape(RoundedRectangle(cornerRadius: 14))
            VStack(alignment: .leading, spacing: 8) {
                Text("참고 사진")
                    .font(
                        .subheadline
                            .bold())
                Text("얼굴과 외형이 잘 보이는 사진을 골라 주세요")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack(spacing: 12) {
                    PhotosPicker(selection: $photo, matching: .images) { Text("사진 선택") }
                        .disabled(loading)
                    Button("파일") { importing = true }
                        .disabled(loading)
                }
                .font(.subheadline)
                .frame(minHeight: 44)
                if loading { ProgressView() }
                if store.characterDraft(for: editingCharacterID)?.file(for: angle) != nil {
                    Button("제거", role: .destructive) {
                        store.perform {
                            try store.editCharacter(characterID: editingCharacterID) { $0.setFile(nil, for: angle) }
                            photo = nil
                        }
                    }
                    .font(.caption)
                    .disabled(loading)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(ReelStyle.surface, in: RoundedRectangle(cornerRadius: 18))
        .accessibilityIdentifier("reference-\(angle.rawValue)")
        .fileImporter(isPresented: $importing, allowedContentTypes: [.image]) { result in
            if case .success(let url) = result {
                store.perform {
                    let scoped = url.startAccessingSecurityScopedResource()
                    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                    try store.importReference(Data(contentsOf: url), angle: angle, characterID: editingCharacterID)
                }
            } else if case .failure(let error) = result, (error as NSError).code != CocoaError.userCancelled.rawValue {
                store.errorMessage = error.localizedDescription
            }
        }
        .task(id: photo) {
            guard let photo else { return }
            let draftID = store.characterDraft(for: editingCharacterID)?.id
            loading = true
            store.importingReferences.insert(angle)
            defer {
                loading = false
                store.importingReferences.remove(angle)
            }
            do {
                guard let data = try await photo.loadTransferable(type: Data.self) else {
                    throw DayCinemaError.invalidImage
                }
                try Task.checkCancellation()
                guard self.photo == photo, draftID == store.characterDraft(for: editingCharacterID)?.id else { return }
                try store.importReference(data, angle: angle, characterID: editingCharacterID)
            } catch is CancellationError {} catch { store.errorMessage = error.localizedDescription }
        }
    }
}
