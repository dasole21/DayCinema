import SwiftUI

struct DiaryEditorView: View {
    let store: DayCinemaStore
    let diaryID: UUID
    var isNew = false
    @Environment(\.dismiss) private var dismiss
    @State private var selection: DiaryRoute?
    @State private var theater: TheaterRoute?
    @State private var confirmingExit = false
    @State private var reordering = false
    @State private var deletingScene: DiaryRoute?
    @State private var selectingCharacter = false
    @State private var reviewingCompletion = false
    @State private var completionConfirmed = false
    @State private var sceneAfterReview: UUID?

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                if let diary = store.diary(diaryID) {
                    VStack(alignment: .leading, spacing: 26) {
                        DiaryDateField(store: store, diaryID: diaryID)
                        SceneCarousel(
                            store: store, diary: diary, select: { selection = DiaryRoute(id: $0) },
                            chooseCharacter: { selectingCharacter = true }, reorder: { reordering = true }, delete: { deletingScene = DiaryRoute(id: $0) })
                        Button("장면 추가", systemImage: "plus") {
                            store.perform { selection = DiaryRoute(id: try store.addScene(to: diaryID)) }
                        }
                        .buttonStyle(ReelButtonStyle(secondary: true))
                        .disabled(diary.scenes.count >= 8)
                        DiaryMetadataFields(store: store, diaryID: diaryID)
                        Text(isNew ? "기록 완료를 선택하면 기록을 보관해요." : "작성한 내용은 자동으로 저장돼요.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        if !diary.readyScenes.isEmpty {
                            if diary.readyScenes.count < diary.scenes.count {
                                Text("이미지가 준비된 \(diary.readyScenes.count)개 장면으로 미리 볼 수 있어요.")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                            Button("상영 미리보기", systemImage: "play") { theater = TheaterRoute(diary: diary) }
                                .buttonStyle(ReelButtonStyle(secondary: true))
                        }
                        Button("기록 완료", systemImage: "checkmark") {
                            reviewingCompletion = true
                        }
                        .buttonStyle(ReelButtonStyle())
                        .disabled(!diary.hasEntryContent)
                        .accessibilityIdentifier("review-diary")
                        if !diary.hasEntryContent {
                            Text("내용을 적거나 이미지·녹음을 추가하면 기록을 완료할 수 있어요.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .accessibilityIdentifier("diary-completion-help")
                        }
                    }
                    .padding(24)
                    .frame(maxWidth: 760)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .accessibilityIdentifier("diary-editor-scroll")
            .frame(maxWidth: .infinity)
            .background(ReelStyle.paper)
            .navigationTitle("하루 기록")
#if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
#endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("닫기") { confirmingExit = true } }
            }
            .safeAreaInset(edge: .top) { ReelErrorBanner(store: store) }
            .confirmInteractiveExit { confirmingExit = true }
            .alert("작성을 그만하고 나갈까요?", isPresented: $confirmingExit) {
                Button("계속 작성", role: .cancel) {}
                if isNew {
                    Button("저장하지 않고 나가기", role: .destructive) {
                        do {
                            try store.discardNewDiary(diaryID)
                            dismiss()
                        } catch {
                            store.errorMessage = error.localizedDescription
                        }
                    }
                } else {
                    Button("나가기") { dismiss() }
                }
            } message: {
                Text(isNew ? "나가면 작성한 내용이 저장되지 않아요." : "작성한 내용은 초안으로 저장돼요. 나중에 이어서 작성할 수 있어요.")
            }
            .alert(
                "이 장면을 삭제할까요?",
                isPresented: Binding(get: { deletingScene != nil }, set: { if !$0 { deletingScene = nil } })
            ) {
                Button("취소", role: .cancel) { deletingScene = nil }
                Button("삭제", role: .destructive) {
                    if let deletingScene {
                        store.perform { try store.deleteScene(diaryID: diaryID, sceneID: deletingScene.id) }
                    }
                    deletingScene = nil
                }
            } message: {
                Text("장면의 내용과 이미지를 삭제합니다.")
            }
            .sheet(item: $selection) { route in SceneEditorView(store: store, diaryID: diaryID, sceneID: route.id) }
            .sheet(isPresented: $reordering) { SceneOrderView(store: store, diaryID: diaryID) }
            .sheet(isPresented: $selectingCharacter) {
                CharacterSelectionView(store: store, selected: store.diary(diaryID)?.character) { id in
                    guard let id else { return }
                    try store.selectCharacter(id, diaryID: diaryID)
                }
            }
            .sheet(
                isPresented: $reviewingCompletion,
                onDismiss: {
                    if completionConfirmed {
                        dismiss()
                    } else if let id = sceneAfterReview {
                        sceneAfterReview = nil
                        selection = DiaryRoute(id: id)
                    }
                }
            ) {
                DiaryCompletionReview(
                    store: store, diaryID: diaryID, editScene: { sceneAfterReview = $0 },
                    complete: {
                        try store.editDiary(diaryID) { $0.isPublished = true }
                        if isNew {
                            try store.saveNewDiary(diaryID)
                        }
                        completionConfirmed = true
                    })
            }
            .reelTheater(item: $theater) { TheaterView(diary: $0.diary, directory: store.imagesDirectory) }
        }
    }
}

private struct SceneCarousel: View {
    let store: DayCinemaStore
    let diary: DiaryRecord
    let select: (UUID) -> Void
    let chooseCharacter: () -> Void
    let reorder: () -> Void
    let delete: (UUID) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("오늘의 장면")
                    .font(.headline)
                Text("\(diary.scenes.count)/8")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("순서", systemImage: "arrow.up.arrow.down", action: reorder)
                    .font(.subheadline)
            }
            HStack {
                Button(action: chooseCharacter) {
                    HStack(spacing: 6) {
                        Label(
                            diary.character?.displayName ?? String(localized: "기본 주인공 선택"),
                            systemImage: "person.crop.circle")
                        .lineLimit(1)
                        Image(systemName: "chevron.down")
                            .font(.caption2)
                    }
                    .font(.subheadline)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 44)
                    .background(ReelStyle.soft, in: Capsule())
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("기본 주인공 선택")
                .accessibilityValue(diary.character?.displayName ?? String(localized: "선택 안 됨"))
                .accessibilityIdentifier("diary-character")
                Spacer(minLength: 0)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(diary.scenes) { scene in
                        let index = diary.scenes.firstIndex(where: { $0.id == scene.id }) ?? 0
                        Button {
                            select(scene.id)
                        } label: {
                            SceneThumbnail(
                                scene: scene, number: index + 1, needsUpdate: diary.needsImageUpdate(scene),
                                directory: store.imagesDirectory)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("scene-card-\(index)")
                        .accessibilityValue(scene.id.uuidString)
                        .overlay(alignment: .topTrailing) {
                            SceneCardMenu(
                                store: store, diaryID: diary.id, sceneID: scene.id,
                                count: diary.scenes.count, select: select, delete: delete
                            )
                            .padding(18)
                        }
                    }
                    .sceneReorderable()
                }
                .modifier(SceneReorderContainer(store: store, diaryID: diary.id))
                .padding(.vertical, 4)
            }
            .scrollIndicators(.hidden)
            .accessibilityIdentifier("scene-carousel")
            Text("카드를 길게 눌러 좌우로 옮기면 순서가 바뀌어요. 눌러서 수정할 수도 있어요.")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text("사진은 주인공을 선택하지 않아도 사용할 수 있어요.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

private struct SceneCardMenu: View {
    let store: DayCinemaStore
    let diaryID: UUID
    let sceneID: UUID
    let count: Int
    let select: (UUID) -> Void
    let delete: (UUID) -> Void

    var body: some View {
        Menu {
            Button("수정", systemImage: "pencil") { select(sceneID) }
            Button("복제", systemImage: "plus.square.on.square") {
                store.perform { select(try store.addScene(to: diaryID, duplicate: sceneID)) }
            }
            .disabled(count >= 8)
            Button("삭제", systemImage: "trash", role: .destructive) { delete(sceneID) }
                .disabled(count <= 1)
        } label: {
            Image(systemName: "ellipsis")
                .font(.headline)
                .frame(width: 44, height: 44)
                .background(.regularMaterial, in: Circle())
        }
        .accessibilityLabel("장면 더보기")
    }
}

private struct SceneThumbnail: View {
    let scene: DiaryScene
    let number: Int
    let needsUpdate: Bool
    let directory: URL
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ReelImage(url: (scene.candidate ?? scene.image).map { directory.appending(path: $0.filename) })
                .frame(width: 218, height: 155)
                .overlay(alignment: .bottom) {
                    CinemaFilmEdge()
                        .frame(height: 14)
                }
                .clipShape(RoundedRectangle(cornerRadius: 15))
            Text("\(number.formatted(.number.precision(.integerLength(2))))  \(scene.displayTitle)")
                .font(.headline)
                .foregroundStyle(ReelStyle.ink)
                .lineLimit(1)
            Text(scene.content.action.isEmpty ? String(localized: "기억하고 싶은 순간을 적어 보세요") : scene.content.action)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .frame(height: 32, alignment: .top)
            SceneStatusLabel(scene: scene, needsUpdate: needsUpdate)
        }
        .frame(width: 218, alignment: .leading)
        .padding(14)
        .background(ReelStyle.surface, in: RoundedRectangle(cornerRadius: 22))
    }
}

private struct DiaryDateField: View {
    let store: DayCinemaStore
    let diaryID: UUID

    var body: some View {
        DatePicker(
            "기록하는 날짜",
            selection: Binding(
                get: { store.diary(diaryID)?.calendarDay.date() ?? Date() },
                set: { date in
                    store.perform { try store.setDiaryDay(DiaryDay(date: date), diaryID: diaryID) }
                }),
            displayedComponents: .date
        )
        .datePickerStyle(.compact)
        .environment(\.calendar, DiaryDay.calendar)
        .font(.subheadline)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(ReelStyle.surface, in: RoundedRectangle(cornerRadius: 14))
        .accessibilityIdentifier("diary-date")
    }
}

private struct DiaryMetadataFields: View {
    let store: DayCinemaStore
    let diaryID: UUID
    private func binding<Value>(_ keyPath: WritableKeyPath<DiaryRecord, Value>, default fallback: Value) -> Binding<
        Value
    > {
        Binding(
            get: { store.diary(diaryID)?[keyPath: keyPath] ?? fallback },
            set: { value in
                store.perform { try store.editDiary(diaryID) { $0[keyPath: keyPath] = value } }
            })
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            ReelField(
                title: "하루의 이야기", placeholder: "오늘 있었던 일을 짧게 적어 주세요", text: binding(\.summary, default: ""),
                multiline: true, identifier: "diary-summary")
            Text("보관함의 일기 본문과 상영이 끝난 뒤 엔딩 화면에 표시돼요. 이미지 생성에는 사용되지 않아요.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("diary-summary-help")
            MoodSelector(selection: binding(\.mood, default: "평온"))
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("diary-mood")
            ReelField(
                title: "오늘의 제목 (선택)", placeholder: "이 하루에 이름을 붙여 주세요", text: binding(\.title, default: ""),
                identifier: "diary-title")
        }
    }
}

private struct MoodSelector: View {
    @Binding var selection: String
    private let moods = ["평온", "설렘", "행복", "뿌듯함", "지침", "아쉬움"]
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("오늘의 기분")
                .font(.subheadline.weight(.medium))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 9) {
                    ForEach(moods, id: \.self) { mood in
                        Button {
                            selection = mood
                        } label: {
                            Text(DiaryMood.title(mood))
                                .font(.subheadline)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 12)
                                .background(selection == mood ? ReelStyle.action : ReelStyle.surface, in: Capsule())
                                .foregroundStyle(selection == mood ? .white : ReelStyle.ink)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selection == mood ? .isSelected : [])
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }
}

private struct SceneOrderView: View {
    let store: DayCinemaStore
    let diaryID: UUID
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            List {
                if let diary = store.diary(diaryID) {
                    ForEach(diary.scenes.enumerated(), id: \.element.id) { index, scene in
                        HStack {
                            Text("\(index + 1). \(scene.displayTitle)")
                            Spacer()
                            Button("앞으로", systemImage: "arrow.up") {
                                store.perform {
                                    try store.reorderScenes(
                                        diaryID: diaryID, from: IndexSet(integer: index), to: index - 1)
                                }
                            }
                            .labelStyle(.iconOnly)
                            .buttonStyle(.borderless)
                            .disabled(index == 0)
                            Button("뒤로", systemImage: "arrow.down") {
                                store.perform {
                                    try store.reorderScenes(
                                        diaryID: diaryID, from: IndexSet(integer: index), to: index + 2)
                                }
                            }
                            .labelStyle(.iconOnly)
                            .buttonStyle(.borderless)
                            .disabled(index == diary.scenes.count - 1)
                        }
                    }
                    .onMove { from, to in
                        store.perform { try store.reorderScenes(diaryID: diaryID, from: from, to: to) }
                    }
                }
            }
#if !os(macOS)
            .environment(\.editMode, .constant(.active))
#endif
            .scrollIndicators(.hidden)
            .navigationTitle("장면 순서")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("완료") { dismiss() } } }
            .safeAreaInset(edge: .top) { ReelErrorBanner(store: store) }
        }
    }
}
