import Foundation
import Observation

// 재생 시간을 매 프레임 저장하지 않는다. 화면은 기준 시각에서 현재 위치를 계산하고,
// 상태 변경은 재생·정지·이동과 종료 때만 발생한다.
@MainActor @Observable
final class TheaterPlaybackSession {
    private(set) var playback: TheaterPlayback
    private(set) var anchor: Date
    private(set) var revision = 0

    init(scenes: [DiaryScene], now: Date = Date()) {
        playback = TheaterPlayback(scenes: scenes)
        anchor = now
    }

    func snapshot(at date: Date) -> TheaterPlayback {
        var snapshot = playback
        snapshot.advance(by: max(0, date.timeIntervalSince(anchor)))
        return snapshot
    }

    func play(at date: Date = Date()) {
        playback = snapshot(at: date)
        playback.play()
        anchor = date
        revision += 1
    }

    func pause(at date: Date = Date()) {
        playback = snapshot(at: date)
        playback.pause()
        anchor = date
        revision += 1
    }

    func seek(to index: Int, at date: Date = Date()) {
        guard playback.scenes.indices.contains(index) else { return }
        playback = snapshot(at: date)
        playback.seek(to: index)
        anchor = date
        revision += 1
    }

    func synchronize(at date: Date = Date()) {
        playback = snapshot(at: date)
        anchor = date
        revision += 1
    }

    func timeUntilEnd(at date: Date = Date()) -> TimeInterval {
        let snapshot = snapshot(at: date)
        guard snapshot.isPlaying else { return 0 }
        return max(0, snapshot.duration - snapshot.elapsed)
            + snapshot.scenes.dropFirst(snapshot.index + 1).reduce(0) { $0 + max(1, $1.content.duration) }
    }
}
