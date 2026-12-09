import Foundation
import Testing
@testable import DayCinema

@Suite("달력 조회와 일기별 파일 저장")
@MainActor
struct CalendarStorageTests {
    @Test("기존 JSON은 원본을 남기고 일기·인물·이미지·음성을 이관하며 재실행해도 재이관하지 않는다")
    func migratesLegacyLibrary() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let directory = fixture.root.appending(path: "migration")
        let legacy = try writeLegacy(directory: directory)
        let original = try Data(contentsOf: directory.appending(path: "library.json"))
        let store = DayCinemaStore(directory: directory)
        try store.load()
        #expect(store.library.diaries.isEmpty)
        #expect(Set(store.diaryIndex.allEntries.map(\.id)) == Set(legacy.diaries.map(\.id)))
        try loadAllBodiesForTesting(store)
        #expect(store.library.character == legacy.character)
        #expect(store.diary(legacy.diaries[0].id)?.scenes[0].image == legacy.diaries[0].scenes[0].image)
        #expect(store.diary(legacy.diaries[0].id)?.scenes[0].narration == legacy.diaries[0].scenes[0].narration)
        #expect(try Data(contentsOf: directory.appending(path: "library-v1.backup.json")) == original)
        #expect(try Data(contentsOf: store.imageURL("shared.image")) == Data([1, 2, 3]))
        #expect(try Data(contentsOf: store.audioURL("shared.caf")) == Data([4, 5, 6]))
        let manifest = try Data(contentsOf: directory.appending(path: "library.json"))
        let json = try #require(JSONSerialization.jsonObject(with: manifest) as? [String: Any])
        #expect(json["schemaVersion"] as? Int == 2)
        #expect(!(String(data: manifest, encoding: .utf8) ?? "").contains("scenes"))
        let restored = DayCinemaStore(directory: directory)
        try restored.load()
        try loadAllBodiesForTesting(restored)
        #expect(restored.library == store.library)
        #expect(try Data(contentsOf: directory.appending(path: "library.json")) == manifest)
    }

    @Test("수정한 일기의 본문만 새 revision으로 교체하고 다른 일기 파일은 유지한다")
    func onlyWritesEditedDiary() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = DayCinemaStore(directory: fixture.root.appending(path: "split"))
        try store.load()
        let first = try store.createDiary(on: DiaryDay(year: 2026, month: 12, day: 9))
        let second = try store.createDiary(on: DiaryDay(year: 2025, month: 1, day: 1))
        let storage = DiaryFileStorage(directory: store.directory)
        let before = try storage.load().entries
        let firstEntry = try #require(before[first]), secondEntry = try #require(before[second])
        let secondBytes = try Data(contentsOf: storage.recordURL(secondEntry))
        try store.editDiary(first) { $0.title = "수정한 하루" }
        let after = try storage.load().entries
        #expect(after[first]?.revision != firstEntry.revision)
        #expect(after[second] == secondEntry)
        #expect(try Data(contentsOf: storage.recordURL(secondEntry)) == secondBytes)
        #expect(!FileManager.default.fileExists(atPath: storage.recordURL(firstEntry).path))
        #expect(FileManager.default.fileExists(atPath: storage.recordURL(try #require(after[first])).path))
        try store.finishWelcome()
        #expect(try storage.load().entries == after)
    }

    @Test("목록 저장 실패는 본문과 메모리를 보존하고 새 revision을 남기지 않는다")
    func failedCommitPreservesPreviousRevision() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = DayCinemaStore(directory: fixture.root.appending(path: "rollback"))
        try store.load()
        let id = try store.createDiary()
        let storage = DiaryFileStorage(directory: store.directory)
        let before = store.library
        let entry = try #require(storage.load().entries[id])
        let originalBody = try Data(contentsOf: storage.recordURL(entry))
        let manifest = try Data(contentsOf: storage.manifestURL)
        try FileManager.default.removeItem(at: storage.manifestURL)
        try FileManager.default.createDirectory(at: storage.manifestURL, withIntermediateDirectories: true)
        #expect(throws: (any Error).self) { try store.editDiary(id) { $0.title = "저장 실패" } }
        #expect(store.library == before)
        #expect(try Data(contentsOf: storage.recordURL(entry)) == originalBody)
        let files = try FileManager.default.contentsOfDirectory(
            atPath: storage.recordURL(entry).deletingLastPathComponent().path)
        #expect(files == [storage.recordURL(entry).lastPathComponent])
        try FileManager.default.removeItem(at: storage.manifestURL)
        try manifest.write(to: storage.manifestURL)
        let restored = DayCinemaStore(directory: store.directory)
        try restored.load()
        try loadAllBodiesForTesting(restored)
        #expect(restored.library == before)
    }

    @Test("이관 중 본문 저장이 실패하면 기존 JSON과 원본 미디어를 보존한다")
    func migrationFailureKeepsOriginal() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let directory = fixture.root.appending(path: "failed-migration")
        _ = try writeLegacy(directory: directory)
        let manifest = directory.appending(path: "library.json")
        let before = try Data(contentsOf: manifest)
        try Data([0]).write(to: directory.appending(path: "Diaries"))
        let store = DayCinemaStore(directory: directory)
        #expect(throws: (any Error).self) { try store.load() }
        #expect(!store.isLoaded)
        #expect(try Data(contentsOf: manifest) == before)
        #expect(try Data(contentsOf: directory.appending(path: "Images/shared.image")) == Data([1, 2, 3]))
    }

    @Test("연·월·일 조회는 복수 일기를 유지하고 날짜 변경·삭제 후 즉시 색인을 갱신한다")
    func dateQueriesAndMoves() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = DayCinemaStore(directory: fixture.root.appending(path: "queries"))
        try store.load()
        let lastDay = DiaryDay(year: 2025, month: 12, day: 31)
        let newYear = DiaryDay(year: 2026, month: 1, day: 1)
        let first = try store.createDiary(on: lastDay)
        let second = try store.createDiary(on: lastDay)
        let third = try store.createDiary(on: newYear)
        #expect(store.diaryIndex.records(on: lastDay).map(\.id) == [second, first])
        #expect(store.diaryIndex.records(in: 2025).count == 2)
        #expect(store.diaryIndex.recordedDays(in: lastDay.monthKey) == 1)
        #expect(store.diaryIndex.records(in: 2026).map(\.id) == [third])
        try store.setDiaryDay(newYear, diaryID: first)
        #expect(store.diary(first)?.id == first)
        #expect(store.diaryIndex.records(on: lastDay).map(\.id) == [second])
        #expect(Set(store.diaryIndex.records(on: newYear).map(\.id)) == Set([first, third]))
        #expect(store.diaryIndex.records(in: DiaryMonth(year: 2025, month: 11)).isEmpty)
        try store.deleteDiary(second)
        #expect(store.diaryIndex.records(in: 2025).isEmpty)
        let restored = DayCinemaStore(directory: store.directory)
        try restored.load()
        try loadAllBodiesForTesting(restored)
        #expect(restored.diaryIndex.records(on: newYear).count == 2)
        #expect(restored.diaryIndex.recordedDayCount == 1)
    }

    @Test("다른 월의 일기가 참조하는 미디어는 필터·삭제·재실행 후에도 보존한다")
    func mediaReferencesAcrossMonths() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let directory = fixture.root.appending(path: "shared-media")
        let legacy = try writeLegacy(directory: directory)
        let store = DayCinemaStore(directory: directory)
        try store.load()
        let first = legacy.diaries[0].id, second = legacy.diaries[1].id
        _ = store.diaryIndex.records(in: 2026)
        try store.deleteDiary(first)
        #expect(FileManager.default.fileExists(atPath: store.imageURL("shared.image").path))
        #expect(FileManager.default.fileExists(atPath: store.audioURL("shared.caf").path))
        let restored = DayCinemaStore(directory: directory)
        try restored.load()
        try loadAllBodiesForTesting(restored)
        #expect(restored.diary(second) != nil)
        try restored.deleteDiary(second)
        #expect(!FileManager.default.fileExists(atPath: restored.imageURL("shared.image").path))
        #expect(!FileManager.default.fileExists(atPath: restored.audioURL("shared.caf").path))
        #expect(FileManager.default.fileExists(atPath: restored.imageURL("character.image").path))
    }

    @Test("목록에 등록된 본문이 없으면 조용히 누락시키지 않고 읽기를 실패시킨다")
    func missingRecordFailsWithoutMutation() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = DayCinemaStore(directory: fixture.root.appending(path: "missing"))
        try store.load()
        let id = try store.createDiary()
        let storage = DiaryFileStorage(directory: store.directory)
        let entry = try #require(storage.load().entries[id])
        let before = try Data(contentsOf: storage.manifestURL)
        try FileManager.default.removeItem(at: storage.recordURL(entry))
        let restored = DayCinemaStore(directory: store.directory)
        try restored.load()
        #expect(restored.isLoaded)
        #expect(restored.library.diaries.isEmpty)
        #expect(throws: (any Error).self) { try restored.loadMonth(entry.day.monthKey) }
        #expect(try Data(contentsOf: storage.manifestURL) == before)
    }

    @Test("윤년·연도 경계·빈 월을 처리하고 기록일은 다른 시간대에서도 같은 값이다")
    func calendarBoundariesAndTimeZones() throws {
        #expect(DiaryMonth(year: 2024, month: 2).days.count == 29)
        #expect(DiaryMonth(year: 1900, month: 2).days.count == 28)
        #expect(DiaryMonth(year: 2000, month: 2).days.count == 29)
        #expect(DiaryMonth(year: 2026, month: 12).shifted(by: 1) == DiaryMonth(year: 2027, month: 1))
        #expect(DiaryMonth(year: 2026, month: 1).shifted(by: -1) == DiaryMonth(year: 2025, month: 12))
        #expect(!DiaryDay(year: 2026, month: 2, day: 29).isValid)
        let day = DiaryDay(year: 2026, month: 12, day: 9)
        var korean = DiaryDay.calendar
        korean.timeZone = try #require(TimeZone(identifier: "Asia/Seoul"))
        var american = DiaryDay.calendar
        american.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
        var diary = DiaryRecord(character: nil, date: try #require(day.date(in: korean)))
        diary.recordedDay = day
        let decoded = try JSONDecoder().decode(DiaryRecord.self, from: JSONEncoder().encode(diary))
        #expect(DiaryDay(date: try #require(decoded.calendarDay.date(in: american)), calendar: american) == day)
        #expect(decoded.calendarDay == day)
        #expect(DiaryMonth(year: 2025, month: 2).selecting(day: 31).day == 28)
    }

    private func writeLegacy(directory: URL) throws -> DayCinemaLibrary {
        try FileManager.default.createDirectory(
            at: directory.appending(path: "Images"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(
            at: directory.appending(path: "Audio"), withIntermediateDirectories: true)
        try Data([1, 2, 3]).write(to: directory.appending(path: "Images/shared.image"))
        try Data([7]).write(to: directory.appending(path: "Images/character.image"))
        try Data([4, 5, 6]).write(to: directory.appending(path: "Audio/shared.caf"))
        let character = CharacterSnapshot(id: UUID(), profile: CharacterProfile(), imageFile: "character.image")
        var library = DayCinemaLibrary()
        library.hasSeenWelcome = true
        library.character = character
        for day in [DiaryDay(year: 2025, month: 12, day: 31), DiaryDay(year: 2026, month: 1, day: 1)] {
            var diary = DiaryRecord(character: character, date: try #require(day.date()))
            diary.recordedDay = nil
            diary.scenes[0].image = GeneratedSceneImage(
                filename: "shared.image", input: ImageGenerationInput(concepts: [], sourceFile: nil), origin: .uploaded)
            diary.scenes[0].narration = SceneNarration(filename: "shared.caf", duration: 8)
            library.diaries.append(diary)
        }
        try JSONEncoder().encode(library).write(to: directory.appending(path: "library.json"))
        return library
    }
}
