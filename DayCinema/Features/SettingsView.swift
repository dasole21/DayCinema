import SwiftUI

struct SettingsView: View {
    let store: DayCinemaStore
    @Environment(\.dismiss) private var dismiss
    @State private var characterSetup = false
    @State private var editingCharacter: CharacterSnapshot?
    var body: some View {
        NavigationStack {
            List {
                Section("나의 주인공") {
                    ForEach(store.library.characters) { character in
                        HStack {
                            Button {
                                store.perform {
                                    try store.beginCharacterEditing(character.id)
                                    editingCharacter = character
                                }
                            } label: {
                                CharacterChoiceRow(
                                    character: character, directory: store.imagesDirectory,
                                    selected: store.library.character?.id == character.id)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("edit-character-\(character.id)")
                            Menu {
                                Button("새 일기의 기본 주인공으로 설정", systemImage: "checkmark.circle") {
                                    store.perform { try store.setDefaultCharacter(character.id) }
                                }
                            } label: {
                                Image(systemName: "ellipsis")
                                    .frame(width: 44, height: 44)
                            }
                            .accessibilityLabel("주인공 더보기")
                        }
                    }
                    Button(store.library.characterDraft == nil ? "새 캐릭터 만들기" : "캐릭터 만들기 이어서 하기") {
                        store.perform {
                            try store.beginCharacterSetup()
                            characterSetup = true
                        }
                    }
                    Text("캐릭터를 누르면 편집할 수 있어요. 더보기 메뉴에서 새 일기의 기본 주인공을 설정할 수 있어요.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("이 기기의 기록") {
                    LabeledContent("보관한 일기") {
                        Text(store.diaryIndex.count, format: .number.locale(AppLanguage.locale))
                    }
                    LabeledContent("기록한 날") {
                        Text(store.diaryIndex.recordedDayCount, format: .number.locale(AppLanguage.locale))
                    }
                    LabeledContent(
                        "녹음 저장 공간",
                        value: ByteCountFormatter.string(fromByteCount: store.narrationStorageBytes, countStyle: .file))
                    LabeledContent(
                        "이미지 저장 공간",
                        value: ByteCountFormatter.string(fromByteCount: store.storageBytes, countStyle: .file))
                    Text("일기와 이미지는 이 기기에 저장돼요. 기기 간 동기화는 제공하지 않으며, 앱 삭제 후 복구 여부는 기기의 백업 설정에 따라 달라질 수 있어요.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("DayCinema") {
                    NavigationLink("권리 및 이용 안내") { ContentRightsGuide() }
                        .accessibilityIdentifier("settings-content-rights")
                    Text("오늘을 한 편으로.")
                        .font(.system(.title3, design: .serif))
                    Text("장면 이미지는 OS 이미지 생성 기능으로 만들어요. 생성 가능 여부와 처리 방식은 기기·언어·지역과 시스템 설정에 따라 달라질 수 있어요.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                #if DEBUG
                Section("개발 도구") {
                    NavigationLink("이미지 일관성 실험") { GenerationLabView() }
                }
                #endif
            }
            .scrollContentBackground(.hidden)
            .background(ReelStyle.paper)
            .listRowBackground(Color.white)
            .tint(ReelStyle.accent)
            .navigationTitle("설정")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("완료") { dismiss() } } }
            .sheet(isPresented: $characterSetup) { CharacterSetupView(store: store) }
            .sheet(item: $editingCharacter) { character in
                CharacterSetupView(store: store, editingCharacterID: character.id)
            }
            .safeAreaInset(edge: .top) { ReelErrorBanner(store: store) }
        }
    }
}
