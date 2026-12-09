import Foundation
import Testing
@testable import DayCinema

@Suite("여러 캐릭터와 장면별 주인공")
@MainActor
struct MultipleCharacterTests {
    @Test("새 캐릭터를 만들어도 기존 캐릭터 원본과 목록 유지·복원")
    func retainsCharacters() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = DayCinemaStore(directory: fixture.root.appending(path: "multi"))
        try store.load()
        let first = try createCharacter("첫째", store: store, fixture: fixture)
        let second = try createCharacter("둘째", store: store, fixture: fixture)
        #expect(store.library.characters.map(\.id) == [first.id, second.id])
        for file in first.allImageFiles { #expect(FileManager.default.fileExists(atPath: store.imageURL(file).path)) }
        try store.setDefaultCharacter(first.id)
        let restored = DayCinemaStore(directory: store.directory)
        try restored.load()
        try loadAllBodiesForTesting(restored)
        #expect(restored.library.characters.count == 2)
        #expect(restored.library.character == first)
    }

    @Test("일기 기본 주인공과 장면별 주인공의 이미지·외형·의상을 각각 전달")
    func usesSelectedCharacter() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = DayCinemaStore(directory: fixture.root.appending(path: "multi"))
        try store.load()
        let first = try createCharacter("첫째", store: store, fixture: fixture)
        let second = try createCharacter("둘째", store: store, fixture: fixture)
        let diaryID = try store.createDiary()
        try store.addScene(to: diaryID)
        try store.selectCharacter(first.id, diaryID: diaryID)
        let diary = try #require(store.diary(diaryID))
        for scene in diary.scenes {
            try store.editScene(diaryID: diaryID, sceneID: scene.id) {
                $0.content.background = "공원"
                $0.content.action = "산책"
            }
        }
        let sceneID = diary.scenes[1].id
        try store.selectSceneCharacter(second.id, diaryID: diaryID, sceneID: sceneID)
        let firstInput = try store.sceneInput(diaryID: diaryID, sceneID: diary.scenes[0].id)
        let secondInput = try store.sceneInput(diaryID: diaryID, sceneID: sceneID)
        #expect(firstInput.sourceFile == first.imageFile)
        #expect(secondInput.sourceFile == second.imageFile)
        #expect(secondInput.concepts.contains(second.profile.description))
        #expect(secondInput.concepts.contains { $0.contains("둘째 의상") })
        let duplicate = try store.addScene(to: diaryID, duplicate: sceneID)
        #expect(store.diary(diaryID)?.scenes.first(where: { $0.id == duplicate })?.characterOverride == second)
        try store.selectSceneCharacter(nil, diaryID: diaryID, sceneID: sceneID)
        #expect(try store.sceneInput(diaryID: diaryID, sceneID: sceneID).sourceFile == first.imageFile)
    }

    @Test("주인공 변경은 기존 이미지를 보존하고 영향받는 장면만 업데이트 표시")
    func characterChangeInvalidatesOnlyAffectedScenes() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = DayCinemaStore(directory: fixture.root.appending(path: "multi"))
        try store.load()
        let first = try createCharacter("첫째", store: store, fixture: fixture)
        let second = try createCharacter("둘째", store: store, fixture: fixture)
        let third = try createCharacter("셋째", store: store, fixture: fixture)
        let id = try store.createDiary()
        try store.addScene(to: id)
        try store.addScene(to: id)
        try store.selectCharacter(first.id, diaryID: id)
        let scenes = try #require(store.diary(id)).scenes
        try store.selectSceneCharacter(second.id, diaryID: id, sceneID: scenes[1].id)
        for scene in scenes {
            try store.editScene(diaryID: id, sceneID: scene.id) {
                $0.content.background = "공원"
                $0.content.action = "산책"
            }
            try store.stageSceneImage(
                fixture.image, diaryID: id, sceneID: scene.id, input: store.sceneInput(diaryID: id, sceneID: scene.id))
            try store.confirmSceneImage(diaryID: id, sceneID: scene.id)
        }
        let oldInput = try store.sceneInput(diaryID: id, sceneID: scenes[0].id)
        try store.selectCharacter(third.id, diaryID: id)
        let diary = try #require(store.diary(id))
        #expect(diary.needsImageUpdate(diary.scenes[0]))
        #expect(!diary.needsImageUpdate(diary.scenes[1]))
        #expect(diary.needsImageUpdate(diary.scenes[2]))
        #expect(diary.readyScenes.count == 3)
        #expect(throws: DayCinemaError.self) {
            try store.stageSceneImage(fixture.image, diaryID: id, sceneID: scenes[0].id, input: oldInput)
        }
        try store.setDefaultCharacter(second.id)
        #expect(store.diary(id)?.character == third)
    }

    @Test("단일 캐릭터 버전의 저장 파일을 손실 없이 읽기")
    func loadsLegacyLibrary() throws {
        let character = CharacterSnapshot(id: UUID(), profile: CharacterProfile(), imageFile: "old.image")
        var library = DayCinemaLibrary()
        library.character = character
        library.diaries = [DiaryRecord(character: character)]
        let encoded = try JSONEncoder().encode(library)
        var json = try #require(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        json.removeValue(forKey: "savedCharacters")
        let decoded = try JSONDecoder().decode(DayCinemaLibrary.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(decoded.characters == [character])
        #expect(decoded.diaries[0].character == character)
        #expect(decoded.diaries[0].scenes.allSatisfy { $0.characterOverride == nil })
    }

    @Test("복수 선택은 모든 인물의 입력과 이미지를 전달하고 저장·복원·복제")
    func multipleCastRoundTrip() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = DayCinemaStore(directory: fixture.root.appending(path: "cast"))
        try store.load()
        let first = try createCharacter("첫째", store: store, fixture: fixture)
        let second = try createCharacter("둘째", store: store, fixture: fixture)
        let id = try store.createDiary()
        let sceneID = try #require(store.diary(id)?.scenes.first?.id)
        try store.editScene(diaryID: id, sceneID: sceneID) {
            $0.content.background = "공원"
            $0.content.action = "둘이 산책"
        }
        try store.selectSceneCharacters([first.id, second.id, first.id], diaryID: id, sceneID: sceneID)
        let input = try store.sceneInput(diaryID: id, sceneID: sceneID)
        #expect(input.allSourceFiles == [first.imageFile, second.imageFile])
        #expect(input.concepts.contains { $0.contains(first.profile.description) })
        #expect(input.concepts.contains { $0.contains(second.profile.description) })
        #expect(!input.concepts.contains { $0.contains("한 명의 같은 주인공") })
        let osConcepts = try GenerationConceptBuilder.concepts(for: input, directory: store.imagesDirectory)
        #expect(osConcepts.count == input.concepts.count + 1)
        let duplicateID = try store.addScene(to: id, duplicate: sceneID)
        let restored = DayCinemaStore(directory: store.directory)
        try restored.load()
        try loadAllBodiesForTesting(restored)
        let diary = try #require(restored.diary(id))
        #expect(diary.scenes[0].selectedCharacters == [first, second])
        #expect(diary.scenes.first { $0.id == duplicateID }?.selectedCharacters == [first, second])
        try restored.setDefaultCharacter(first.id)
        #expect(try restored.sceneInput(diaryID: id, sceneID: sceneID).allSourceFiles == input.allSourceFiles)
    }

    @Test("복수 인물 변경은 기존 이미지 유지·후보 초기화·오래된 완료 거부")
    func multipleCastChangeInvalidatesImage() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = DayCinemaStore(directory: fixture.root.appending(path: "cast"))
        try store.load()
        let first = try createCharacter("첫째", store: store, fixture: fixture)
        let second = try createCharacter("둘째", store: store, fixture: fixture)
        let id = try store.createDiary()
        let sceneID = try #require(store.diary(id)?.scenes.first?.id)
        try store.editScene(diaryID: id, sceneID: sceneID) {
            $0.content.background = "공원"
            $0.content.action = "산책"
        }
        try store.selectSceneCharacters([first.id, second.id], diaryID: id, sceneID: sceneID)
        let input = try store.sceneInput(diaryID: id, sceneID: sceneID)
        try store.stageSceneImage(fixture.image, diaryID: id, sceneID: sceneID, input: input)
        try store.confirmSceneImage(diaryID: id, sceneID: sceneID)
        try store.stageSceneImage(fixture.image, diaryID: id, sceneID: sceneID, input: input)
        try store.selectSceneCharacters([second.id], diaryID: id, sceneID: sceneID)
        let diary = try #require(store.diary(id))
        #expect(diary.scenes[0].candidate == nil)
        #expect(diary.scenes[0].image != nil)
        #expect(diary.needsImageUpdate(diary.scenes[0]))
        #expect(throws: DayCinemaError.self) {
            try store.stageSceneImage(fixture.image, diaryID: id, sceneID: sceneID, input: input)
        }
        try store.selectSceneCharacters(nil, diaryID: id, sceneID: sceneID)
        #expect(store.diary(id)?.scenes[0].followsDiaryCharacter == true)
        #expect(try store.sceneInput(diaryID: id, sceneID: sceneID).allSourceFiles == [second.imageFile])
        let before = store.library
        #expect(throws: DayCinemaError.self) { try store.selectSceneCharacters([], diaryID: id, sceneID: sceneID) }
        #expect(throws: DayCinemaError.self) { try store.selectSceneCharacters([UUID()], diaryID: id, sceneID: sceneID) }
        #expect(store.library == before)
    }

    @Test("기존 장면의 단일 선택과 생성 입력은 그대로 복원")
    func legacySceneSelectionStillWorks() throws {
        let character = CharacterSnapshot(id: UUID(), profile: CharacterProfile(), imageFile: "legacy.image")
        var diary = DiaryRecord(character: nil)
        diary.scenes[0].characterOverride = character
        diary.scenes[0].content.background = "공원"
        diary.scenes[0].content.action = "걷기"
        let input = try diary.generationInput(for: diary.scenes[0])
        diary.scenes[0].image = GeneratedSceneImage(filename: "scene.image", input: input)
        let decoded = try JSONDecoder().decode(DiaryRecord.self, from: JSONEncoder().encode(diary))
        #expect(decoded.characters(for: decoded.scenes[0]) == [character])
        #expect(!decoded.scenes[0].followsDiaryCharacter)
        #expect(!decoded.needsImageUpdate(decoded.scenes[0]))
    }

    @Test("추가 인물 이미지가 유실되면 일부 인물만 전달하지 않고 실패")
    func missingAdditionalReferenceFails() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let input = ImageGenerationInput(
            concepts: ["두 인물"], sourceFile: "first.image", additionalSourceFiles: ["missing.image"])
        #expect(throws: DayCinemaError.self) {
            try GenerationConceptBuilder.concepts(for: input, directory: fixture.root)
        }
    }

    private func createCharacter(_ name: String, store: DayCinemaStore, fixture: Fixture) throws -> CharacterSnapshot {
        try store.beginCharacterSetup()
        try store.editCharacter {
            $0.profile.name = name
            $0.profile.outfit = "\(name) 의상"
        }
        try store.stageCharacterImage(fixture.image, input: store.characterInput())
        try store.confirmCharacter()
        return try #require(store.library.character)
    }
}
