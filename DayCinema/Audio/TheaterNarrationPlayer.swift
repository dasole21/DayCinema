import Foundation
import AVFoundation
import Observation

@MainActor @Observable
final class TheaterNarrationPlayer {
    private(set) var warning: String?
    private var players: [UUID: AVAudioPlayer] = [:]
    private var generation = 0

    func prepare(scenes: [DiaryScene], directory: URL) {
        stop()
        players.removeAll()
        warning = nil
        for scene in scenes {
            guard let narration = scene.narration else { continue }
            do {
                let player = try AVAudioPlayer(contentsOf: directory.appending(path: narration.filename))
                player.prepareToPlay()
                players[scene.id] = player
            } catch { warning = "일부 장면의 녹음을 읽을 수 없어요." }
        }
    }

    func run(session: TheaterPlaybackSession) async {
        stop()
        guard session.playback.isPlaying, !players.isEmpty else { return }
        let token = generation
        defer { if generation == token { stop() } }
        do {
            try await ReelAudioSession.activatePlayback()
            while !Task.isCancelled, generation == token {
                let snapshot = session.snapshot(at: Date())
                guard snapshot.isPlaying, !snapshot.hasEnded else { return }
                if let cue = TheaterNarrationCue(playback: snapshot), let player = players[cue.sceneID] {
                    player.currentTime = cue.offset
                    guard player.play() else { throw NarrationError.cannotPlay }
                    // 이 장면의 남은 시간과 원본 녹음 중 짧은 쪽까지만 재생한다.
                    try await Task.sleep(for: .seconds(cue.remaining))
                    guard generation == token, !Task.isCancelled else { return }
                    player.stop()
                } else {
                    try await Task.sleep(for: .seconds(max(0.001, snapshot.duration - snapshot.elapsed)))
                }
            }
        } catch is CancellationError {} catch { warning = error.localizedDescription }
    }

    func stop() {
        generation += 1
        for player in players.values { player.stop() }
        ReelAudioSession.deactivate()
    }
}
