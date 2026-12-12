import SwiftUI

struct CharacterSelectionView: View {
    let store: DayCinemaStore
    let selected: CharacterSnapshot?
    var inherited: CharacterSnapshot?
    var allowsInheritance = false
    let select: (UUID?) throws -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var creating = false

    var body: some View {
        NavigationStack {
            List {
                if allowsInheritance {
                    Button {
                        store.perform {
                            try select(nil)
                            dismiss()
                        }
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 5) {
                                Text("일기의 기본 주인공 사용")
                                    .font(.headline)
                                Text(inherited?.displayName ?? String(localized: "아직 선택하지 않았어요"))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if selected == nil { Image(systemName: "checkmark.circle.fill") }
                        }
                        .padding(.vertical, 8)
                    }
                    .buttonStyle(.plain)
                }
                Section("저장한 캐릭터") {
                    ForEach(store.library.characters) { character in
                        Button {
                            store.perform {
                                try select(character.id)
                                dismiss()
                            }
                        } label: {
                            CharacterChoiceRow(
                                character: character, directory: store.imagesDirectory,
                                selected: selected?.id == character.id)
                        }
                        .buttonStyle(.plain)
                    }
                    if store.library.characters.isEmpty {
                        Text("캐릭터를 먼저 만들어 주세요.")
                            .foregroundStyle(.secondary)
                    }
                    Button("새 캐릭터 만들기", systemImage: "person.badge.plus") {
                        store.perform {
                            try store.beginCharacterSetup()
                            creating = true
                        }
                    }
                }
            }
            .scrollIndicators(.hidden)
            .navigationTitle("주인공 선택")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("닫기") { dismiss() } } }
            .safeAreaInset(edge: .top) { ReelErrorBanner(store: store) }
            .sheet(isPresented: $creating) { CharacterSetupView(store: store).appToast() }
        }
    }
}

struct CharacterChoiceRow: View {
    let character: CharacterSnapshot
    let directory: URL
    let selected: Bool
    var body: some View {
        HStack(spacing: 14) {
            ReelImage(url: directory.appending(path: character.imageFile))
                .frame(width: 60, height: 76)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 5) {
                Text(character.displayName)
                    .font(.headline)
                Text(character.profile.hair)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if selected {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(ReelStyle.accent)
            }
        }
        .padding(.vertical, 6)
    }
}

extension CharacterSnapshot {
    var displayName: String { profile.name.isEmpty ? String(localized: "이름 없는 주인공") : profile.name }
}

struct SceneCastSelectionView: View {
    let store: DayCinemaStore
    let diaryID: UUID
    let select: (Bool, [UUID]) throws -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var selection: SceneCastSelection
    @State private var creating = false
    @State private var choosingDefault = false

    init(
        store: DayCinemaStore, diaryID: UUID, selected: [CharacterSnapshot]?, inherited: CharacterSnapshot?,
        binding: SceneCastBinding? = nil, select: @escaping (Bool, [UUID]) throws -> Void
    ) {
        self.store = store
        self.diaryID = diaryID
        self.select = select
        _selection = State(initialValue: SceneCastSelection(selected: selected, inherited: inherited, binding: binding))
    }

    private var available: [CharacterSnapshot] { selection.availableCharacters(in: store.library.characters) }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        selection.toggleDefault()
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 5) {
                                Text("일기의 기본 주인공 사용")
                                    .font(.headline)
                                Text(selection.inherited?.displayName ?? String(localized: "아직 선택하지 않았어요"))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: selection.includesDefault ? "checkmark.circle.fill" : "circle")
                        }
                        .padding(.vertical, 8)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("cast-inherit")
                    .accessibilityAddTraits(selection.includesDefault ? .isSelected : [])
                    .disabled(selection.inherited == nil)
                    Button("기본 주인공 선택", systemImage: "person.crop.circle") {
                        choosingDefault = true
                    }
                    .accessibilityIdentifier("cast-choose-default")
                }
                Section {
                    ForEach(available) { character in
                        Button {
                            selection.toggle(character)
                        } label: {
                            CharacterChoiceRow(
                                character: character, directory: store.imagesDirectory,
                                selected: selection.isSelected(character))
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("cast-character-\(character.id)")
                        .accessibilityAddTraits(selection.isSelected(character) ? .isSelected : [])
                    }
                    Button("새 캐릭터 만들기", systemImage: "person.badge.plus") {
                        store.perform {
                            try store.beginCharacterSetup()
                            creating = true
                        }
                    }
                } header: {
                    Text("추가 등장인물 · \(selection.additionalCharacters.count)명 선택")
                } footer: {
                    Text(
                        "기본 주인공 체크는 일기의 주인공 변경을 계속 따라가요. 추가 인물은 별도로 유지돼요. 선택한 인물들의 외형과 기준 이미지를 함께 참고해요. 생성 결과에서 각 인물이 잘 표현됐는지 확인해 주세요."
                    )
                }
            }
            .scrollIndicators(.hidden)
            .navigationTitle("장면의 주인공들")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("취소") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("적용") {
                        store.perform {
                            try select(selection.includesDefault, selection.additionalCharacters.map(\.id))
                            dismiss()
                        }
                    }
                    .disabled(!selection.canApply)
                    .accessibilityIdentifier("cast-apply")
                }
            }
            .safeAreaInset(edge: .top) { ReelErrorBanner(store: store) }
            .sheet(isPresented: $creating) { CharacterSetupView(store: store).appToast() }
            .sheet(isPresented: $choosingDefault) {
                CharacterSelectionView(store: store, selected: selection.inherited) { id in
                    guard let id else { return }
                    try store.selectCharacter(id, diaryID: diaryID)
                    if let character = store.diary(diaryID)?.character {
                        selection.updateDefault(character)
                    }
                }
                .appToast()
            }
        }
    }
}
