import Foundation
import Testing
@testable import DayCinema

@Suite("기획 개선: 상속·완료 확인·녹음 구간")
@MainActor
struct PlanningImprovementsTests {
    @Test("완료에는 실제 기록 내용이 필요하며 제목 없이 글·이미지·녹음으로 완료할 수 있다")
    func completionRequiresContent() {
        var diary = DiaryRecord(character: nil)
        #expect(!diary.hasEntryContent)
        diary.title = "  "
        diary.summary = "\n "
        diary.scenes[0].content.action = "\t "
        #expect(!diary.hasEntryContent)
        diary.summary = "기억하고 싶은 하루"
        #expect(diary.hasEntryContent)
        diary.summary = ""
        diary.title = "하루"
        #expect(diary.hasEntryContent)
        diary.title = ""
        diary.scenes[0].content.action = "산책"
        #expect(diary.hasEntryContent)
        diary.scenes[0].content.action = ""
        diary.scenes[0].narration = SceneNarration(filename: "voice.m4a", duration: 2)
        #expect(diary.hasEntryContent)
        diary.scenes[0].narration = nil
        let image = GeneratedSceneImage(
            filename: "photo.png", input: ImageGenerationInput(concepts: [], sourceFile: nil), origin: .uploaded)
        diary.scenes[0].image = image
        #expect(diary.hasEntryContent)
        diary.scenes[0].image = nil
        diary.scenes[0].candidate = image
        #expect(diary.hasEntryContent)
    }

    @Test("새 일기는 장면 하나로 시작한다")
    func newDiaryStartsWithOneScene() {
        let diary = DiaryRecord(character: nil)
        #expect(diary.scenes.count == 1)
    }

    @Test("장면의 글, 설정, 이미지 또는 녹음이 바뀌면 빈 기본 장면이 아니다")
    func untouchedSceneRequiresDefaultValues() {
        var scene = DiaryScene()
        #expect(scene.isUntouched)
        scene.castBinding = SceneCastBinding(usesDiaryDefault: true, additionalCharacters: [])
        #expect(scene.isUntouched)
        scene.castBinding = SceneCastBinding(usesDiaryDefault: false, additionalCharacters: [])
        #expect(!scene.isUntouched)
        scene.castBinding = nil
        scene.content.duration = 6
        #expect(!scene.isUntouched)
        scene.content = SceneContent()
        scene.content.title = "장면"
        #expect(!scene.isUntouched)
        scene.content = SceneContent()
        scene.narration = SceneNarration(filename: "voice", duration: 1)
        #expect(!scene.isUntouched)
        scene.narration = nil
        scene.candidate = GeneratedSceneImage(filename: "photo", input: ImageGenerationInput(concepts: [], sourceFile: nil))
        #expect(!scene.isUntouched)
    }

    @Test("새 기록은 명시적으로 저장하기 전까지 보관함에 남지 않는다")
    func newDiaryRequiresSave() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let directory = fixture.root.appending(path: "unsaved-diary")
        let store = DayCinemaStore(directory: directory)
        try store.load()
        let id = try store.beginNewDiary(on: .today)
        try store.editDiary(id) { $0.title = "임시 기록" }
        let beforeSave = DayCinemaStore(directory: directory)
        try beforeSave.load()
        #expect(beforeSave.diaryIndex.count == 0)
        try store.saveNewDiary(id)
        let afterSave = DayCinemaStore(directory: directory)
        try afterSave.load()
        #expect(afterSave.diaryIndex.count == 1)
        #expect(try afterSave.loadDiary(id).title == "임시 기록")
    }

    private func character(_ name: String) -> CharacterSnapshot {
        var profile = CharacterProfile()
        profile.name = name
        return CharacterSnapshot(id: UUID(), profile: profile, imageFile: "\(name).image")
    }

    @Test("기본 주인공 변경은 추가 인물을 유지하고 고정 장면에는 전파하지 않는다")
    func inheritedCast() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = DayCinemaStore(directory: fixture.root.appending(path: "inheritance"))
        try store.load()
        var cast: [CharacterSnapshot] = []
        for name in ["기본", "추가", "새기본"] {
            try store.beginCharacterSetup()
            try store.editCharacter { $0.profile.name = name }
            try store.stageCharacterImage(fixture.image, input: store.characterInput())
            try store.confirmCharacter()
            cast.append(try #require(store.library.character))
        }
        let id = try store.createDiary()
        try store.addScene(to: id)
        try store.selectCharacter(cast[0].id, diaryID: id)
        let scenes = try #require(store.diary(id)).scenes
        try store.selectSceneCast(
            usesDiaryDefault: true, additionalIDs: [cast[1].id], diaryID: id, sceneID: scenes[0].id)
        try store.selectSceneCast(
            usesDiaryDefault: false, additionalIDs: [cast[1].id], diaryID: id, sceneID: scenes[1].id)
        try store.editScene(diaryID: id, sceneID: scenes[0].id) {
            $0.content.action = "걷기"
            $0.content.background = "공원"
        }
        let input = try store.sceneInput(diaryID: id, sceneID: scenes[0].id)
        try store.stageSceneImage(fixture.image, diaryID: id, sceneID: scenes[0].id, input: input)
        try store.confirmSceneImage(diaryID: id, sceneID: scenes[0].id)
        try store.stageSceneImage(fixture.image, diaryID: id, sceneID: scenes[0].id, input: input)
        try store.selectCharacter(cast[2].id, diaryID: id)
        let diary = try #require(store.diary(id))
        #expect(diary.characters(for: diary.scenes[0]).map(\.id) == [cast[2].id, cast[1].id])
        #expect(diary.characters(for: diary.scenes[1]).map(\.id) == [cast[1].id])
        #expect(diary.scenes[0].image != nil)
        #expect(diary.scenes[0].candidate == nil)
        #expect(diary.needsImageUpdate(diary.scenes[0]))
        let restored = DayCinemaStore(directory: store.directory)
        try restored.load()
        try loadAllBodiesForTesting(restored)
        #expect(restored.diary(id) == diary)
    }

    @Test("기존 복수 선택의 인물·이미지를 유지하면서 기본값 연결을 복원한다")
    func legacyMigration() throws {
        let main = character("기본"), extra = character("추가"), next = character("변경")
        var diary = DiaryRecord(character: main)
        diary.scenes.append(DiaryScene())
        diary.scenes[0].charactersOverride = [main, extra]
        diary.scenes[0].image = GeneratedSceneImage(
            filename: "saved.image", input: ImageGenerationInput(concepts: [], sourceFile: nil))
        diary.scenes[1].characterOverride = extra
        let originalImage = diary.scenes[0].image
        diary = try JSONDecoder().decode(DiaryRecord.self, from: JSONEncoder().encode(diary))
        diary.migrateLegacyCastBindings()
        #expect(diary.characters(for: diary.scenes[0]) == [main, extra])
        #expect(diary.scenes[0].image == originalImage)
        diary.character = next
        #expect(diary.characters(for: diary.scenes[0]) == [next, extra])
        #expect(diary.characters(for: diary.scenes[1]) == [extra])
        diary.character = extra
        #expect(diary.characters(for: diary.scenes[0]) == [extra])
    }

    @Test("완료 확인은 상영 제외 녹음과 미확정 후보·오래된 이미지를 함께 집계한다")
    func readiness() {
        var diary = DiaryRecord(character: nil)
        diary.scenes.append(contentsOf: [DiaryScene(), DiaryScene()])
        let image = GeneratedSceneImage(filename: "ready", input: ImageGenerationInput(concepts: [], sourceFile: nil))
        diary.scenes[0].image = image
        diary.scenes[1].candidate = image
        diary.scenes[1].narration = SceneNarration(filename: "voice", duration: 8)
        diary.scenes[2].image = GeneratedSceneImage(filename: "upload", input: image.input, origin: .uploaded)
        let report = DiaryReadinessReport(diary: diary)
        #expect(report.playableCount == 3)
        #expect(report.excludedCount == 0)
        #expect(report.excludedNarrationCount == 0)
        #expect(report.imageUpdateCount == 1)
        #expect(report.unconfirmedImageCount == 1)
        #expect(!diary.isPublished)
        #expect(report.scenes.map(\.id) == diary.scenes.map(\.id))
    }

    @Test("기본 주인공이 없는 일기는 상속 체크만으로 빈 선택을 적용할 수 없다")
    func noDefaultCannotApplyEmptyCast() {
        let selection = SceneCastSelection(
            selected: nil, inherited: nil,
            binding: SceneCastBinding(usesDiaryDefault: true, additionalCharacters: []))
        #expect(!selection.canApply)
        #expect(selection.count == 0)
    }

    @Test("긴 녹음은 상영 길이에 맞추고 짧은 녹음·0초 경계도 처리한다")
    func narrationRange() {
        let long = NarrationPlaybackRange(totalDuration: 8, sceneDuration: 5)
        #expect(long.playableDuration == 5)
        #expect(long.excludedDuration == 3)
        let short = NarrationPlaybackRange(totalDuration: 2.4, sceneDuration: 5)
        #expect(short.playableDuration == 2.4)
        #expect(short.excludedDuration == 0)
        #expect(NarrationPlaybackRange(totalDuration: 8, sceneDuration: 0).playableDuration == 0)
        #expect(NarrationPlaybackRange(totalDuration: .nan, sceneDuration: 5).playableDuration == 0)
    }
}
