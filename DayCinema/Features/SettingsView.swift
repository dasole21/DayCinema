import SwiftUI

struct SettingsView: View {
    let store: DayCinemaStore
    @Environment(\.dismiss) private var dismiss
    @State private var characterSetup = false
    @State private var editingCharacter: CharacterSnapshot?
    @AppStorage(TheaterCaptionSize.storageKey) private var captionSize = TheaterCaptionSize.medium.rawValue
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
                                    selected: false)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("edit-character-\(character.id)")
                            Button {
                                store.perform { try store.setDefaultCharacter(character.id) }
                            } label: {
                                Image(systemName: store.library.character?.id == character.id ? "checkmark.circle.fill" : "circle")
                                    .font(.title3)
                                    .foregroundStyle(store.library.character?.id == character.id ? ReelStyle.accent : ReelStyle.ink)
                                    .frame(width: 44, height: 44)
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("새 일기의 기본 주인공으로 설정")
                            .accessibilityValue(store.library.character?.id == character.id ? Text("선택됨") : Text("선택 안 됨"))
                            .accessibilityIdentifier("default-character-\(character.id)")
                        }
                    }
                    Button(store.library.characterDraft == nil ? "새 캐릭터 만들기" : "캐릭터 만들기 이어서 하기") {
                        store.perform {
                            try store.beginCharacterSetup()
                            characterSetup = true
                        }
                    }
                    Text("캐릭터를 누르면 편집할 수 있어요. 체크박스로 새 일기의 기본 주인공을 선택해 주세요.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("상영 설정") {
                    Picker("자막 크기", selection: $captionSize) {
                        Text("작게").tag(TheaterCaptionSize.small.rawValue)
                        Text("보통").tag(TheaterCaptionSize.medium.rawValue)
                        Text("크게").tag(TheaterCaptionSize.large.rawValue)
                    }
                    .accessibilityIdentifier("settings-caption-size")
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
                Section {
                    NavigationLink("권리 및 이용 안내") { ContentRightsGuide() }
                        .accessibilityIdentifier("settings-content-rights")
                    Link("개인정보 처리방침", destination: URL(string: "https://app.notion.com/p/DayCinema-4311de27cfae80c091b0ca5800b1d427")!)
                        .accessibilityIdentifier("settings-privacy-policy")
                    Text("오늘을 한 편으로.")
                        .font(.system(.title3, design: .serif))
                    Text("장면 이미지는 OS 이미지 생성 기능으로 만들어요. 생성 가능 여부와 처리 방식은 기기·언어·지역과 시스템 설정에 따라 달라질 수 있어요.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } header: {
                    DayCinemaWordmark(height: 20)
                        .textCase(nil)
                        .padding(.vertical, 4)
                        .accessibilityIdentifier("settings-brand-logo")
                }
                #if DEBUG
                Section("개발 도구") {
                    NavigationLink("이미지 일관성 실험") { GenerationLabView() }
                }
                #endif
            }
            .scrollContentBackground(.hidden)
            .background(ReelStyle.paper)
            .listRowBackground(ReelStyle.surface)
            .tint(ReelStyle.accent)
            .scrollIndicators(.hidden)
            .navigationTitle("설정")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("완료") { dismiss() } } }
            .sheet(isPresented: $characterSetup) { CharacterSetupView(store: store).appToast() }
            .sheet(item: $editingCharacter) { character in
                CharacterSetupView(store: store, editingCharacterID: character.id).appToast()
            }
            .safeAreaInset(edge: .top) { ReelErrorBanner(store: store) }
        }
    }
}
