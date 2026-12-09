import Foundation
import AVFoundation
import Testing
@testable import DayCinema

@Suite("장면 녹음 보관과 정리")
@MainActor
struct SceneNarrationTests {
    @Test("상영 구간 미리듣기는 자동으로 멈추고 전체 듣기로 전환하면 이전 종료 작업을 취소한다")
    func clippedPreviewStopsAndSwitches() async throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let source = try audioFixture(in: fixture.root, duration: 2)
        let recorder = SceneVoiceRecorder()
        defer { recorder.stopAll() }
        await recorder.togglePreview(url: source, scope: .scene, sceneDuration: 0.15)
        #expect(recorder.isPreviewing)
        #expect(recorder.previewScope == .scene)
        // 병렬 테스트의 MainActor 대기를 허용하고 자동 중단 상태를 확인한다.
        let deadline = ContinuousClock.now.advanced(by: .seconds(2))
        while recorder.isPreviewing && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(!recorder.isPreviewing)
        await recorder.togglePreview(url: source, scope: .scene, sceneDuration: 0.15)
        await recorder.togglePreview(url: source)
        #expect(recorder.previewScope == .full)
        try await Task.sleep(for: .milliseconds(300))
        #expect(recorder.isPreviewing)
        #expect(recorder.previewScope == .full)
        #expect(try Data(contentsOf: source).count > 0)
    }

    @Test("장면보다 긴 원본을 자르지 않고 보관·복원")
    func savesEntireRecording() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let source = try audioFixture(in: fixture.root, duration: 8)
        let store = DayCinemaStore(directory: fixture.root.appending(path: "voice"))
        try store.load()
        let diaryID = try store.createDiary()
        let sceneID = try #require(store.diary(diaryID)?.scenes.first?.id)
        try store.saveNarration(from: source, diaryID: diaryID, sceneID: sceneID)
        let saved = try #require(store.diary(diaryID)?.scenes[0].narration)
        #expect(abs(saved.duration - 8) < 0.001)
        #expect(saved.duration > (store.diary(diaryID)?.scenes[0].content.duration ?? 5))
        #expect(try Data(contentsOf: store.audioURL(saved.filename)) == Data(contentsOf: source))
        try FileManager.default.removeItem(at: source)
        let restored = DayCinemaStore(directory: store.directory)
        try restored.load()
        try loadAllBodiesForTesting(restored)
        #expect(restored.diary(diaryID)?.scenes[0].narration == saved)
        #expect(FileManager.default.fileExists(atPath: restored.audioURL(saved.filename).path))
    }

    @Test("복제 장면은 원본 음성 공유, 마지막 참조 삭제 시 파일 정리")
    func duplicationAndCleanup() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let source = try audioFixture(in: fixture.root, duration: 1)
        let store = DayCinemaStore(directory: fixture.root.appending(path: "voice"))
        try store.load()
        let id = try store.createDiary()
        let sceneID = try #require(store.diary(id)?.scenes.first?.id)
        try store.saveNarration(from: source, diaryID: id, sceneID: sceneID)
        let narration = try #require(store.diary(id)?.scenes[0].narration)
        let duplicate = try store.addScene(to: id, duplicate: sceneID)
        try store.removeNarration(diaryID: id, sceneID: sceneID)
        #expect(FileManager.default.fileExists(atPath: store.audioURL(narration.filename).path))
        #expect(store.diary(id)?.scenes.first(where: { $0.id == duplicate })?.narration == narration)
        try store.deleteScene(diaryID: id, sceneID: duplicate)
        #expect(!FileManager.default.fileExists(atPath: store.audioURL(narration.filename).path))
    }

    @Test("재녹음 실패 시 기존 녹음 유지, 성공 시 교체")
    func replacementPreservesPreviousOnFailure() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let source = try audioFixture(in: fixture.root, duration: 1)
        let store = DayCinemaStore(directory: fixture.root.appending(path: "voice"))
        try store.load()
        let id = try store.createDiary()
        let sceneID = try #require(store.diary(id)?.scenes.first?.id)
        try store.saveNarration(from: source, diaryID: id, sceneID: sceneID)
        let previous = try #require(store.diary(id)?.scenes[0].narration)
        #expect(throws: (any Error).self) {
            try store.saveNarration(from: fixture.image, diaryID: id, sceneID: sceneID)
        }
        #expect(store.diary(id)?.scenes[0].narration == previous)
        try store.saveNarration(from: source, diaryID: id, sceneID: sceneID)
        #expect(store.diary(id)?.scenes[0].narration?.filename != previous.filename)
        #expect(!FileManager.default.fileExists(atPath: store.audioURL(previous.filename).path))
        try store.deleteDiary(id)
        #expect(try FileManager.default.contentsOfDirectory(atPath: store.audioDirectory.path).isEmpty)
    }

    @Test("저장 실패는 기존 녹음 보존·새 파일 제거")
    func failedManifestWrite() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let source = try audioFixture(in: fixture.root, duration: 1)
        let store = DayCinemaStore(directory: fixture.root.appending(path: "voice"))
        try store.load()
        let id = try store.createDiary()
        let sceneID = try #require(store.diary(id)?.scenes.first?.id)
        try store.saveNarration(from: source, diaryID: id, sceneID: sceneID)
        let before = store.library
        let manifest = store.directory.appending(path: "library.json")
        try FileManager.default.removeItem(at: manifest)
        try FileManager.default.createDirectory(at: manifest, withIntermediateDirectories: true)
        #expect(throws: (any Error).self) { try store.saveNarration(from: source, diaryID: id, sceneID: sceneID) }
        #expect(store.library == before)
        #expect(
            Set(try FileManager.default.contentsOfDirectory(atPath: store.audioDirectory.path)) == before.audioFiles)
    }

    @Test("기존 장면은 녹음 필드 없이도 복원")
    func legacyData() throws {
        var object = try #require(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(DiaryScene())) as? [String: Any])
        object.removeValue(forKey: "narration")
        let scene = try JSONDecoder().decode(DiaryScene.self, from: JSONSerialization.data(withJSONObject: object))
        #expect(scene.narration == nil)
    }

    private func audioFixture(in directory: URL, duration: Double) throws -> URL {
        let url = directory.appending(path: "\(UUID().uuidString).caf")
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 16000, channels: 1))
        let frames = AVAudioFrameCount(16000 * duration)
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames))
        buffer.frameLength = frames
        let samples = try #require(buffer.floatChannelData?[0])
        for index in 0..<Int(frames) { samples[index] = Float(sin(Double(index) * 2 * .pi * 220 / 16000)) * 0.05 }
        let file = try AVAudioFile(forWriting: url, settings: format.settings)
        try file.write(from: buffer)
        return url
    }
}

@Suite("장면 시간에 맞춘 녹음 재생")
struct TheaterNarrationCueTests {
    @Test("긴 녹음은 장면 끝까지만 재생하고 다음 장면으로 넘어가면 중단")
    func clipsAtSceneBoundary() throws {
        var scene = playableScene()
        scene.narration = SceneNarration(filename: "voice.m4a", duration: 30)
        var playback = TheaterPlayback(scenes: [scene, playableScene()])
        playback.play()
        playback.advance(by: 4)
        let cue = try #require(TheaterNarrationCue(playback: playback))
        #expect(cue.offset == 4)
        #expect(cue.remaining == 1)
        playback.advance(by: 1)
        #expect(playback.index == 1)
        #expect(TheaterNarrationCue(playback: playback) == nil)
    }

    @Test("짧은 녹음은 원본 길이까지만, 정지·엔딩에서는 재생하지 않음")
    func shortRecordingAndPause() throws {
        var scene = playableScene()
        scene.narration = SceneNarration(filename: "voice.m4a", duration: 2)
        var playback = TheaterPlayback(scenes: [scene])
        #expect(TheaterNarrationCue(playback: playback) == nil)
        playback.play()
        playback.advance(by: 1)
        #expect(TheaterNarrationCue(playback: playback)?.remaining == 1)
        playback.advance(by: 1)
        #expect(TheaterNarrationCue(playback: playback) == nil)
        playback.advance(by: 3)
        #expect(playback.hasEnded)
        #expect(TheaterNarrationCue(playback: playback) == nil)
    }

    @Test("장면 이동·다시보기 시 해당 장면 음성의 시작으로 이동")
    func seekResetsAudioOffset() {
        var first = playableScene()
        first.narration = SceneNarration(filename: "first.m4a", duration: 10)
        var second = playableScene()
        second.narration = SceneNarration(filename: "second.m4a", duration: 10)
        var playback = TheaterPlayback(scenes: [first, second])
        playback.play()
        playback.advance(by: 3)
        playback.seek(to: 1)
        #expect(TheaterNarrationCue(playback: playback)?.filename == "second.m4a")
        #expect(TheaterNarrationCue(playback: playback)?.offset == 0)
        playback.pause()
        #expect(TheaterNarrationCue(playback: playback) == nil)
    }

    private func playableScene() -> DiaryScene {
        var scene = DiaryScene()
        scene.image = GeneratedSceneImage(
            filename: "fixture.png", input: ImageGenerationInput(concepts: [], sourceFile: nil))
        return scene
    }
}
