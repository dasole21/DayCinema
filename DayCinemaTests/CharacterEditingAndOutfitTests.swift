import Foundation
import Testing
@testable import DayCinema

@Suite("저장 캐릭터 편집과 장면 의상")
@MainActor
struct CharacterEditingAndOutfitTests {
    @Test("편집은 같은 ID를 갱신하고 기본값·새 초안·기존 일기의 스냅샷을 보존")
    func updatesSavedCharacterWithoutChangingHistory() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = DayCinemaStore(directory: fixture.root.appending(path: "edit"))
        try store.load()
        let first = try makeCharacter("First", store: store, fixture: fixture)
        let second = try makeCharacter("Second", store: store, fixture: fixture)
        try store.setDefaultCharacter(first.id)
        let diaryID = try store.createDiary()
        let sceneID = try #require(store.diary(diaryID)?.scenes.first?.id)
        try store.selectSceneCharacters([second.id], diaryID: diaryID, sceneID: sceneID)
        let originalDiary = try #require(store.diary(diaryID))
        try store.beginCharacterSetup()
        try store.editCharacter { $0.profile.name = "Unfinished new character" }
        let unfinished = store.library.characterDraft
        try store.beginCharacterEditing(second.id)
        try store.editCharacter(characterID: second.id) { $0.profile.name = "Updated" }
        #expect(store.library.characters.first { $0.id == second.id } == second)
        try store.confirmCharacter(characterID: second.id)
        let updated = try #require(store.library.characters.first { $0.id == second.id })
        #expect(updated.profile.name == "Updated")
        #expect(updated.imageFile == second.imageFile)
        #expect(store.library.characters.count == 2)
        #expect(store.library.character == first)
        #expect(store.library.characterDraft == unfinished)
        #expect(store.diary(diaryID) == originalDiary)
        let restored = DayCinemaStore(directory: store.directory)
        try restored.load()
        try loadAllBodiesForTesting(restored)
        #expect(restored.library.characters.contains(updated))
        #expect(restored.diary(diaryID) == originalDiary)
        #expect(restored.library.characterDraft == unfinished)
    }

    @Test("여러 인물의 편집 초안 복원·이미지 교체와 읽지 않은 월의 과거 이미지 보존")
    func preservesEditDraftsAndUnloadedMedia() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let writer = DayCinemaStore(directory: fixture.root.appending(path: "media"))
        try writer.load()
        let first = try makeCharacter("First", store: writer, fixture: fixture)
        let second = try makeCharacter("Second", store: writer, fixture: fixture)
        try writer.setDefaultCharacter(first.id)
        let diaryID = try writer.createDiary(on: DiaryDay(year: 2024, month: 1, day: 2))
        try writer.beginCharacterEditing(first.id)
        try writer.editCharacter(characterID: first.id) { $0.profile.name = "First edited" }
        try writer.beginCharacterEditing(second.id)
        try writer.editCharacter(characterID: second.id) { $0.profile.name = "Second edited" }
        let store = DayCinemaStore(directory: writer.directory)
        try store.load()
        #expect(store.library.diaries.isEmpty)
        #expect(store.characterDraft(for: first.id)?.profile.name == "First edited")
        #expect(store.characterDraft(for: second.id)?.profile.name == "Second edited")
        let draftID = try #require(store.characterDraft(for: first.id)?.id)
        try store.stageUploadedCharacterImage(Data(contentsOf: fixture.image), draftID: draftID, characterID: first.id)
        let filename = try #require(store.characterDraft(for: first.id)?.candidate?.filename)
        try store.confirmCharacter(characterID: first.id)
        #expect(store.library.character?.id == first.id)
        #expect(store.library.character?.imageFile == filename)
        #expect(store.characterDraft(for: first.id) == nil)
        #expect(store.characterDraft(for: second.id)?.profile.name == "Second edited")
        #expect(FileManager.default.fileExists(atPath: store.imageURL(first.imageFile).path))
        try store.loadMonth(DiaryMonth(year: 2024, month: 1))
        #expect(store.diary(diaryID)?.character == first)
    }

    @Test("편집 중 생성 입력이 달라지면 후보를 폐기하고 오래된 결과는 거절")
    func rejectsStaleEditingImage() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = DayCinemaStore(directory: fixture.root.appending(path: "stale"))
        try store.load()
        let character = try makeCharacter("Before", store: store, fixture: fixture)
        try store.beginCharacterEditing(character.id)
        let input = try store.characterInput(characterID: character.id)
        try store.stageCharacterImage(fixture.image, input: input, characterID: character.id)
        try store.editCharacter(characterID: character.id) { $0.profile.hair = "Red hair" }
        #expect(store.characterDraft(for: character.id)?.candidate == nil)
        #expect(throws: DayCinemaError.self) {
            try store.stageCharacterImage(fixture.image, input: input, characterID: character.id)
        }
        try store.confirmCharacter(characterID: character.id)
        #expect(store.library.character?.imageFile == character.imageFile)
        #expect(store.library.character?.profile.hair == "Red hair")
    }

    @Test("장면 의상 우선·공백 미지정·여러 인물별 기본 의상·다른 장면 보존")
    func resolvesSceneOutfits() throws {
        var firstProfile = CharacterProfile()
        firstProfile.outfit = "First default"
        var secondProfile = CharacterProfile()
        secondProfile.outfit = "Second default"
        let first = CharacterSnapshot(id: UUID(), profile: firstProfile, imageFile: "first.png")
        let second = CharacterSnapshot(id: UUID(), profile: secondProfile, imageFile: "second.png")
        var diary = DiaryRecord(character: first)
        diary.scenes.append(DiaryScene())
        diary.outfit = "Recorded default"
        diary.scenes[0].content.action = "Walk"
        diary.scenes[0].content.background = "Park"
        diary.scenes[0].content.outfit = "Red coat"
        let before = try diary.generationInput(for: diary.scenes[0])
        #expect(before.concepts.contains { $0.contains("의상: Red coat") })
        #expect(!before.concepts.contains { $0.contains("First default") || $0.contains("Recorded default") })
        diary.scenes[0].castBinding = SceneCastBinding(usesDiaryDefault: true, additionalCharacters: [second])
        let multiple = try diary.generationInput(for: diary.scenes[0])
        #expect(multiple.concepts.filter { $0.hasPrefix("등장인물 ") && $0.contains("의상: Red coat") }.count == 2)
        diary.scenes[0].content.outfit = " \n "
        let defaults = try diary.generationInput(for: diary.scenes[0])
        #expect(defaults.concepts.contains { $0.contains("의상: Recorded default") })
        #expect(defaults.concepts.contains { $0.contains("의상: Second default") })
        #expect(diary.scenes[1].content.outfit.isEmpty)
    }

    private func makeCharacter(_ name: String, store: DayCinemaStore, fixture: Fixture) throws -> CharacterSnapshot {
        try store.beginCharacterSetup()
        try store.editCharacter { $0.profile.name = name }
        let id = try #require(store.library.characterDraft?.id)
        try store.stageUploadedCharacterImage(Data(contentsOf: fixture.image), draftID: id)
        try store.confirmCharacter()
        return try #require(store.library.character)
    }
}
