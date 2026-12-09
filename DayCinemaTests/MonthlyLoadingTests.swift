import Foundation
import Testing
@testable import DayCinema

@Suite("월별 본문 지연 로딩")
@MainActor
struct MonthlyLoadingTests {
    @Test("다른 월 본문이 없어도 시작과 연간 조회는 성공하고 선택 월만 읽는다")
    func startsWithIndexOnly() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let writer = DayCinemaStore(directory: fixture.root.appending(path: "lazy"))
        try writer.load()
        let january = DiaryDay(year: 2026, month: 1, day: 1), december = DiaryDay(year: 2026, month: 12, day: 9)
        let first = try writer.createDiary(on: january), second = try writer.createDiary(on: december)
        let disk = DiaryFileStorage(directory: writer.directory)
        let entry = try #require(disk.load().entries[first])
        try FileManager.default.removeItem(at: disk.recordURL(entry))
        let reader = DayCinemaStore(directory: writer.directory)
        try reader.load()
        #expect(reader.library.diaries.isEmpty)
        #expect(reader.diaryIndex.count == 2)
        #expect(reader.diaryIndex.records(in: 2026).count == 2)
        try reader.loadMonth(december.monthKey)
        #expect(reader.library.diaries.map(\.id) == [second])
        #expect(throws: (any Error).self) { try reader.loadMonth(january.monthKey) }
        #expect(reader.library.diaries.map(\.id) == [second])
    }

    @Test("월 이동 때 캐시를 교체하고 설정 저장이 읽지 않은 월을 삭제하지 않는다")
    func preservesUnloadedEntriesWhenSaving() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let writer = DayCinemaStore(directory: fixture.root.appending(path: "save"))
        try writer.load()
        let first = try writer.createDiary(on: DiaryDay(year: 2025, month: 1, day: 1))
        let second = try writer.createDiary(on: DiaryDay(year: 2026, month: 12, day: 9))
        let reader = DayCinemaStore(directory: writer.directory)
        try reader.load()
        try reader.loadMonth(DiaryMonth(year: 2026, month: 12))
        try reader.finishWelcome()
        try reader.editDiary(second) { $0.title = "선택 월 수정" }
        #expect(reader.diaryIndex.count == 2)
        let restored = DayCinemaStore(directory: writer.directory)
        try restored.load()
        try restored.loadMonth(DiaryMonth(year: 2025, month: 1))
        #expect(restored.library.diaries.map(\.id) == [first])
        try restored.loadMonth(DiaryMonth(year: 2026, month: 12))
        #expect(restored.library.diaries.map(\.id) == [second])
        #expect(restored.diary(second)?.title == "선택 월 수정")
        restored.releaseMonth()
        #expect(restored.library.diaries.isEmpty)
        #expect(restored.diaryIndex.count == 2)
    }

    @Test("읽지 않은 월과 이전 색인의 미디어는 편집·삭제 이후에도 안전하게 보존한다")
    func protectsUnloadedMediaAndOldIndex() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let writer = DayCinemaStore(directory: fixture.root.appending(path: "references"))
        try writer.load()
        let first = try writer.createDiary(on: DiaryDay(year: 2025, month: 1, day: 1))
        let second = try writer.createDiary(on: DiaryDay(year: 2026, month: 12, day: 9))
        let scene = try #require(writer.diary(first)?.scenes.first?.id)
        try writer.stageUploadedSceneImage(Data(contentsOf: fixture.image), diaryID: first, sceneID: scene)
        try writer.confirmSceneImage(diaryID: first, sceneID: scene)
        let image = try #require(writer.diary(first)?.scenes.first?.image?.filename)
        let disk = DiaryFileStorage(directory: writer.directory)
        var object = try #require(
            JSONSerialization.jsonObject(with: Data(contentsOf: disk.manifestURL)) as? [String: Any])
        var entries = try #require(object["diaries"] as? [[String: Any]])
        for index in entries.indices {
            entries[index].removeValue(forKey: "imageFiles")
            entries[index].removeValue(forKey: "audioFiles")
            entries[index].removeValue(forKey: "sortDate")
        }
        object["diaries"] = entries
        try JSONSerialization.data(withJSONObject: object).write(to: disk.manifestURL)
        let reader = DayCinemaStore(directory: writer.directory)
        try reader.load()
        try reader.loadMonth(DiaryMonth(year: 2026, month: 12))
        try reader.editDiary(second) { $0.title = "다른 월 수정" }
        #expect(FileManager.default.fileExists(atPath: reader.imageURL(image).path))
        try reader.deleteDiary(second)
        #expect(reader.diaryIndex.count == 1)
        #expect(FileManager.default.fileExists(atPath: reader.imageURL(image).path))
        try reader.loadMonth(DiaryMonth(year: 2025, month: 1))
        #expect(reader.diary(first)?.scenes.first?.image?.filename == image)
        try reader.deleteDiary(first)
        #expect(!FileManager.default.fileExists(atPath: reader.imageURL(image).path))
    }

    @Test("이전 월 요청을 취소해도 새 월만 표시하고 실패한 월은 재시도할 수 있다")
    func asyncCancellationAndRetry() async throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = DayCinemaStore(directory: fixture.root.appending(path: "async"))
        try store.load()
        let firstMonth = DiaryMonth(year: 2025, month: 1), secondMonth = DiaryMonth(year: 2026, month: 12)
        let first = try store.createDiary(on: firstMonth.selecting(day: 1))
        let second = try store.createDiary(on: secondMonth.selecting(day: 9))
        store.releaseMonth()
        let previous = Task { await store.selectMonth(firstMonth) }
        await Task.yield()
        previous.cancel()
        await store.selectMonth(secondMonth)
        await previous.value
        #expect(store.loadedMonth == secondMonth)
        #expect(store.library.diaries.map(\.id) == [second])
        let disk = DiaryFileStorage(directory: store.directory)
        let entry = try #require(disk.load().entries[first])
        let bytes = try Data(contentsOf: disk.recordURL(entry))
        try FileManager.default.removeItem(at: disk.recordURL(entry))
        await store.selectMonth(firstMonth)
        #expect(store.monthLoadError != nil)
        #expect(store.loadedMonth == nil)
        #expect(store.library.diaries.isEmpty)
        try bytes.write(to: disk.recordURL(entry))
        await store.selectMonth(firstMonth)
        #expect(store.monthLoadError == nil)
        #expect(store.loadedMonth == firstMonth)
        #expect(store.library.diaries.map(\.id) == [first])
    }
}
