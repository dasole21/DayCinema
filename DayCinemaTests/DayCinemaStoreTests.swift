import Foundation
import Testing
@testable import DayCinema

@Suite("DayCinema 기록과 캐릭터 보존")
@MainActor
struct DayCinemaStoreTests {
    @Test("사진 한 장으로 생성 가능하며 기존 세 원본은 전달 없이 보존·복원")
    func threeReferencesSurviveRelaunch() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = try makeStore(fixture)
        try store.beginCharacterSetup()
        #expect(try store.characterInput().sourceFile == nil)
        let data = try Data(contentsOf: fixture.image)
        try store.importReference(data, angle: .front)
        let singleInput = try store.characterInput()
        #expect(singleInput.sourceFile == store.library.characterDraft?.referenceFile)
        #expect(singleInput.referenceFiles?.count == 1)
        #expect(singleInput.additionalSourceFiles == nil)
        try store.importReference(data, angle: .side)
        try store.importReference(data, angle: .standing)
        let draft = try #require(store.library.characterDraft)
        #expect(Set(draft.referenceFiles).count == 3)
        #expect(try store.characterInput().sourceFile == draft.referenceFile)
        #expect(try store.characterInput().referenceFiles == singleInput.referenceFiles)
        let restored = DayCinemaStore(directory: store.directory)
        try restored.load()
        try loadAllBodiesForTesting(restored)
        #expect(restored.library.characterDraft == draft)
        for file in draft.referenceFiles {
            #expect(FileManager.default.fileExists(atPath: restored.imageURL(file).path))
        }
        try restored.editCharacter { $0.referenceFile = nil }
        #expect(try restored.characterInput().sourceFile == nil)
        #expect(try restored.characterInput().referenceFiles == [])
        #expect(restored.library.characterDraft?.sideReferenceFile == draft.sideReferenceFile)
        #expect(restored.library.characterDraft?.standingReferenceFile == draft.standingReferenceFile)
    }

    @Test("기본 캐릭터 변경 후에도 이전 일기와 세 원본 사진 보존")
    func oldDiaryKeepsItsCharacterAndOriginals() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = try makeStore(fixture)
        let data = try Data(contentsOf: fixture.image)
        try store.beginCharacterSetup()
        for angle in ReferenceAngle.allCases { try store.importReference(data, angle: angle) }
        try store.stageCharacterImage(fixture.image, input: store.characterInput())
        try store.confirmCharacter()
        let original = try #require(store.library.character)
        let diaryID = try store.createDiary()
        try store.beginCharacterSetup()
        try store.editCharacter { $0.profile.hair = "갈색 긴 머리" }
        try store.stageCharacterImage(fixture.image, input: store.characterInput())
        try store.confirmCharacter()
        #expect(store.library.character?.id != original.id)
        #expect(store.diary(diaryID)?.character == original)
        for file in original.allImageFiles {
            #expect(FileManager.default.fileExists(atPath: store.imageURL(file).path))
        }
    }

    @Test("새 장면을 확정하기 전에는 기존 이미지를 보존")
    func stagedImageDoesNotReplaceConfirmedImage() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = try makeStore(fixture)
        let (diaryID, sceneID) = try createReadyDiary(store, fixture)
        try store.stageSceneImage(
            fixture.image, diaryID: diaryID, sceneID: sceneID,
            input: store.sceneInput(diaryID: diaryID, sceneID: sceneID))
        try store.confirmSceneImage(diaryID: diaryID, sceneID: sceneID)
        let original = try #require(store.diary(diaryID)?.scenes.first?.image)
        try store.stageSceneImage(
            fixture.image, diaryID: diaryID, sceneID: sceneID,
            input: store.sceneInput(diaryID: diaryID, sceneID: sceneID))
        let pending = try #require(store.diary(diaryID)?.scenes.first?.candidate)
        #expect(store.diary(diaryID)?.scenes.first?.image == original)
        #expect(FileManager.default.fileExists(atPath: store.imageURL(original.filename).path))
        try store.confirmSceneImage(diaryID: diaryID, sceneID: sceneID)
        #expect(store.diary(diaryID)?.scenes.first?.image == pending)
        #expect(!FileManager.default.fileExists(atPath: store.imageURL(original.filename).path))
    }

    @Test("배경 변경은 업데이트 필요, 자막·재생 시간·제목 변경은 재생성 불필요")
    func visualChangesInvalidateImage() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = try makeStore(fixture)
        let (diaryID, sceneID) = try createReadyDiary(store, fixture)
        try store.stageSceneImage(
            fixture.image, diaryID: diaryID, sceneID: sceneID,
            input: store.sceneInput(diaryID: diaryID, sceneID: sceneID))
        try store.confirmSceneImage(diaryID: diaryID, sceneID: sceneID)
        try store.editScene(diaryID: diaryID, sceneID: sceneID) {
            $0.content.caption = "쉼"
            $0.content.duration = 8
            $0.content.title = "잠깐의 쉼"
        }
        var diary = try #require(store.diary(diaryID))
        #expect(!diary.needsImageUpdate(diary.scenes[0]))
        try store.editScene(diaryID: diaryID, sceneID: sceneID) { $0.content.background = "밤 공원" }
        diary = try #require(store.diary(diaryID))
        #expect(diary.needsImageUpdate(diary.scenes[0]))
        #expect(diary.scenes[0].image != nil)
    }

    @Test("생성 중 또는 비교 중 입력이 바뀌면 오래된 이미지 확정 거부")
    func rejectsStaleGenerationAndConfirmation() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = try makeStore(fixture)
        let (diaryID, sceneID) = try createReadyDiary(store, fixture)
        let input = try store.sceneInput(diaryID: diaryID, sceneID: sceneID)
        try store.stageSceneImage(fixture.image, diaryID: diaryID, sceneID: sceneID, input: input)
        try store.editScene(diaryID: diaryID, sceneID: sceneID) { $0.content.action = "책을 읽는다" }
        #expect(throws: DayCinemaError.self) { try store.confirmSceneImage(diaryID: diaryID, sceneID: sceneID) }
        #expect(throws: DayCinemaError.self) {
            try store.stageSceneImage(fixture.image, diaryID: diaryID, sceneID: sceneID, input: input)
        }
        #expect(store.diary(diaryID)?.scenes.first?.image == nil)
    }

    @Test("참고 사진 교체는 캐릭터 후보와 이전 생성 입력을 무효화")
    func referenceReplacementInvalidatesCharacter() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = try makeStore(fixture)
        try store.beginCharacterSetup()
        for angle in ReferenceAngle.allCases {
            try store.importReference(Data(contentsOf: fixture.image), angle: angle)
        }
        let input = try store.characterInput()
        try store.stageCharacterImage(fixture.image, input: input)
        let candidate = store.library.characterDraft?.candidate
        try store.importReference(Data(contentsOf: fixture.image), angle: .side)
        #expect(store.library.characterDraft?.candidate == candidate)
        #expect(try store.characterInput().matches(input))
        try store.importReference(Data(contentsOf: fixture.image), angle: .front)
        #expect(store.library.characterDraft?.candidate == nil)
        #expect(throws: DayCinemaError.self) { try store.stageCharacterImage(fixture.image, input: input) }
    }

    @Test("복제는 별도 장면, 순서 변경은 장면 ID 보존, 최소·최대 개수 제한")
    func sceneIdentityAndLimits() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = try makeStore(fixture)
        let (diaryID, sceneID) = try createReadyDiary(store, fixture)
        let duplicateID = try store.addScene(to: diaryID, duplicate: sceneID)
        #expect(duplicateID != sceneID)
        #expect(store.diary(diaryID)?.scenes.last?.content == store.diary(diaryID)?.scenes.first?.content)
        #expect(store.diary(diaryID)?.scenes.last?.image == nil)
        let lastIndex = try #require(store.diary(diaryID)).scenes.count - 1
        try store.reorderScenes(diaryID: diaryID, from: IndexSet(integer: lastIndex), to: 0)
        #expect(store.diary(diaryID)?.scenes.first?.id == duplicateID)
        while try #require(store.diary(diaryID)).scenes.count < 8 {
            try store.addScene(to: diaryID)
        }
        #expect(throws: DayCinemaError.self) { try store.addScene(to: diaryID) }
        let ids = try #require(store.diary(diaryID)).scenes.map(\.id)
        for id in ids.dropFirst() { try store.deleteScene(diaryID: diaryID, sceneID: id) }
        #expect(throws: DayCinemaError.self) { try store.deleteScene(diaryID: diaryID, sceneID: duplicateID) }
    }

    @Test("캐릭터 없이 텍스트 초안을 저장·복원하고 나중에 연결")
    func textDraftBeforeCharacter() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = try makeStore(fixture)
        let id = try store.createDiary()
        try store.editDiary(id) {
            $0.title = "글부터 쓴 하루"
            $0.summary = "천천히 시작하기"
        }
        let restored = DayCinemaStore(directory: store.directory)
        try restored.load()
        try loadAllBodiesForTesting(restored)
        #expect(restored.diary(id)?.title == "글부터 쓴 하루")
        #expect(restored.diary(id)?.character == nil)
        try restored.beginCharacterSetup()
        try restored.stageCharacterImage(fixture.image, input: restored.characterInput())
        try restored.confirmCharacter()
        try restored.attachCharacter(to: id)
        #expect(restored.diary(id)?.character == restored.library.character)
        #expect(restored.diary(id)?.summary == "천천히 시작하기")
    }

    @Test("manifest 저장 실패 시 기록·기존 이미지 보존")
    func commitFailureRetainsCurrentState() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = try makeStore(fixture)
        let (diaryID, sceneID) = try createReadyDiary(store, fixture)
        let before = store.library
        let manifest = store.directory.appending(path: "library.json")
        try FileManager.default.removeItem(at: manifest)
        try FileManager.default.createDirectory(at: manifest, withIntermediateDirectories: true)
        #expect(throws: (any Error).self) {
            try store.stageSceneImage(
                fixture.image, diaryID: diaryID, sceneID: sceneID,
                input: store.sceneInput(diaryID: diaryID, sceneID: sceneID))
        }
        #expect(store.library == before)
        for file in before.imageFiles { #expect(FileManager.default.fileExists(atPath: store.imageURL(file).path)) }
        let remaining = try FileManager.default.contentsOfDirectory(atPath: store.imagesDirectory.path)
        #expect(Set(remaining) == before.imageFiles)
    }

    private func makeStore(_ fixture: Fixture) throws -> DayCinemaStore {
        let store = DayCinemaStore(directory: fixture.root.appending(path: "app"))
        try store.load()
        return store
    }

    private func createReadyDiary(_ store: DayCinemaStore, _ fixture: Fixture) throws -> (UUID, UUID) {
        try store.beginCharacterSetup()
        try store.stageCharacterImage(fixture.image, input: store.characterInput())
        try store.confirmCharacter()
        let diaryID = try store.createDiary()
        let sceneID = try #require(store.diary(diaryID)?.scenes.first?.id)
        try store.editScene(diaryID: diaryID, sceneID: sceneID) {
            $0.content.background = "카페"
            $0.content.action = "커피를 마신다"
        }
        return (diaryID, sceneID)
    }
}

@Suite("극장 재생 시간과 전환")
struct TheaterPlaybackTests {
    @Test("이미지 없는 장면 제외, 0.8초 디졸브 구간, 다음 장면으로 남은 시간 이월")
    func transitions() {
        let scenes = playableScenes()
        var player = TheaterPlayback(scenes: scenes + [DiaryScene()])
        #expect(player.scenes.count == 2)
        player.play()
        player.advance(by: 4.6)
        #expect(abs(player.blend - 0.5) < 0.0001)
        player.advance(by: 0.8)
        #expect(player.index == 1)
        #expect(abs(player.elapsed - 0.4) < 0.0001)
    }

    @Test("정지 상태 유지, 마지막 장면 종료, 재생 시 처음부터")
    func pauseFinishReplay() {
        var player = TheaterPlayback(scenes: playableScenes())
        player.play()
        player.advance(by: 2)
        player.pause()
        player.advance(by: 20)
        #expect(player.elapsed == 2)
        player.play()
        player.advance(by: 20)
        #expect(player.hasEnded)
        #expect(!player.isPlaying)
        player.play()
        #expect(player.index == 0 && player.elapsed == 0 && !player.hasEnded)
    }

    @Test("빈 기록은 재생하지 않고, 잘못된 이동·시간은 무시")
    func emptyAndInvalidInputs() {
        var empty = TheaterPlayback(scenes: [])
        empty.play()
        #expect(!empty.isPlaying)
        var player = TheaterPlayback(scenes: playableScenes())
        player.seek(to: 99)
        player.play()
        player.advance(by: -.infinity)
        player.advance(by: .nan)
        #expect(player.index == 0 && player.elapsed == 0)
    }

    private func playableScenes() -> [DiaryScene] {
        (0..<2)
            .map { _ in
                var scene = DiaryScene()
                scene.image = GeneratedSceneImage(
                    filename: "fixture.png", input: ImageGenerationInput(concepts: [], sourceFile: nil))
                return scene
            }
    }
}
