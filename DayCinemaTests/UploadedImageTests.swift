import Foundation
import Testing
@testable import DayCinema

@Suite("이미지 생성 없는 업로드 기록")
@MainActor
struct UploadedImageTests {
    @Test("캐릭터와 장면 설명 없이 업로드·확정·복원·재생 가능")
    func sceneWithoutAI() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = DayCinemaStore(directory: fixture.root.appending(path: "upload"))
        try store.load()
        let id = try store.createDiary()
        let sceneID = try #require(store.diary(id)?.scenes.first?.id)
        try store.stageUploadedSceneImage(Data(contentsOf: fixture.image), diaryID: id, sceneID: sceneID)
        #expect(store.diary(id)?.scenes[0].image == nil)
        #expect(store.diary(id)?.scenes[0].candidate?.origin == .uploaded)
        try store.confirmSceneImage(diaryID: id, sceneID: sceneID)
        try FileManager.default.removeItem(at: fixture.image)
        let restored = DayCinemaStore(directory: store.directory)
        try restored.load()
        try loadAllBodiesForTesting(restored)
        let diary = try #require(restored.diary(id))
        #expect(diary.scenes[0].image?.origin == .uploaded)
        #expect(!diary.needsImageUpdate(diary.scenes[0]))
        #expect(TheaterPlayback(scenes: diary.scenes).scenes.count == 1)
        let file = try #require(diary.scenes[0].image?.filename)
        #expect(FileManager.default.fileExists(atPath: restored.imageURL(file).path))
    }

    @Test("잘못된 업로드는 이전 확정 이미지를 교체하지 않음")
    func invalidUploadKeepsImage() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = DayCinemaStore(directory: fixture.root.appending(path: "upload"))
        try store.load()
        let id = try store.createDiary()
        let sceneID = try #require(store.diary(id)?.scenes.first?.id)
        try store.stageUploadedSceneImage(Data(contentsOf: fixture.image), diaryID: id, sceneID: sceneID)
        try store.confirmSceneImage(diaryID: id, sceneID: sceneID)
        let before = store.library
        #expect(throws: DayCinemaError.self) {
            try store.stageUploadedSceneImage(Data("invalid".utf8), diaryID: id, sceneID: sceneID)
        }
        #expect(store.library == before)
        try store.stageUploadedSceneImage(Data(contentsOf: fixture.image), diaryID: id, sceneID: sceneID)
        #expect(store.diary(id)?.scenes[0].image == before.diaries[0].scenes[0].image)
    }

    @Test("업로드한 주인공은 세 방향 참고 사진 없이 확정·장면 생성 기준으로 사용")
    func uploadedCharacterCanBecomeReference() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = DayCinemaStore(directory: fixture.root.appending(path: "upload"))
        try store.load()
        try store.beginCharacterSetup()
        let draftID = try #require(store.library.characterDraft?.id)
        try store.stageUploadedCharacterImage(Data(contentsOf: fixture.image), draftID: draftID)
        try store.editCharacter { $0.profile.name = "직접 선택한 주인공" }
        #expect(store.library.characterDraft?.candidate?.origin == .uploaded)
        try store.confirmCharacter()
        let character = try #require(store.library.character)
        let id = try store.createDiary()
        let sceneID = try #require(store.diary(id)?.scenes.first?.id)
        try store.editScene(diaryID: id, sceneID: sceneID) {
            $0.content.action = "걷기"
            $0.content.background = "공원"
        }
        #expect(try store.sceneInput(diaryID: id, sceneID: sceneID).sourceFile == character.imageFile)
        #expect(throws: DayCinemaError.self) {
            try store.stageUploadedCharacterImage(Data(contentsOf: fixture.image), draftID: draftID)
        }
    }

    @Test("업로드 장면은 설명·주인공 변경 이후에도 재생성을 요구하지 않음")
    func editsDoNotInvalidateUploadedScene() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = DayCinemaStore(directory: fixture.root.appending(path: "upload"))
        try store.load()
        let id = try store.createDiary()
        let sceneID = try #require(store.diary(id)?.scenes.first?.id)
        try store.stageUploadedSceneImage(Data(contentsOf: fixture.image), diaryID: id, sceneID: sceneID)
        try store.editScene(diaryID: id, sceneID: sceneID) { $0.content.action = "새 설명" }
        try store.confirmSceneImage(diaryID: id, sceneID: sceneID)
        let diary = try #require(store.diary(id))
        #expect(!diary.needsImageUpdate(diary.scenes[0]))
    }
}
