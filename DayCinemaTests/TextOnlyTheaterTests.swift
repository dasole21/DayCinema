import Testing
import Foundation
@testable import DayCinema

@Suite("이미지 없는 장면 상영")
struct TextOnlyTheaterTests {
    @Test("빈 장면은 제외하고 글이나 녹음이 있는 장면은 포함한다")
    func includesWrittenAndNarratedScenes() {
        var diary = DiaryRecord(character: nil)
        var written = DiaryScene()
        written.content.action = "오늘의 이야기"
        var captioned = DiaryScene()
        captioned.content.caption = "화면에 보일 글"
        var narrated = DiaryScene()
        narrated.narration = SceneNarration(filename: "voice.caf", duration: 2)
        diary.scenes = [DiaryScene(), written, captioned, narrated]

        #expect(diary.readyScenes.map(\.id) == [written.id, captioned.id, narrated.id])
        #expect(TheaterPlayback(scenes: diary.scenes).scenes.map(\.id) == diary.readyScenes.map(\.id))
        #expect(written.playbackCaption == "오늘의 이야기")
        #expect(captioned.playbackCaption == "화면에 보일 글")
        #expect(DiaryReadinessReport(diary: diary).playableCount == 3)
    }

    @Test("기존 색인도 글만 있는 장면을 포함하도록 갱신한다")
    func migratesOldPlaybackIndex() throws {
        let root = FileManager.default.temporaryDirectory.appending(path: "DayCinema-LegacyPlayback-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let storage = DiaryFileStorage(directory: root)
        var diary = DiaryRecord(character: nil)
        diary.scenes[0].content.caption = "기록"
        diary.isPublished = true
        var library = DayCinemaLibrary()
        library.diaries = [diary]
        _ = try storage.save(library, previous: DayCinemaLibrary(), entries: [:])
        let data = try Data(contentsOf: storage.manifestURL)
        var manifest = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        var entries = try #require(manifest["diaries"] as? [[String: Any]])
        entries[0]["playbackVersion"] = nil
        entries[0]["readySceneCount"] = 0
        manifest["diaries"] = entries
        try JSONSerialization.data(withJSONObject: manifest).write(to: storage.manifestURL)

        let loaded = try storage.load()
        let entry = try #require(loaded.entries[diary.id])
        #expect(entry.readySceneCount == 1)
        #expect(try storage.readRecord(entry).scenes[0].playbackCaption == "기록")
    }
}
