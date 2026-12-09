import Foundation
import Testing
@testable import DayCinema

@Suite("장면 카드 드래그 순서 저장")
@MainActor
struct SceneReorderingTests {
    @Test("앞으로·뒤로·끝으로 이동해도 장면 ID와 내용 보존, 재실행 후 순서 유지")
    func movesAndPersists() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = DayCinemaStore(directory: fixture.root.appending(path: "order"))
        try store.load()
        let diaryID = try store.createDiary()
        try store.addScene(to: diaryID)
        try store.addScene(to: diaryID)
        let initial = try #require(store.diary(diaryID)).scenes
        try store.reorderScenes(diaryID: diaryID, movingIDs: [initial[0].id], before: nil)
        #expect(store.diary(diaryID)?.scenes == [initial[1], initial[2], initial[0]])
        try store.reorderScenes(diaryID: diaryID, movingIDs: [initial[0].id], before: initial[1].id)
        #expect(store.diary(diaryID)?.scenes == initial)
        try store.reorderScenes(diaryID: diaryID, movingIDs: [initial[2].id], before: initial[1].id)
        let restored = DayCinemaStore(directory: store.directory)
        try restored.load()
        try loadAllBodiesForTesting(restored)
        #expect(restored.diary(diaryID)?.scenes == [initial[0], initial[2], initial[1]])
    }

    @Test("잘못된 이동은 저장 데이터를 변경하지 않음")
    func invalidMovesDoNotLoseScenes() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = DayCinemaStore(directory: fixture.root.appending(path: "order"))
        try store.load()
        let id = try store.createDiary()
        let diary = try #require(store.diary(id))
        let firstID = diary.scenes[0].id
        try store.reorderScenes(diaryID: id, movingIDs: [], before: nil)
        try store.reorderScenes(diaryID: id, movingIDs: [firstID], before: firstID)
        #expect(throws: DayCinemaError.self) { try store.reorderScenes(diaryID: id, movingIDs: [UUID()], before: nil) }
        #expect(throws: DayCinemaError.self) {
            try store.reorderScenes(diaryID: id, movingIDs: [firstID], before: UUID())
        }
        #expect(store.diary(id) == diary)
    }

    @Test("순서 변경 시 캐릭터·이미지·후보 유지, 극장도 새 순서로 재생")
    func theaterUsesReorderedScenes() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = DayCinemaStore(directory: fixture.root.appending(path: "order"))
        try store.load()
        try store.beginCharacterSetup()
        try store.stageCharacterImage(fixture.image, input: store.characterInput())
        try store.confirmCharacter()
        let id = try store.createDiary()
        try store.addScene(to: id)
        try store.addScene(to: id)
        let scenes = try #require(store.diary(id)).scenes
        for scene in scenes {
            try store.editScene(diaryID: id, sceneID: scene.id) {
                $0.content.action = "산책"
                $0.content.background = "공원"
            }
            let input = try store.sceneInput(diaryID: id, sceneID: scene.id)
            try store.stageSceneImage(fixture.image, diaryID: id, sceneID: scene.id, input: input)
            try store.confirmSceneImage(diaryID: id, sceneID: scene.id)
        }
        let before = try #require(store.diary(id))
        try store.reorderScenes(diaryID: id, movingIDs: [scenes[0].id], before: nil)
        let after = try #require(store.diary(id))
        #expect(after.character == before.character)
        #expect(after.scenes == [before.scenes[1], before.scenes[2], before.scenes[0]])
        #expect(after.scenes.allSatisfy { !after.needsImageUpdate($0) })
        #expect(TheaterPlayback(scenes: after.scenes).scenes.map(\.id) == after.scenes.map(\.id))
    }
}
