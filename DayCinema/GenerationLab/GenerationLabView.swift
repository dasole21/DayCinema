#if DEBUG
import SwiftUI
import ImagePlayground
import PhotosUI
import ImageIO
import UniformTypeIdentifiers

struct GenerationLabView: View {
    @Environment(\.supportsImagePlayground) private var supportsImagePlayground
    @State private var store = ExperimentStore.applicationStore()
    @State private var request: GenerationRequest?
    @State private var sourceImage: Image?
    @State private var showingPlayground = false
    @State private var importing = false
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var loadingPhoto = false
    @State private var editingProfile = false
    @State private var confirmingReset = false
    @State private var errorMessage: String?
    @State private var exporting = false
    @State private var report = ExperimentReportDocument()

    private var options: ImagePlaygroundOptions {
        var options = ImagePlaygroundOptions()
        // 실험에서는 사진 라이브러리의 다른 인물 선택을 막고 입력한 기준만 사용한다.
        options.personalization = .disabled
        return options
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 24) {
                    Text("이미지 일관성 실험")
                        .font(
                            .largeTitle
                                .bold())
                    Text("캐릭터 1명과 서로 다른 5개 장면을 생성하고 비교합니다. 자동 테스트는 입력·저장 규칙을 검증하며, 아래 외형 판정은 사람이 기록합니다.")
                        .foregroundStyle(.secondary)
                    if !supportsImagePlayground {
                        Label(
                            "현재 환경에서는 OS 이미지 생성 기능을 사용할 수 없습니다. 지원 기기·언어·지역과 Apple Intelligence 설정을 확인해 주세요.",
                            systemImage: "exclamationmark.triangle")
                    }
                    characterSection
                    Text("2. 장면 생성 및 비교")
                        .font(
                            .title2
                                .bold())
                    Text("모든 장면은 최초 확정 캐릭터를 참고합니다. Image Playground에서는 참고 이미지와 같은 얼굴·체형이 보장되지 않습니다.")
                        .foregroundStyle(.secondary)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .top, spacing: 16) {
                            ForEach(store.experiment.scenes) { scene in
                                NavigationLink {
                                    SceneComparisonView(
                                        store: store, sceneID: scene.id, generate: { begin(sceneID: scene.id) })
                                } label: {
                                    VStack(alignment: .leading, spacing: 10) {
                                        EvidenceImage(url: scene.imageFile.map(store.imageURL))
                                            .frame(width: 220, height: 180)
                                        Text(scene.scenario.title)
                                            .font(.headline)
                                        Text(scene.imageFile == nil ? "미생성 · 눌러서 생성" : "눌러서 비교·판정")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    .padding()
                                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 16))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    Button("결과와 이미지를 JSON으로 내보내기", systemImage: "square.and.arrow.up") {
                        do {
                            report = ExperimentReportDocument(data: try store.reportData())
                            exporting = true
                        } catch { errorMessage = error.localizedDescription }
                    }
                    Text(
                        "생성 설명·원본 참고 이미지·기준 캐릭터·장면 이미지·수동 판정을 함께 저장합니다. 이 실험은 자체 서버로 업로드하지 않으며, OS 생성 서비스의 처리 방식은 별도입니다."
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                .padding(24)
            }
            .navigationTitle("이미지 일관성 실험")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .principal) {
                    DayCinemaWordmark(height: 22)
                        .accessibilityIdentifier("lab-brand-logo")
                }
                .sharedBackgroundVisibility(.hidden)
                ToolbarItem(placement: .primaryAction) {
                    Button("새 실험", systemImage: "arrow.counterclockwise") { confirmingReset = true }
                        .disabled(!store.isLoaded || showingPlayground || loadingPhoto)
                }
            }
            .task {
                guard !store.isLoaded else { return }
                do { try store.load() } catch { errorMessage = error.localizedDescription }
            }
            .task(id: selectedPhoto) {
                guard let selectedPhoto else { return }
                let experimentID = store.experiment.id
                loadingPhoto = true
                defer { loadingPhoto = false }
                do {
                    guard let data = try await selectedPhoto.loadTransferable(type: Data.self) else {
                        throw ExperimentError.invalidImage
                    }
                    try Task.checkCancellation()
                    guard store.experiment.id == experimentID else { throw ExperimentError.staleRequest }
                    try store.importReference(data: data)
                } catch is CancellationError {} catch { errorMessage = error.localizedDescription }
            }
            .sheet(isPresented: $editingProfile) {
                ProfileEditor(profile: store.experiment.profile) { profile in
                    do {
                        try store.updateProfile(profile)
                        editingProfile = false
                    } catch { errorMessage = error.localizedDescription }
                }
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.image]) { result in
                if case .failure(let error) = result, (error as NSError).code == CocoaError.userCancelled.rawValue,
                    (error as NSError).domain == NSCocoaErrorDomain
                {
                    return
                }
                do {
                    let url = try result.get()
                    let scoped = url.startAccessingSecurityScopedResource()
                    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                    try store.importReference(from: url)
                } catch { errorMessage = error.localizedDescription }
            }
            .fileExporter(
                isPresented: $exporting, document: report, contentType: .json,
                defaultFilename: "DayCinema-consistency-\(store.experiment.id)"
            ) { result in
                if case .failure(let error) = result { errorMessage = error.localizedDescription }
            }
            .alert("새 실험을 시작할까요?", isPresented: $confirmingReset) {
                Button("취소", role: .cancel) {}
                Button("새 실험 시작", role: .destructive) {
                    do {
                        try store.newExperiment()
                        selectedPhoto = nil
                    } catch { errorMessage = error.localizedDescription }
                }
            } message: {
                Text("현재 결과는 화면에서 초기화됩니다. 필요한 결과는 먼저 내보내 주세요.")
            }
            .alert(
                "작업을 완료하지 못했어요",
                isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
            ) {
                Button("확인") { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
            .imagePlaygroundSheet(
                isPresented: $showingPlayground,
                concepts: request?.concepts.map { .text($0) } ?? [],
                sourceImage: sourceImage,
                onCompletion: { url in
                    guard let request else { return }
                    do { try store.accept(request, from: url) } catch { errorMessage = error.localizedDescription }
                    self.request = nil
                    sourceImage = nil
                    showingPlayground = false
                },
                onCancellation: {
                    request = nil
                    sourceImage = nil
                    showingPlayground = false
                }
            )
            .imagePlaygroundGenerationStyle(.illustration, in: [.illustration])
            .imagePlaygroundOptions(options)
        }
    }

    private var characterSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("1. 기준 캐릭터")
                .font(
                    .title2
                        .bold())
            Text(store.experiment.profile.description)
            HStack(alignment: .top, spacing: 16) {
                VStack {
                    EvidenceImage(url: store.experiment.importedReferenceFile.map(store.imageURL))
                        .frame(maxWidth: 220)
                        .frame(height: 180)
                    Text("선택한 참고 이미지")
                        .font(.caption)
                }
                VStack {
                    EvidenceImage(url: store.experiment.characterImageFile.map(store.imageURL))
                        .frame(maxWidth: 220)
                        .frame(height: 180)
                    Text("확정한 기준 캐릭터")
                        .font(.caption)
                }
            }
            if store.experiment.characterImageFile == nil {
                Button("외형 정보 수정") { editingProfile = true }
                    .disabled(!store.isLoaded)
                PhotosPicker(selection: $selectedPhoto, matching: .images) {
                    Label("사진에서 참고 이미지 선택", systemImage: "photo.on.rectangle")
                }
                .disabled(!store.isLoaded || loadingPhoto)
                Button("파일에서 참고 이미지 선택", systemImage: "folder") { importing = true }
                    .disabled(!store.isLoaded || loadingPhoto)
                if loadingPhoto { ProgressView("참고 이미지를 불러오는 중") }
                if store.experiment.importedReferenceFile != nil {
                    Button("참고 이미지 제거") {
                        do {
                            try store.removeImportedReference()
                            selectedPhoto = nil
                        } catch { errorMessage = error.localizedDescription }
                    }
                }
                if supportsImagePlayground {
                    Button("기준 캐릭터 생성", systemImage: "sparkles") { begin() }
                        .buttonStyle(.borderedProminent)
                        .disabled(!store.isLoaded || loadingPhoto)
                }
            } else {
                Text("외형과 기준 이미지를 고정했습니다. 바꾸려면 결과를 내보낸 후 새 실험을 시작하세요.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func begin(sceneID: String? = nil) {
        guard supportsImagePlayground, store.isLoaded else { return }
        do {
            let next = try store.experiment.request(sceneID: sceneID)
            if let file = next.sourceImageFile {
                guard let image = EvidenceImage.load(store.imageURL(file)) else { throw ExperimentError.invalidImage }
                sourceImage = image
            } else {
                sourceImage = nil
            }
            request = next
            showingPlayground = true
        } catch { errorMessage = error.localizedDescription }
    }
}

private struct SceneComparisonView: View {
    let store: ExperimentStore
    let sceneID: String
    let generate: () -> Void
    @Environment(\.supportsImagePlayground) private var supportsImagePlayground
    @State private var errorMessage: String?

    private var result: SceneResult? { store.experiment.scenes.first { $0.id == sceneID } }

    var body: some View {
        ScrollView(showsIndicators: false) {
            if let result {
                VStack(alignment: .leading, spacing: 18) {
                    Text(result.scenario.background)
                    Text("\(result.scenario.action) · \(result.scenario.mood) · \(result.scenario.framing)")
                        .foregroundStyle(.secondary)
                    ViewThatFits(in: .horizontal) {
                        HStack { comparisons(result, width: 260) }
                        VStack { comparisons(result, width: 280) }
                    }
                    if supportsImagePlayground {
                        Button(result.imageFile == nil ? "이 장면 생성" : "다시 생성", systemImage: "sparkles", action: generate)
                            .buttonStyle(.borderedProminent)
                            .disabled(store.experiment.characterImageFile == nil)
                        if store.experiment.characterImageFile == nil { Text("먼저 기준 캐릭터를 생성해 주세요.") }
                    }
                    if result.imageFile != nil {
                        Text("기준 캐릭터와 직접 비교해 판정하세요.")
                            .font(.headline)
                        Text("안 보이거나 판단하기 어려우면 미확인으로 남겨 주세요. 이미지 유사도를 동일 인물의 확률로 표시하지 않습니다.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        reviewPicker("얼굴·안경", keyPath: \.face, review: result.review)
                        reviewPicker("머리·색상", keyPath: \.hair, review: result.review)
                        reviewPicker("의상", keyPath: \.outfit, review: result.review)
                        reviewPicker("체형·비율", keyPath: \.build, review: result.review)
                        reviewPicker("장면 반영", keyPath: \.scene, review: result.review)
                        TextField(
                            "판정 근거와 차이점",
                            text: Binding(
                                get: { result.review.notes },
                                set: { value in
                                    var review = result.review
                                    review.notes = value
                                    save(review)
                                }
                            ), axis: .vertical
                        )
                        .textFieldStyle(.roundedBorder)
                        Text(result.review.passed.map { $0 ? "수동 판정: 전체 항목 일치" : "수동 판정: 불일치 항목 있음" } ?? "수동 판정: 미완료")
                            .font(.headline)
                    }
                }
                .padding(24)
            }
        }
        .navigationTitle(result?.scenario.title ?? "장면 비교")
        .alert(
            "판정을 저장하지 못했어요", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
        ) {
            Button("확인") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    @ViewBuilder private func comparisons(_ result: SceneResult, width: CGFloat) -> some View {
        VStack {
            EvidenceImage(url: store.experiment.characterImageFile.map(store.imageURL))
                .frame(width: width, height: 280)
            Text("기준 캐릭터")
                .font(.caption)
        }
        VStack {
            EvidenceImage(url: result.imageFile.map(store.imageURL))
                .frame(width: width, height: 280)
            Text("장면 결과")
                .font(.caption)
        }
    }

    private func reviewPicker(
        _ title: LocalizedStringKey, keyPath: WritableKeyPath<VisualReview, Bool?>, review: VisualReview
    ) -> some View {
        VStack(alignment: .leading) {
            Text(title)
                .font(.subheadline)
            Picker(
                title,
                selection: Binding(
                    get: { review[keyPath: keyPath] },
                    set: { value in
                        var updated = review
                        updated[keyPath: keyPath] = value
                        save(updated)
                    }
                )
            ) {
                Text("미확인")
                    .tag(nil as Bool?)
                Text("일치")
                    .tag(true as Bool?)
                Text("불일치")
                    .tag(false as Bool?)
            }
            .pickerStyle(.segmented)
            .accessibilityLabel(Text(title))
        }
    }

    private func save(_ review: VisualReview) {
        do { try store.updateReview(sceneID: sceneID, review: review) } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct ProfileEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var profile: CharacterProfile
    let save: (CharacterProfile) -> Void

    init(profile: CharacterProfile, save: @escaping (CharacterProfile) -> Void) {
        _profile = State(initialValue: profile)
        self.save = save
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("이름", text: $profile.name)
                TextField("성별 표현", text: $profile.gender)
                TextField("연령대", text: $profile.age)
                TextField("키", text: $profile.height)
                TextField("체형", text: $profile.build)
                TextField("피부", text: $profile.skin)
                TextField("얼굴·눈·인상", text: $profile.face)
                TextField("머리", text: $profile.hair)
                TextField("특징·안경", text: $profile.accessories)
                TextField("기본 의상", text: $profile.outfit)
            }
            .scrollIndicators(.hidden)
            .navigationTitle("캐릭터 외형")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("취소") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("적용") { save(profile) } }
            }
        }
        .frame(minWidth: 300, minHeight: 420)
    }
}

private struct EvidenceImage: View {
    let url: URL?

    static func load(_ url: URL) -> Image? { LocalImageFiles.image(at: url) }

    var body: some View {
        Group {
            if let url, let image = Self.load(url) {
                image
                    .resizable()
                    .scaledToFit()
            } else {
                ContentUnavailableView("이미지 없음", systemImage: "photo", description: Text("이미지를 생성하거나 선택해 주세요."))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
    }
}

private struct ExperimentReportDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data = Data()
    init(data: Data = Data()) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
#endif
