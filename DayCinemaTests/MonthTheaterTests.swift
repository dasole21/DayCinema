import Foundation
import Testing
@testable import DayCinema

@Suite("월별 이어보기")
@MainActor
struct MonthTheaterTests {
    @Test("완료 기록의 이미지 장면만 날짜순과 장면 순서대로 모은다")
    func collectsPublishedScenes() async throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = DayCinemaStore(directory: fixture.root.appending(path: "month-theater"))
        try store.load()
        let month = DiaryMonth(year: 2026, month: 4)
        let later = try store.createDiary(on: DiaryDay(year: 2026, month: 4, day: 20))
        let earlier = try store.createDiary(on: DiaryDay(year: 2026, month: 4, day: 2))
        let draft = try store.createDiary(on: DiaryDay(year: 2026, month: 4, day: 3))
        let other = try store.createDiary(on: DiaryDay(year: 2026, month: 5, day: 2))
        let imageData = try Data(contentsOf: fixture.image)
        for id in [later, earlier, draft, other] {
            let sceneID = try #require(store.diary(id)?.scenes.first?.id)
            try store.stageUploadedSceneImage(imageData, diaryID: id, sceneID: sceneID)
            try store.confirmSceneImage(diaryID: id, sceneID: sceneID)
            if id != draft {
                try store.editDiary(id) { $0.isPublished = true }
            }
        }
        let additional = try store.addScene(to: earlier)
        try store.stageUploadedSceneImage(imageData, diaryID: earlier, sceneID: additional)
        try store.confirmSceneImage(diaryID: earlier, sceneID: additional)
        let expected = try #require(store.diary(earlier)).readyScenes + #require(store.diary(later)).readyScenes
        store.releaseMonth()
        let combined = try #require(await store.monthTheaterDiary(month))
        #expect(combined.scenes.map(\.id) == expected.map(\.id))
        #expect(store.library.diaries.isEmpty)
        #expect(store.diaryIndex.count == 4)
    }

    @Test("완료한 이미지 장면이 없으면 상영하지 않는다")
    func ignoresEmptyAndDraft() async throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = DayCinemaStore(directory: fixture.root.appending(path: "empty-month"))
        try store.load()
        let day = DiaryDay(year: 2026, month: 4, day: 3)
        let id = try store.createDiary(on: day)
        try store.editDiary(id) { $0.isPublished = true }
        #expect(try await store.monthTheaterDiary(day.monthKey) == nil)
    }
}
