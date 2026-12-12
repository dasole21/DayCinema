import SwiftUI
import ImagePlayground

struct SceneEditorView: View {
    let store: DayCinemaStore
    let diaryID: UUID
    let sceneID: UUID
    @Environment(\.dismiss) private var dismiss
    @Environment(\.supportsImagePlayground) private var supportsGeneration
    @State private var generation: ImageGenerationInput?
    @State private var comparing = false
    @State private var selectingCharacter = false
    @State private var imageMethod: SceneImageMethod?

    private var allowsCharacterMode: Bool {
        #if DEBUG && targetEnvironment(simulator)
        return true
        #else
        return supportsGeneration
        #endif
    }

    private var content: Binding<SceneContent> {
        Binding(
            get: { store.diary(diaryID)?.scenes.first { $0.id == sceneID }?.content ?? SceneContent() },
            set: { value in
                store.perform { try store.editScene(diaryID: diaryID, sceneID: sceneID) { $0.content = value } }
            })
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                if let diary = store.diary(diaryID), let scene = diary.scenes.first(where: { $0.id == sceneID }) {
                    VStack(alignment: .leading, spacing: 24) {
                        SceneImageMethodPicker(
                            selection: $imageMethod,
                            allowsCharacterMode: allowsCharacterMode,
                            supportsGeneration: supportsGeneration
                        )
                        if imageMethod != nil {
                            ReelField(
                                title: "장면 제목", placeholder: "예: 퇴근길 작은 위로", text: content.title,
                                identifier: "scene-title", fieldBackground: ReelStyle.soft)
                                .padding(18)
                                .background(ReelStyle.sceneSectionSurface, in: RoundedRectangle(cornerRadius: 18))
                        }
                        if imageMethod == .character && allowsCharacterMode {
                            VStack(alignment: .leading, spacing: 20) {
                                Button {
                                    selectingCharacter = true
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 5) {
                                            Text("이 장면의 주인공")
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                            Text(
                                                diary.characters(for: scene).isEmpty
                                                    ? String(localized: "주인공 선택")
                                                    : diary.characters(for: scene).map(\.displayName).joined(separator: ", ")
                                            )
                                            .font(.headline)
                                            if scene.followsDiaryCharacter {
                                                Text("일기 기본 주인공 변경을 따라가요")
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                            }
                                        }
                                        Spacer()
                                        Image(systemName: "chevron.down")
                                    }
                                    .padding(16)
                                    .background(ReelStyle.soft, in: RoundedRectangle(cornerRadius: 16))
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("scene-choose-character")
                                SceneGenerationFields(content: content)
                                if diary.character(for: scene) == nil {
                                    Text("이 장면의 주인공을 선택하면 이미지를 만들 수 있어요.")
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                }
                                if !scene.content.isReady {
                                    Text("어디에서 무슨 일이 있었는지 적어 주세요.")
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                }
                                Button(scene.image == nil ? "이 장면 이미지 만들기" : "이미지 다시 만들기", systemImage: "sparkles") {
                                    store.perform { generation = try store.sceneInput(diaryID: diaryID, sceneID: sceneID) }
                                }
                                .buttonStyle(ReelButtonStyle(secondary: scene.candidate != nil))
                                .disabled(!supportsGeneration || !scene.content.isReady || diary.character(for: scene) == nil)
                                .accessibilityIdentifier("generate-scene-image")
                                Text("만들어진 이미지는 기준 캐릭터와 비교한 뒤 사용해 주세요. 기존 이미지는 새 장면을 확정할 때까지 유지돼요.")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(18)
                            .background(ReelStyle.sceneSectionSurface, in: RoundedRectangle(cornerRadius: 18))
                        }
                        if imageMethod == .photo {
                            ImageUploadPicker(
                                onImage: { data in
                                    try store.stageUploadedSceneImage(data, diaryID: diaryID, sceneID: sceneID)
                                    comparing = true
                                }, onError: { store.errorMessage = $0.localizedDescription })
                        }
                        if scene.candidate != nil || scene.image != nil {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("장면 이미지")
                                    .font(.headline)
                                ReelImage(url: (scene.candidate ?? scene.image).map { store.imageURL($0.filename) })
                                    .frame(height: 240)
                                    .clipShape(RoundedRectangle(cornerRadius: 24))
                                SceneStatusLabel(scene: scene, needsUpdate: diary.needsImageUpdate(scene))
                                if scene.candidate != nil {
                                    Button("새 이미지 확인", systemImage: "rectangle.on.rectangle") { comparing = true }
                                        .buttonStyle(ReelButtonStyle())
                                }
                                if diary.needsImageUpdate(scene) {
                                    Text("장면 설명이 바뀌었어요. 기존 이미지로 기록을 이어가거나 이미지를 변경할 수 있어요.")
                                        .font(.footnote)
                                        .foregroundStyle(ReelStyle.amber)
                                }
                            }
                        }
                        if imageMethod != nil {
                            ScenePlaybackFields(content: content)
                            SceneNarrationView(store: store, diaryID: diaryID, sceneID: sceneID)
                        }
                    }
                    .padding(24)
                    .frame(maxWidth: 650)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .accessibilityIdentifier("scene-editor-scroll")
            .frame(maxWidth: .infinity)
            .background(ReelStyle.paper)
            .navigationTitle("장면 편집")
            .onAppear {
                guard imageMethod == nil,
                    let scene = store.diary(diaryID)?.scenes.first(where: { $0.id == sceneID }),
                    let image = scene.candidate ?? scene.image else { return }
                imageMethod = image.origin == .uploaded ? .photo : .character
            }
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("적용") { dismiss() } } }
            .safeAreaInset(edge: .top) { ReelErrorBanner(store: store) }
            .sheet(isPresented: $selectingCharacter) {
                SceneCastSelectionView(
                    store: store,
                    diaryID: diaryID,
                    selected: store.diary(diaryID)?.scenes.first(where: { $0.id == sceneID })?.selectedCharacters,
                    inherited: store.diary(diaryID)?.character,
                    binding: store.diary(diaryID)?.scenes.first(where: { $0.id == sceneID })?.castBinding
                ) { usesDefault, ids in
                    try store.selectSceneCast(
                        usesDiaryDefault: usesDefault, additionalIDs: ids, diaryID: diaryID, sceneID: sceneID)
                }
            }
            .sheet(isPresented: $comparing) { SceneImageReview(store: store, diaryID: diaryID, sceneID: sceneID) }
            .modifier(
                GenerationPresenter(
                    input: $generation, directory: store.imagesDirectory,
                    onImage: { url, input in
                        try store.stageSceneImage(url, diaryID: diaryID, sceneID: sceneID, input: input)
                    }, onError: { store.errorMessage = $0.localizedDescription }))
        }
    }
}

private enum SceneImageMethod {
    case character
    case photo
}

private struct SceneImageMethodPicker: View {
    @Binding var selection: SceneImageMethod?
    let allowsCharacterMode: Bool
    let supportsGeneration: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("장면을 어떻게 만들까요?")
                .font(.headline)
            HStack(spacing: 12) {
                methodButton("캐릭터로 만들기", icon: "person.crop.square", method: .character)
                    .disabled(!allowsCharacterMode)
                methodButton("사진 사용하기", icon: "photo", method: .photo)
            }
            if !supportsGeneration {
                GenerationUnavailableNotice(fillsWidth: true)
            }
        }
        .padding(18)
        .background(ReelStyle.sceneSectionSurface, in: RoundedRectangle(cornerRadius: 18))
    }

    private func methodButton(_ title: LocalizedStringKey, icon: String, method: SceneImageMethod) -> some View {
        Button {
            selection = method
        } label: {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 64)
                .background(selection == method ? ReelStyle.action : ReelStyle.surface, in: RoundedRectangle(cornerRadius: 16))
                .foregroundStyle(selection == method ? .white : ReelStyle.ink)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(method == .photo ? "scene-method-photo" : "scene-method-character")
        .accessibilityAddTraits(selection == method ? .isSelected : [])
    }
}

private struct SceneGenerationFields: View {
    @Binding var content: SceneContent

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            ReelField(
                title: "무슨 일이 있었나요?", placeholder: "예: 창가에 앉아 커피를 마셨어요", text: $content.action, multiline: true,
                identifier: "scene-action", fieldBackground: ReelStyle.soft)
            ReelField(
                title: "어디였나요?", placeholder: "예: 골목의 작은 카페", text: $content.background, identifier: "scene-background",
                fieldBackground: ReelStyle.soft)
            ReelField(title: "어떤 분위기였나요?", placeholder: "예: 차분함, 따뜻함, 설렘", text: $content.mood, fieldBackground: ReelStyle.soft)
            ReelField(
                title: "이 장면의 의상", placeholder: "비워두면 주인공의 기본 의상을 사용해요", text: $content.outfit,
                multiline: true, identifier: "scene-outfit", fieldBackground: ReelStyle.soft)
            Text("장면 의상을 입력하면 이 장면에만 적용돼요. 비워두면 각 주인공의 기본 의상을 사용해요.")
                .font(.footnote)
                .foregroundStyle(.secondary)
            DisclosureGroup("장면 자세히 설정") {
                VStack(spacing: 18) {
                    ReelField(title: "시간대", placeholder: "예: 해 질 무렵", text: $content.time)
                    ReelField(title: "날씨와 계절", placeholder: "예: 비가 그친 가을", text: $content.weather)
                    ReelField(
                        title: "표정과 자세", placeholder: "예: 웃으며 컵을 두 손으로 감싼 모습", text: $content.expression,
                        multiline: true)
                    ReelField(title: "주요 소품", placeholder: "예: 흰 머그컵, 접은 우산", text: $content.props)
                    ReelField(title: "구도", placeholder: "예: 창가에 앉은 상반신", text: $content.framing)
                }
                .padding(.top, 16)
            }
            .padding(16)
            .background(ReelStyle.soft, in: RoundedRectangle(cornerRadius: 16))
        }
    }
}

private struct ScenePlaybackFields: View {
    @Binding var content: SceneContent

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("상영할 때는 이렇게")
                .font(.headline)
                .foregroundStyle(ReelStyle.ink)
            ReelField(
                title: "화면 자막", placeholder: "예: 잠깐 쉬어가도 괜찮았다", text: $content.caption,
                multiline: true, identifier: "scene-caption", fieldBackground: ReelStyle.soft)
            Stepper(value: $content.duration, in: 3...12, step: 1) {
                Text("장면 재생 시간 · \(Int(content.duration))초")
            }
            .padding(16)
            .background(ReelStyle.soft, in: RoundedRectangle(cornerRadius: 14))
        }
        .padding(18)
        .background(ReelStyle.sceneSectionSurface, in: RoundedRectangle(cornerRadius: 18))
    }
}

private struct SceneImageReview: View {
    let store: DayCinemaStore
    let diaryID: UUID
    let sceneID: UUID
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                if let diary = store.diary(diaryID), let scene = diary.scenes.first(where: { $0.id == sceneID }),
                    let candidate = scene.candidate
                {
                    VStack(alignment: .leading, spacing: 24) {
                        ReelSectionHeading(
                            eyebrow: candidate.origin == .uploaded
                                ? "YOUR IMAGE, YOUR SCENE" : "SAME CHARACTER, NEW SCENE",
                            title: candidate.origin == .uploaded ? "이 이미지로 기록할까요?" : "같은 주인공인가요?")
                        if candidate.origin != .uploaded {
                            Text("얼굴과 머리, 안경과 의상을 살펴봐 주세요. 장면의 행동과 분위기도 확인해 주세요.")
                                .foregroundStyle(.secondary)
                        }
                        VStack(spacing: 12) {
                            if candidate.origin != .uploaded {
                                ForEach(diary.characters(for: scene)) { character in
                                    ReelImage(url: store.imageURL(character.imageFile))
                                        .frame(height: 180)
                                        .clipShape(RoundedRectangle(cornerRadius: 20))
                                    Text(character.displayName)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Text("이 장면의 기준 캐릭터들")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            ReelImage(url: store.imageURL(candidate.filename))
                                .frame(height: 300)
                                .clipShape(RoundedRectangle(cornerRadius: 24))
                            Text(candidate.origin == .uploaded ? "직접 선택한 장면" : "새로 만든 장면")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        if candidate.origin == .uploaded
                            || (try? diary.generationInput(for: scene)).map({ candidate.input.matches($0) }) == true
                        {
                            Button("이 장면 사용", systemImage: "checkmark") {
                                store.perform {
                                    try store.confirmSceneImage(diaryID: diaryID, sceneID: sceneID)
                                    dismiss()
                                }
                            }
                            .buttonStyle(ReelButtonStyle())
                        } else {
                            Text("생성한 뒤 장면 설명이 바뀌었어요. 편집 화면에서 다시 만들어 주세요.")
                                .foregroundStyle(ReelStyle.amber)
                        }
                        Button("이번 이미지 사용 안 함") {
                            store.perform {
                                try store.editScene(diaryID: diaryID, sceneID: sceneID) { $0.candidate = nil }
                                dismiss()
                            }
                        }
                        .buttonStyle(ReelButtonStyle(secondary: true))
                    }
                    .padding(24)
                    .frame(maxWidth: 650)
                }
            }
            .frame(maxWidth: .infinity)
            .background(ReelStyle.paper)
            .navigationTitle("이미지 확인")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("닫기") { dismiss() } } }
            .safeAreaInset(edge: .top) { ReelErrorBanner(store: store) }
        }
    }
}
