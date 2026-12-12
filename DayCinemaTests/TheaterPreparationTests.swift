import Foundation
import Testing
import ImageIO
import CoreGraphics
import UniformTypeIdentifiers
@testable import DayCinema

@Suite("화면 주기 기반 극장 재생")
@MainActor
struct TheaterSessionTests {
    @Test("화면 샘플링은 저장 상태를 갱신하지 않고 전환 구간을 연속 계산")
    func samplingDoesNotMutateSession() {
        let start = Date(timeIntervalSinceReferenceDate: 100)
        let session = TheaterPlaybackSession(scenes: scenes(), now: start)
        session.play(at: start)
        let revision = session.revision
        let first = session.snapshot(at: start.addingTimeInterval(4.6))
        let second = session.snapshot(at: start.addingTimeInterval(4.616))
        #expect(abs(first.blend - 0.5) < 0.00001)
        #expect(second.blend > first.blend)
        #expect(second.blend - first.blend < 0.03)
        #expect(session.revision == revision)
        #expect(session.playback.elapsed == 0)
        let incomingID = first.next?.id
        #expect(session.snapshot(at: start.addingTimeInterval(5)).current?.id == incomingID)
    }

    @Test("장면 전환 시 두 이미지가 겹치지 않고 현재 위치에서 이전 장면으로 이동")
    func transitionDoesNotOverlapAndPreviousUsesCurrentSnapshot() {
        let start = Date(timeIntervalSinceReferenceDate: 100)
        let session = TheaterPlaybackSession(scenes: scenes(), now: start)
        session.play(at: start)
        for offset in [4.3, 4.5, 4.7, 4.9] {
            let playback = session.snapshot(at: start.addingTimeInterval(offset))
            #expect(playback.outgoingOpacity == 0 || playback.incomingOpacity == 0)
        }
        let now = start.addingTimeInterval(5.2)
        let current = session.snapshot(at: now)
        #expect(current.index == 1)
        session.seek(to: max(0, current.index - 1), at: now)
        #expect(session.playback.index == 0)
    }

    @Test("일시 정지·재개·탐색 후 시간이 튀지 않음")
    func pauseResumeSeek() {
        let start = Date(timeIntervalSinceReferenceDate: 100)
        let session = TheaterPlaybackSession(scenes: scenes(), now: start)
        session.play(at: start)
        session.pause(at: start.addingTimeInterval(4.5))
        #expect(session.snapshot(at: start.addingTimeInterval(100)).elapsed == 4.5)
        session.play(at: start.addingTimeInterval(100))
        #expect(abs(session.snapshot(at: start.addingTimeInterval(100.1)).elapsed - 4.6) < 0.00001)
        session.seek(to: 1, at: start.addingTimeInterval(100.1))
        #expect(session.snapshot(at: start.addingTimeInterval(100.2)).index == 1)
        #expect(abs(session.snapshot(at: start.addingTimeInterval(100.2)).elapsed - 0.1) < 0.00001)
    }

    @Test("종료 후 타임라인 중단 및 처음부터 재생")
    func completion() {
        let start = Date(timeIntervalSinceReferenceDate: 100)
        let session = TheaterPlaybackSession(scenes: scenes(), now: start)
        session.play(at: start)
        #expect(abs(session.timeUntilEnd(at: start.addingTimeInterval(4)) - 6) < 0.00001)
        session.synchronize(at: start.addingTimeInterval(10))
        #expect(!session.playback.isPlaying)
        #expect(session.playback.hasEnded)
        session.play(at: start.addingTimeInterval(11))
        #expect(session.playback.index == 0 && session.playback.elapsed == 0)
    }

    private func scenes() -> [DiaryScene] {
        (0..<2)
            .map { _ in
                var scene = DiaryScene()
                scene.image = GeneratedSceneImage(
                    filename: "fixture.png", input: ImageGenerationInput(concepts: [], sourceFile: nil))
                return scene
            }
    }
}

@Suite("극장 이미지 사전 준비")
struct TheaterImageLoaderTests {
    @Test("이미지 준비 시 축소하고 파일 유실은 별도로 표시")
    func downsampleAndMissingFile() async throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let id = UUID()
        let batch = try await TheaterImageLoader()
            .load(
                [
                    TheaterImageRequest(id: id, url: fixture.image),
                    TheaterImageRequest(id: UUID(), url: fixture.root.appending(path: "missing.png"))
                ], maxPixelSize: 4)
        let image = try #require(batch.images[id])
        #expect(image.width <= 4 && image.height <= 4)
        #expect(batch.images.count == 1)
        #expect(batch.missing)
    }
}
